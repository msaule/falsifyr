#' Define a custom perturbation family
#'
#' The callback receives `(model, data, claim, refit)`. Use `refit(data,
#' formula = NULL)` so constraints and budgets apply. Return a list of
#' candidates; each candidate is a list with `model`, nonnegative `distance`,
#' and optional `label`. Distances must have the declared unit. Callbacks which
#' bypass `refit` cannot be included in refit counts or budget enforcement.
#' @param name Unique lower-case family name.
#' @param run Function returning candidate fitted models.
#' @param unit Natural unit of the perturbation distance.
#' @return An extension for the `extensions` list in [attack()].
#' @export
attack_extension <- function(name, run, unit) {
  check_names(name, "name", scalar = TRUE)
  check_names(unit, "unit", scalar = TRUE)
  if (!grepl("^[a-z][a-z0-9_]*$", name) || name %in% c(known_attack_families(), extended_attack_families())) {
    stop("Choose a unique lower-case extension name.", call. = FALSE)
  }
  if (!is.function(run)) stop("`run` must be a function.", call. = FALSE)
  structure(list(name = name, run = run, unit = unit), class = "falsifyr_extension")
}

extended_attack_families <- function() c("cluster_inference", "confounding", "mnar", "combined")

select_attack_families <- function(attacks, profile, extensions) {
  if (!is.list(extensions) || any(!vapply(extensions, inherits, logical(1), "falsifyr_extension"))) {
    stop("`extensions` must be a list of attack_extension() objects.", call. = FALSE)
  }
  names <- vapply(extensions, `[[`, "", "name")
  if (anyDuplicated(names)) stop("Extension names must be unique.", call. = FALSE)
  additional <- c(extended_attack_families(), names)
  if (is.null(attacks)) attacks <- c(default_attack_families(profile), names)
  if (!is.character(attacks) || anyNA(attacks)) stop("`attacks` must be a character vector.", call. = FALSE)
  base <- normalize_attack_families(setdiff(attacks, additional), profile)
  base$families <- unique(c(base$families, intersect(attacks, additional)))
  base
}

run_extended_family <- function(family, model, claim, model_data, original_data,
                                row_data, cluster, intensity, alpha, kill_rule, seed) {
  context <- attack_context(model)
  extension <- context$extensions[[family]]
  if (!is.null(extension)) {
    candidates <- extension$run(
      model, original_data, claim,
      function(data, formula = NULL) refit_model(model, data, formula)
    )
    if (!is.list(candidates)) stop("Extension must return a list of candidates.", call. = FALSE)
    rows <- lapply(seq_along(candidates), function(i) {
      candidate <- candidates[[i]]
      check_scalar(candidate$distance, "candidate distance", 0, Inf)
      if (!is.finite(candidate$distance)) stop("Candidate distance must be finite.", call. = FALSE)
      c_i <- extract_claim(candidate$model, claim$term,
        alpha = alpha,
        alternative = claim$alternative, kill_rule = kill_rule
      )
      candidate_attack(
        family, candidate$label %||% paste(family, i), c_i, claim,
        candidate$distance, list(unit = extension$unit)
      )
    })
    if (!length(rows)) {
      return(unavailable_attack(family, claim, "Extension returned no candidates."))
    }
    return(bind_attack_rows(rows))
  }
  switch(family,
    cluster_inference = attack_cluster_inference(model, claim, model_data, cluster, seed),
    confounding = attack_confounding(model, claim),
    mnar = attack_mnar(model, claim, original_data, seed),
    combined = attack_combined(model, claim, row_data, intensity, seed)
  )
}

candidate_attack <- function(family, label, perturbed, original, distance, payload = list()) {
  valid <- switch(original$kill_rule,
    p_over_alpha = is.finite(perturbed$p_value),
    ci_crosses_zero = is.finite(perturbed$conf_low) && is.finite(perturbed$conf_high),
    is.finite(perturbed$estimate)
  )
  if (!valid) {
    return(unavailable_attack(family, original, paste(label, "did not provide the evidence required by the kill rule.")))
  }
  killed <- is_killed(perturbed, original, original$alpha, original$kill_rule)
  attack_result(
    family, label, if (killed) "killed" else "survived", killed,
    perturbed, distance, if (killed) 25 else 0,
    paste0(label, ": estimate = ", fmt_num(perturbed$estimate), "; p = ", fmt_p(perturbed$p_value)), payload
  )
}

