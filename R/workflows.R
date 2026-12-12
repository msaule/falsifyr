#' Attack a user-supplied analysis pipeline
#'
#' Each named variant transforms the original raw data before `fit` is rerun.
#' Distances express the user's declared cost of changing preprocessing, not
#' the fraction of observations changed. The same fit function is used for
#' every variant. The original data are never modified.
#' @param data Original raw data frame.
#' @param fit Function taking a data frame and returning a supported model.
#' @param variants Named list of data transformation functions.
#' @param costs Named numeric costs, one per variant.
#' @param ... Further arguments to [attack()].
#' @return A `falsifyr_attack` including preprocessing candidates.
#' @export
attack_pipeline <- function(data, fit, variants, costs = stats::setNames(rep(1, length(variants)), names(variants)), ...) {
  if (!is.data.frame(data) || !is.function(fit) || !is.list(variants) || !length(variants) ||
        is.null(names(variants)) || anyDuplicated(names(variants)) || any(!nzchar(names(variants))) ||
        any(!vapply(variants, is.function, logical(1)))) {
    stop("Supply raw data, a fit function, and uniquely named transformation functions.", call. = FALSE)
  }
  if (!is.numeric(costs) || !setequal(names(costs), names(variants)) || any(!is.finite(costs)) || any(costs < 0)) {
    stop("`costs` must give a finite nonnegative cost for each variant.", call. = FALSE)
  }
  extension <- attack_extension("preprocessing", function(model, data, claim, refit) {
    lapply(names(variants), function(name) {
      changed <- variants[[name]](data)
      if (!is.data.frame(changed)) stop("Preprocessing must return a data frame.", call. = FALSE)
      context <- attack_context(model)
      before_refit(context, changed, stats::formula(model))
      fitted <- tryCatch(fit(changed), error = function(e) {
        context$failed <- context$failed + 1L
        stop(e)
      })
      context$successful <- context$successful + 1L
      attr(fitted, "falsifyr_context") <- context
      attr(fitted, "falsifyr_recipe") <- list(data = changed, pipeline_fit = fit)
      list(model = fitted, distance = unname(costs[name]), label = name)
    })
  }, "declared preprocessing cost")
  args <- list(...)
  args$extensions <- c(args$extensions %||% list(), list(extension))
  if (!is.null(args$attacks)) args$attacks <- unique(c(args$attacks, "preprocessing"))
  do.call(attack, c(list(model = fit(data), data = data), args))
}

data_fingerprint <- function(data) {
  path <- tempfile()
  on.exit(unlink(path), add = TRUE)
  saveRDS(data, path, version = 2, compress = FALSE)
  unname(tools::md5sum(path))
}

