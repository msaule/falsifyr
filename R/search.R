prepare_attack <- function(model, data, spec, constraints, design, control,
                           extensions, term, cluster, caller) {
  for (nm in c("constraints", "design", "control")) {
    if (!inherits(get(nm), paste0("falsifyr_", nm))) {
      stop("Use attack_", nm, "() for `", nm, "`.", call. = FALSE)
    }
  }
  if (!is.null(spec) && !inherits(spec, "falsifyr_claim_spec")) {
    stop("Use claim_spec() for `claim`.", call. = FALSE)
  }
  if (inherits(model, c("htest", "anova"))) {
    return(list(model = model, data = data))
  }
  if (inherits(model, "fixest") && !is.null(model$fml_all$iv)) {
    stop("Instrumental-variable fixest attacks are not supported.", call. = FALSE)
  }
  if (!is.null(control$checkpoint) && file.exists(control$checkpoint)) {
    stop("Checkpoint exists; use resume_attack() or a new path.", call. = FALSE)
  }
  if (is.null(data)) {
    data <- recover_original_data(model,
      caller = caller,
      extra_vars = unique(c(cluster, design$group, design$time, constraints$unit, constraints$strata))
    )
  }
  data <- as.data.frame(data)
  if (anyDuplicated(rownames(data))) stop("Data row names must be unique.", call. = FALSE)
  required <- unique(c(design$group, design$time, constraints$unit, constraints$strata))
  if (!all(required %in% names(data))) stop("Design/constraint columns are missing from data.", call. = FALSE)
  if (length(required) && anyNA(data[, required, drop = FALSE])) {
    stop("Design/constraint columns cannot contain missing values.", call. = FALSE)
  }
  if (!all(constraints$protect_rows %in% rownames(data))) {
    stop("Protected rows are missing from data.", call. = FALSE)
  }
  if (!all(constraints$protect %in% attr(stats::terms(model), "term.labels"))) {
    stop("Protected terms are missing from the fitted formula.", call. = FALSE)
  }
  context <- new.env(parent = emptyenv())
  context$constraints <- constraints
  context$design <- design
  context$control <- control
  context$spec <- spec
  context$extensions <- stats::setNames(extensions, vapply(extensions, `[[`, "", "name"))
  context$attempted <- context$successful <- context$failed <- context$rejected <- 0L
  context$exhausted <- FALSE
  context$started <- proc.time()[[3]]
  context$completed <- attr(model, "falsifyr_completed", exact = TRUE) %||% list()
  context$baseline <- recover_model_data(model, data, caller)
  if (!is.null(context$spec) && is.null(context$spec$reference)) {
    context$spec$reference <- context$baseline
  }
  context$original <- data
  context$source_model <- model
  attr(context$source_model, "falsifyr_context") <- NULL
  attr(context$source_model, "falsifyr_completed") <- NULL
  attr(model, "falsifyr_context") <- context
  attr(model, "falsifyr_completed") <- NULL
  list(model = model, data = data)
}

before_refit <- function(context, data, formula) {
  if (context$attempted >= context$control$max_refits ||
        proc.time()[[3]] - context$started >= context$control$max_seconds) {
    context$exhausted <- TRUE
    stop("Refit budget exhausted.", call. = FALSE)
  }
  constraints <- context$constraints
  reject <- function(reason) {
    context$rejected <- context$rejected + 1L
    stop(reason, call. = FALSE)
  }
  if (!all(constraints$protect %in% formula_terms(formula))) {
    reject("Protected terms cannot be removed.")
  }
  original <- context$baseline
  retained <- rownames(data)
  # Bootstrap samples may contain repeated rows; deletion limits concern unique
  # subsets only, not the sampling support of a bootstrap replicate.
  if (!context$family %in% c("standard_error", "cluster_inference", "placebo", "missingness", "mnar", "measurement_error")) {
    if (!all(retained %in% rownames(context$original))) reject("Perturbations must retain original row identities.")
    removed <- setdiff(rownames(original), retained)
    if (length(removed) / nrow(original) > constraints$max_delete + 1e-12) {
      reject("Deletion exceeds max_delete.")
    }
    if (any(constraints$protect_rows %in% removed)) reject("Protected rows cannot be removed.")
    if (!is.null(constraints$unit)) {
      unit <- original[[constraints$unit]]
      gone <- rownames(original) %in% removed
      if (any(vapply(split(gone, unit), function(x) any(x) && !all(x), logical(1)))) {
        reject("Deletion must preserve complete units.")
      }
    }
    if (!is.null(constraints$strata)) {
      counts <- table(factor(data[[constraints$strata]], levels = unique(original[[constraints$strata]])))
      if (any(counts < constraints$min_n)) reject("A stratum is below min_n.")
    }
  }
  context$attempted <- context$attempted + 1L
}