attack_cluster_inference <- function(model, claim, data, cluster, seed) {
  context <- attack_context(model)
  group <- cluster %||% context$design$group
  if (is.null(group) || !group %in% names(data)) {
    return(unavailable_attack("cluster_inference", claim, "Supply cluster or design$group, and its source data."))
  }
  if (!is.null(context$spec)) {
    return(design_bootstrap(model, claim, data, seed, group = group))
  }
  rows <- list()
  if (requireNamespace("sandwich", quietly = TRUE)) {
    covariance <- try(sandwich::vcovCL(model, cluster = data[[group]], type = "HC1"), silent = TRUE)
    if (!inherits(covariance, "try-error") && claim$term %in% rownames(covariance)) {
      adjusted <- inference_claim(
        claim, sqrt(covariance[claim$term, claim$term]),
        length(unique(data[[group]])) - 1
      )
      rows[[length(rows) + 1L]] <- candidate_attack(
        "cluster_inference", "Cluster-robust HC1", adjusted, claim, 1,
        list(method = "HC1", cluster = group, unit = "inference method")
      )
    }
  }
  if (requireNamespace("clubSandwich", quietly = TRUE)) {
    table <- try(clubSandwich::coef_test(model, vcov = "CR2", cluster = data[[group]], test = "Satterthwaite"), silent = TRUE)
    if (!inherits(table, "try-error") && claim$term %in% rownames(table)) {
      adjusted <- inference_claim(claim, table[claim$term, "SE"], table[claim$term, "df_Satt"])
      rows[[length(rows) + 1L]] <- candidate_attack(
        "cluster_inference", "CR2 Satterthwaite", adjusted, claim, 1,
        list(method = "CR2", cluster = group, unit = "inference method")
      )
    }
  }
  if (requireNamespace("fwildclusterboot", quietly = TRUE) && inherits(model, c("lm", "fixest"))) {
    method_warnings <- character()
    boot <- try(withCallingHandlers(with_local_seed(seed, {
      getExportedValue("fwildclusterboot", "boottest")(model, param = claim$term,
                                                       clustid = group, B = context$control$bootstrap_reps, engine = "R",
                                                       conf_int = context$control$bootstrap_reps >= 100,
                                                       sampling = "standard", sign_level = claim$alpha)
    }), warning = function(w) {
      method_warnings <<- c(method_warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    }), silent = TRUE)
    if (!inherits(boot, "try-error")) {
      adjusted <- claim
      adjusted$p_value <- as.numeric(if (claim$alternative == "two.sided") boot$p_val else if ((claim$alternative == "greater") == (claim$estimate >= 0)) boot$p_val / 2 else 1 - boot$p_val / 2)
      ci <- try(stats::confint(boot), silent = TRUE)
      adjusted$conf_low <- adjusted$conf_high <- NA_real_
      if (!inherits(ci, "try-error") && length(ci) == 2L) {
        adjusted$conf_low <- as.numeric(ci)[1]
        adjusted$conf_high <- as.numeric(ci)[2]
      }
      rows[[length(rows) + 1L]] <- candidate_attack(
        "cluster_inference", "Wild cluster bootstrap", adjusted, claim, 1,
        list(
          method = "wild_cluster_bootstrap", cluster = group, B = context$control$bootstrap_reps,
          seed = seed, method_warnings = method_warnings, unit = "inference method"
        )
      )
    } else {
      rows[[length(rows) + 1L]] <- unavailable_attack(
        "cluster_inference", claim,
        paste("Wild cluster bootstrap failed:", conditionMessage(attr(boot, "condition")))
      )
    }
  } else {
    rows[[length(rows) + 1L]] <- unavailable_attack(
      "cluster_inference", claim,
      "Wild cluster bootstrap requires fwildclusterboot and an lm or fixest model."
    )
  }
  if (!length(rows)) {
    return(unavailable_attack("cluster_inference", claim, "No supported cluster-inference method was available."))
  }
  bind_attack_rows(rows)
}

inference_claim <- function(claim, se, df) {
  adjusted <- claim
  adjusted$std_error <- se
  adjusted$statistic <- claim$estimate / se
  adjusted$p_value <- if (claim$alternative == "two.sided") {
    2 * stats::pt(abs(adjusted$statistic), df, lower.tail = FALSE)
  } else {
    stats::pt(adjusted$statistic, df, lower.tail = claim$alternative == "less")
  }
  critical <- stats::qt(1 - claim$alpha / 2, df)
  adjusted$conf_low <- claim$estimate - critical * se
  adjusted$conf_high <- claim$estimate + critical * se
  adjusted
}

attack_confounding <- function(model, claim) {
  require_optional("sensemakr")
  if (!inherits(model, "lm") || inherits(model, "glm") || !is.null(attack_context(model)$spec)) {
    return(unavailable_attack("confounding", claim, "Confounding sensitivity currently supports unweighted OLS coefficient claims."))
  }
  if (!is.null(stats::weights(model))) {
    return(unavailable_attack("confounding", claim, "Weighted OLS confounding sensitivity is not supported."))
  }
  context <- attack_context(model)
  sensitivity <- sensemakr::sensemakr(model,
    treatment = claim$term,
    benchmark_covariates = if (length(context$control$benchmarks)) context$control$benchmarks else NULL,
    alpha = claim$alpha
  )
  rows <- lapply(context$control$confounding_grid, function(r2) {
    estimate <- sensemakr::adjusted_estimate(
      estimate = claim$estimate,
      se = claim$std_error, dof = stats::df.residual(model), r2dz.x = r2, r2yz.dx = r2
    )
    se <- sensemakr::adjusted_se(se = claim$std_error, dof = stats::df.residual(model), r2dz.x = r2, r2yz.dx = r2)
    adjusted <- claim
    adjusted$estimate <- as.numeric(estimate)
    adjusted <- inference_claim(adjusted, as.numeric(se), stats::df.residual(model) - 1)
    candidate_attack(
      "confounding", paste0("Unmeasured confounding R2 = ", r2), adjusted, claim, r2,
      list(
        unit = "partial R-squared in both exposure and outcome", r2 = r2,
        robustness_value = sensitivity$sensitivity_stats$rv_q,
        significance_robustness_value = sensitivity$sensitivity_stats$rv_qa,
        bounds = sensitivity$bounds, benchmarks = context$control$benchmarks
      )
    )
  })
  bind_attack_rows(rows)
}

attack_mnar <- function(model, claim, data, seed) {
  require_optional("mice")
  if (!inherits(model, "lm") || inherits(model, "glm") || !is.null(attack_context(model)$spec)) {
    return(unavailable_attack("mnar", claim, "MNAR sensitivity currently supports OLS coefficient claims."))
  }
  outcome <- claim$outcome
  if (!outcome %in% names(data) || !is.numeric(data[[outcome]]) || !anyNA(data[[outcome]])) {
    return(unavailable_attack("mnar", claim, "MNAR sensitivity needs a numeric outcome with missing values in the original data."))
  }
  context <- attack_context(model)
  needed <- all.vars(stats::formula(model))
  imputation_data <- data[, needed, drop = FALSE]
  if (!is.null(stats::weights(model))) {
    return(unavailable_attack("mnar", claim, "Weighted MNAR sensitivity is not supported."))
  }
  rows <- lapply(context$control$mnar_deltas, function(delta) {
    method <- mice::make.method(imputation_data)
    method[outcome] <- "mnar.norm"
    blots <- stats::setNames(list(list(ums = as.character(delta))), outcome)
    imputed <- with_local_seed(seed, mice::mice(imputation_data,
      m = context$control$imputations, maxit = context$control$imputation_iterations,
      method = method, blots = blots, seed = seed, printFlag = FALSE
    ))
    estimates <- errors <- numeric(context$control$imputations)
    for (i in seq_along(estimates)) {
      completed <- data
      completed[, needed] <- mice::complete(imputed, i)
      fit <- refit_model(model, completed)
      extracted <- extract_claim(fit, claim$term, alpha = claim$alpha, alternative = claim$alternative, kill_rule = claim$kill_rule)
      estimates[i] <- extracted$estimate
      errors[i] <- extracted$std_error^2
    }
    pooled <- mice::pool.scalar(estimates, errors, n = nrow(data), k = length(stats::coef(model)))
    adjusted <- claim
    adjusted$estimate <- pooled$qbar
    adjusted <- inference_claim(adjusted, sqrt(pooled$t), pooled$df)
    candidate_attack(
      "mnar", paste0("MNAR outcome shift = ", delta), adjusted, claim, abs(delta),
      list(
        delta = delta, unit = "outcome units", method = "mice_NARFCS",
        imputations = length(estimates), estimates = estimates, variances = errors,
        pooled_variance = pooled$t, df = pooled$df, seed = seed
      )
    )
  })
  bind_attack_rows(rows)
}

attack_combined <- function(model, claim, data, intensity, seed) {
  context <- attack_context(model)
  variable <- claim$outcome
  if (!variable %in% names(data) || !is.numeric(data[[variable]]) || is_binary_variable(data[[variable]])) {
    return(unavailable_attack("combined", claim, "Combined deletion/noise requires a continuous numeric outcome."))
  }
  unit <- context$constraints$unit
  groups <- if (is.null(unit)) {
    as.list(rank_rows_for_claim(model, claim))
  } else {
    unname(split(seq_len(nrow(data)), data[[unit]]))
  }
  noise <- context$control$noise_grid
  noise <- noise[noise <= context$constraints$max_noise]
  if (!length(noise)) {
    return(unavailable_attack("combined", claim, "No permitted noise levels."))
  }
  direction <- with_local_seed(seed, stats::rnorm(nrow(data)))
  sd <- stats::sd(data[[variable]])
  rows <- list()
  for (k in seq_len(min(context$control$combined_rows, length(groups) - 1L))) {
    removed <- sort(unlist(groups[seq_len(k)], use.names = FALSE))
    for (level in noise) {
      changed <- data
      changed[[variable]] <- changed[[variable]] + direction * sd * level
      fit <- try(refit_model(model, changed[-removed, , drop = FALSE]), silent = TRUE)
      if (inherits(fit, "try-error")) next
      extracted <- extract_claim(fit, claim$term, alpha = claim$alpha, alternative = claim$alternative, kill_rule = claim$kill_rule)
      rows[[length(rows) + 1L]] <- candidate_attack(
        "combined", paste0("Delete ", k, " units; noise SD = ", level),
        extracted, claim, k, list(
          unit = "units removed; noise SD reported separately",
          rows = removed, row_ids = rownames(data)[removed], noise_sd = level,
          components = c(deleted_units = k, noise_sd = level), seed = seed
        )
      )
    }
  }
  if (!length(rows)) {
    return(unavailable_attack("combined", claim, "No admissible combined perturbations."))
  }
  bind_attack_rows(rows)
}