#' Reproduce an individual attack
#'
#' A saved refit recipe reproduces the exact changed data and formula.
#' Aggregate or inference-only attacks rerun their deterministic family and
#' verify its reported estimate and p-value. This distinction is returned in
#' `mode`. A refit must reproduce its numerical evidence before `verified`
#' is true; replay is not a certification of statistical correctness.
#' @param result An attack result, or the `bundle.rds` path from [export_bundle()].
#' @param attack_id Attack identifier; defaults to the selected smallest kill,
#'   or the first completed attack when no kill was found.
#' @param data Optional original data, checked against the saved fingerprint.
#' @return A list with reproduced evidence, verification status and replay mode.
#' @export
replay_attack <- function(result, attack_id = NULL, data = NULL) {
  if (is.character(result)) result <- readRDS(result)
  check_attack_result(result)
  if (is.null(result$replay)) stop("This result has no replay information.", call. = FALSE)
  original <- result$replay$data
  if (!is.null(data) && !identical(data_fingerprint(as.data.frame(data)), data_fingerprint(original))) {
    stop("Source data do not match the saved fingerprint.", call. = FALSE)
  }
  attack_id <- attack_id %||% result$smallest_kill$attack_id
  if (is.null(attack_id)) {
    completed <- which(result$attacks$status %in% c("killed", "survived"))
    if (length(completed)) attack_id <- result$attacks$attack_id[completed[1]]
  }
  if (is.null(attack_id) || !attack_id %in% result$attacks$attack_id) stop("Choose an existing attack_id.", call. = FALSE)
  row <- result$attacks[match(attack_id, result$attacks$attack_id), , drop = FALSE]
  if (!row$status %in% c("killed", "survived")) stop("This attack has no completed evidence to replay.", call. = FALSE)
  recipe <- row$payload[[1]]$recipe
  model <- result$replay$model
  if (!is.null(recipe)) {
    fitted <- if (!is.null(recipe$pipeline_fit)) {
      recipe$pipeline_fit(recipe$data)
    } else {
      refit_model(model, recipe$data, recipe$formula)
    }
    context <- new.env(parent = emptyenv())
    context$spec <- result$settings$spec
    context$baseline <- original
    context$options <- result$replay$options
    attr(fitted, "falsifyr_context") <- context
    actual <- extract_claim(fitted, result$claim$term,
      alpha = result$claim$alpha,
      alternative = result$claim$alternative, kill_rule = result$claim$kill_rule
    )
    estimate <- actual$estimate
    p <- actual$p_value
    mode <- "exact refit recipe"
  } else {
    args <- result$replay$options
    args$attacks <- if (row$attack_family == "covariate") "covariate_drop" else row$attack_family
    args$control$max_refits <- args$control$max_seconds <- Inf
    args$control$checkpoint <- NULL
    args$parallel <- FALSE
    rerun <- do.call(attack, c(list(model = model, data = original), args))
    actual <- rerun$attacks[match(attack_id, rerun$attacks$attack_id), , drop = FALSE]
    estimate <- actual$estimate
    p <- actual$p_value
    mode <- "deterministic family replay"
  }
  verified <- isTRUE(all.equal(c(estimate, p), c(row$estimate, row$p_value),
    tolerance = 1e-8, check.attributes = FALSE
  ))
  list(
    attack_id = attack_id, mode = mode, verified = verified,
    expected = c(estimate = row$estimate, p_value = row$p_value),
    actual = c(estimate = estimate, p_value = p)
  )
}

#' Export a local, executable reproduction bundle
#'
#' Bundles contain original and perturbed data and fitted objects. Store them
#' with the same access controls as the source data. No upload takes place.
#' @param result An [attack()] result.
#' @param directory New or empty destination directory.
#' @param lockfile Whether to record loaded dependency namespaces using optional
#'   renv. All transitive dependencies, including build-only dependencies,
#'   must be installed. Retain the falsifyr build separately; the replay script
#'   checks its version rather than recording a different installed copy.
#' @return The destination path, invisibly.
#' @export
export_bundle <- function(result, directory, lockfile = FALSE) {
  check_attack_result(result)
  check_names(directory, "directory", scalar = TRUE)
  if (is.null(result$replay)) stop("This result has no replay information.", call. = FALSE)
  if (dir.exists(directory) && length(list.files(directory, all.files = TRUE, no.. = TRUE))) {
    stop("Bundle directory must be new or empty.", call. = FALSE)
  }
  if (lockfile) {
    require_optional("renv")
    dependency_set <- bundle_dependencies()
  }
  dir.create(directory, recursive = TRUE, showWarnings = FALSE)
  saved <- result
  saved$replay$context <- NULL
  saveRDS(saved, file.path(directory, "bundle.rds"), version = 3)
  writeLines(
    c(
      "# Contains source data. Run in this directory with the recorded dependencies.",
      "library(falsifyr)", "bundle <- readRDS('bundle.rds')",
      "stopifnot(as.character(packageVersion('falsifyr')) == bundle$runtime$package_version)",
      "answer <- replay_attack(bundle)", "stopifnot(answer$verified)", "print(answer)"
    ),
    file.path(directory, "replay.R")
  )
  writeLines(c(
    paste("Source data MD5:", data_fingerprint(result$replay$data)),
    "Fingerprint checks identity, not authenticity.",
    result$runtime$session_info
  ), file.path(directory, "session.txt"))
  utils::write.csv(result$attacks[, setdiff(names(result$attacks), "payload"), drop = FALSE],
    file.path(directory, "attacks.csv"),
    row.names = FALSE
  )
  if (lockfile) {
    renv::snapshot(
      project = directory, lockfile = file.path(directory, "renv.lock"),
      packages = dependency_set$packages, library = dependency_set$libraries, prompt = FALSE
    )
  }
  writeLines(c(
    paste("Install falsifyr", result$runtime$package_version, "before running replay.R."),
    "Retain the exact package source or Git revision used for this analysis.",
    "The optional renv.lock records loaded dependencies, excluding falsifyr itself.",
    "bundle.rds contains original and perturbed data; store it like the source data."
  ), file.path(directory, "README.txt"))
  invisible(normalizePath(directory))
}