managed_family <- function(family, model, run) {
  context <- attack_context(model)
  if (!is.null(context$completed[[family]])) {
    return(context$completed[[family]])
  }
  context$family <- family
  if (context$attempted >= context$control$max_refits ||
        proc.time()[[3]] - context$started >= context$control$max_seconds) {
    context$exhausted <- TRUE
  }
  before <- unlist(as.list(context)[c("attempted", "successful", "failed", "rejected")])
  table <- if (context$exhausted) {
    unavailable_attack(family, context$claim, "Not searched: refit budget exhausted.")
  } else {
    tryCatch(run(), error = function(e) {
      unavailable_attack(family, context$claim, conditionMessage(e))
    })
  }
  after <- unlist(as.list(context)[names(before)])
  counts <- after - before
  if (context$exhausted) {
    table$status[!table$killed] <- "incomplete"
    table$explanation <- paste(table$explanation, "Search stopped at refit budget.")
  }
  attr(table, "coverage") <- data.frame(
    attack_family = family,
    attempted = counts[["attempted"]], successful = counts[["successful"]],
    failed = counts[["failed"]], rejected = counts[["rejected"]],
    complete = !context$exhausted, stringsAsFactors = FALSE
  )
  if (!context$exhausted) context$completed[[family]] <- table
  if (!is.null(context$control$checkpoint)) write_checkpoint(context)
  table
}

write_checkpoint <- function(context) {
  value <- list(
    version = 1L, model = context$source_model, data = context$original,
    options = context$options, completed = context$completed
  )
  path <- context$control$checkpoint
  temp <- tempfile(pattern = "falsifyr-", tmpdir = dirname(path))
  on.exit(unlink(temp), add = TRUE)
  saveRDS(value, temp, version = 3)
  if (!file.copy(temp, path, overwrite = TRUE)) stop("Could not save checkpoint.", call. = FALSE)
}

#' Resume a checkpointed attack
#' @param file RDS path written by [attack()].
#' @param max_refits,max_seconds New per-invocation budgets.
#' @return A `falsifyr_attack` result. Completed families are reused; unfinished
#'   families restart deterministically.
#' @export
resume_attack <- function(file, max_refits = Inf, max_seconds = Inf) {
  saved <- readRDS(file)
  if (!identical(saved$version, 1L) || is.null(saved$options)) {
    stop("Not a falsifyr checkpoint.", call. = FALSE)
  }
  check_scalar(max_refits, "max_refits", 0, Inf, integer = TRUE)
  check_scalar(max_seconds, "max_seconds", 0, Inf)
  args <- saved$options
  args$control$max_refits <- max_refits
  args$control$max_seconds <- max_seconds
  args$control$checkpoint <- NULL
  attr(saved$model, "falsifyr_completed") <- saved$completed
  result <- do.call(attack, c(list(model = saved$model, data = saved$data), args))
  # Rewrite only after a successful resume, preserving the previous checkpoint
  # if user code or model initialization fails.
  context <- result$replay$context
  context$control$checkpoint <- file
  context$options$control$checkpoint <- file
  write_checkpoint(context)
  result$runtime$checkpoint <- file
  result
}

finish_attack <- function(result, model, rows, parallel_enabled) {
  context <- attack_context(model)
  table <- result$attacks
  order <- unique(c(context$control$family_order, table$attack_family))
  table$family_priority <- match(table$attack_family, order)
  table$distance_unit <- vapply(seq_len(nrow(table)), function(i) {
    distance_unit(table$attack_family[i], table$payload[[i]])
  }, "")
  result$attacks <- rank_attack_leaderboard(table)
  result$smallest_kill <- pick_smallest_kill(result$attacks)
  result$survival_score <- score_survival(table, result$smallest_kill)
  result$verdict <- verdict_from_score(result$survival_score)
  result$coverage <- do.call(rbind, lapply(rows, attr, "coverage"))
  rownames(result$coverage) <- NULL
  result$family_summary <- summarize_families(table)
  result$runtime$parallel <- parallel_enabled
  result$runtime$checkpoint <- context$control$checkpoint
  result$runtime$search_complete <- all(result$coverage$complete)
  result$runtime$ranking <- "Family priority, then distance within family; no common cross-family distance."
  result$settings <- list(
    constraints = context$constraints, design = context$design,
    control = context$control, spec = context$spec
  )
  result$replay <- list(
    model = context$source_model, data = context$original,
    options = context$options, context = context
  )
  result
}

unique_attack_variants <- function(table) {
  table[!duplicated(table$attack_id), , drop = FALSE]
}

summarize_families <- function(table) {
  if (!nrow(table)) {
    return(data.frame())
  }
  do.call(rbind, lapply(split(table, table$attack_family), function(x) {
    tested <- x$status %in% c("killed", "survived")
    data.frame(
      attack_family = x$attack_family[1], tested = sum(tested),
      killed = sum(x$killed %in% TRUE), unavailable = sum(!tested),
      stringsAsFactors = FALSE
    )
  }))
}

distance_unit <- function(family, payload) {
  if (!is.null(payload$unit)) {
    return(payload$unit)
  }
  switch(family,
    row_deletion = if (identical(payload$method, "grouped")) "fraction of groups" else "fraction of rows",
    measurement_error = if (identical(payload$method, "binary_flip")) "fraction of labels" else "noise SD / original SD",
    specification = "fraction of adjustment terms",
    covariate = "term removed",
    standard_error = "inference method",
    split = "holdout fraction",
    placebo = "placebo rate",
    missingness = "imputation method",
    "method"
  )
}

unavailable_attack <- function(family, claim, reason) {
  attack_result(
    family, family_label(family), "unavailable", FALSE, claim,
    NA_real_, 0, reason, list()
  )
}

constrained_row_search <- function(model, claim, data, intensity, alpha, kill_rule, cluster) {
  context <- attack_context(model)
  unit <- context$constraints$unit
  groups <- if (is.null(unit)) {
    as.list(seq_len(nrow(data)))
  } else {
    unname(split(seq_len(nrow(data)), data[[unit]]))
  }
  max_k <- min(length(groups) - 1L, switch(intensity,
    fast = 5L,
    normal = 20L,
    deep = 40L,
    insane = 60L
  ))
  curve <- list()
  selected <- integer()
  best <- NULL
  evaluated <- 0L
  failed <- 0L
  certified <- context$control$exact > 0
  for (k in seq_len(max(0L, max_k))) {
    total <- choose(length(groups), k)
    exhaustive <- certified && is.finite(total) && total <= context$control$exact - evaluated
    if (certified && !exhaustive) break
    candidates <- if (exhaustive) {
      utils::combn(seq_along(groups), k, simplify = FALSE)
    } else {
      lapply(setdiff(seq_along(groups), selected), function(i) c(selected, i))
    }
    trials <- list()
    for (candidate in candidates) {
      rows <- sort(unlist(groups[candidate], use.names = FALSE))
      if (length(rows) > floor(context$constraints$max_delete * nrow(data))) next
      rejected_before <- context$rejected
      value <- evaluate_row_subset(model, claim, data, rows, alpha, kill_rule)
      evaluated <- evaluated + 1L
      if (is.null(value)) {
        if (context$rejected == rejected_before) failed <- failed + 1L
      } else {
        value$selected <- candidate
        trials[[length(trials) + 1L]] <- value
      }
      if (context$exhausted) break
    }
    if (!length(trials)) break
    best <- trials[[which.max(vapply(trials, `[[`, 0, "progress"))]]
    selected <- best$selected
    curve[[length(curve) + 1L]] <- row_curve_step(best)
    kills <- Filter(function(x) isTRUE(x$killed), trials)
    if (length(kills)) {
      best <- kills[[which.min(vapply(kills, function(x) length(x$rows), 0L))]]
      break
    }
    if (context$exhausted) break
  }
  if (is.null(best)) {
    return(unavailable_attack("row_deletion", claim, "No admissible row-deletion refits within the search limits."))
  }
  certificate <- if (certified && failed == 0L && !context$exhausted && isTRUE(best$killed)) {
    if (is.null(unit)) {
      "minimum verified within the constrained row-deletion search"
    } else {
      "minimum number of complete units verified within the constrained search"
    }
  } else {
    "smallest kill found; minimum not certified"
  }
  result <- attack_result(
    "row_deletion", "Constrained row deletion",
    if (best$killed) "killed" else "survived", best$killed, best$claim,
    if (is.null(unit)) length(best$rows) / nrow(data) else length(best$selected) / length(groups),
    if (best$killed) severity_from_distance(length(best$rows) / nrow(data)) else 0,
    if (best$killed) certificate else "No kill found within the stated search space and budget.",
    list(
      rows = best$rows, row_ids = rownames(data)[best$rows], method = if (certified) "exhaustive" else "greedy_units",
      minimum_verified = certified && failed == 0L && !context$exhausted && best$killed,
      candidates = evaluated, failed_candidates = failed,
      unit = if (is.null(unit)) "fraction of rows" else "fraction of complete units",
      curve = do.call(rbind, curve)
    )
  )
  if (!is.null(cluster) && is.null(unit)) {
    result <- bind_attack_rows(list(result, attack_group_deletion(model, claim, data, cluster, intensity, alpha, kill_rule)))
  }
  result
}