bundle_dependencies <- function() {
  namespaces <- setdiff(loadedNamespaces(), c("falsifyr", "base"))
  libraries <- unique(c(vapply(namespaces, function(name) {
    dirname(getNamespaceInfo(asNamespace(name), "path"))
  }, ""), .libPaths()))
  installed <- utils::installed.packages(lib.loc = libraries)
  dependencies <- tools::package_dependencies(namespaces, db = installed, recursive = TRUE)
  packages <- setdiff(
    unique(c(namespaces, unlist(dependencies, use.names = FALSE))),
    c("R", "base", "falsifyr", NA_character_)
  )
  missing <- setdiff(packages, installed[, "Package"])
  if (length(missing)) {
    stop(
      "Lockfile export requires installed build/runtime dependencies: ",
      paste(missing, collapse = ", "), ". Install them or use lockfile = FALSE.", call. = FALSE
    )
  }
  list(packages = packages, libraries = libraries)
}

#' Compare robustness across analysis versions
#'
#' Compatibility covers claim definition, alpha, direction, kill rule, design,
#' constraints, seed, family selection and search settings. Data and fitted
#' estimates may differ. Incompatible runs remain inspectable but must not be
#' interpreted as changes under a matched robustness protocol.
#' @param before,after Attack results.
#' @return A list with `compatible`, reasons, and an outer-joined attack table.
#' @export
compare_attacks <- function(before, after) {
  check_attack_result(before)
  check_attack_result(after)
  signature <- function(x) {
    spec <- x$settings$spec
    list(
      term = x$claim$term, scale = x$claim$effect_scale,
      alpha = x$claim$alpha, alternative = x$claim$alternative,
      model_class = x$claim$model_class, family = x$claim$family, link = x$claim$link,
      kill_rule = x$claim$kill_rule, threshold = x$claim$effect_threshold,
      estimand = if (is.null(spec)) {
        NULL
      } else {
        list(
          definition = spec$parameters %||% spec$estimate,
          label = spec$label, reference = spec$reference
        )
      },
      constraints = x$settings$constraints, design = x$settings$design,
      intensity = x$runtime$intensity, seed = x$runtime$seed,
      families = x$runtime$attacks,
      control = x$settings$control[setdiff(names(x$settings$control), c("checkpoint", "max_seconds", "max_refits"))],
      search_complete = x$runtime$search_complete,
      package_version = x$runtime$package_version
    )
  }
  left <- signature(before)
  right <- signature(after)
  different <- names(left)[!vapply(names(left), function(nm) identical(left[[nm]], right[[nm]]), logical(1))]
  if (!isTRUE(before$runtime$search_complete) || !isTRUE(after$runtime$search_complete)) {
    different <- unique(c(different, "incomplete search"))
  }
  columns <- c("attack_id", "status", "estimate", "p_value", "kill_distance", "distance_unit")
  select <- function(x) as.data.frame(x$attacks[, intersect(columns, names(x$attacks)), drop = FALSE])
  table <- merge(select(before), select(after),
    by = "attack_id", all = TRUE,
    suffixes = c("_before", "_after"), sort = FALSE
  )
  list(
    compatible = !length(different), differences = different, attacks = table,
    coverage = list(before = before$coverage, after = after$coverage)
  )
}
