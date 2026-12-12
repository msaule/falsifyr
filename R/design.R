has_dependent_design <- function(design) !is.null(design$group) || !is.null(design$time)

design_units <- function(data, design) {
  if (!is.null(design$group)) {
    return(unname(split(seq_len(nrow(data)), data[[design$group]])))
  }
  order <- order(data[[design$time]])
  split(order, ceiling(seq_along(order) / design$block_size))
}

run_design_family <- function(family, model, claim, data, alpha, kill_rule, seed) {
  design <- attack_context(model)$design
  if (family == "standard_error") {
    return(design_bootstrap(model, claim, data, seed))
  }
  if (family == "placebo") {
    return(unavailable_attack(
      "placebo", claim,
      "Dependent observations require a study-specific exchangeability rule; supply a placebo extension."
    ))
  }
  candidates <- list()
  if (!is.null(design$group)) {
    for (group in unique(data[[design$group]])) {
      keep <- which(data[[design$group]] != group)
      candidates[[length(candidates) + 1L]] <- list(
        rows = keep,
        label = paste0("Leave out ", design$group, " = ", group), method = "leave_one_group_out"
      )
    }
  }
  if (!is.null(design$time)) {
    times <- sort(unique(data[[design$time]]))
    for (fraction in c(0.2, 0.3)) {
      last <- times[max(1L, floor(length(times) * (1 - fraction)))]
      candidates[[length(candidates) + 1L]] <- list(
        rows = which(data[[design$time]] <= last),
        label = paste0("Chronological holdout ", fraction), method = "chronological"
      )
    }
  }
  rows <- lapply(candidates, function(candidate) {
    fit <- try(refit_model(model, data[candidate$rows, , drop = FALSE]), silent = TRUE)
    if (inherits(fit, "try-error")) {
      return(NULL)
    }
    extracted <- extract_claim(fit, claim$term,
      alpha = alpha,
      alternative = claim$alternative, kill_rule = kill_rule
    )
    candidate_attack(
      "split", candidate$label, extracted, claim,
      1 - length(candidate$rows) / nrow(data), list(
        method = candidate$method,
        unit = "holdout fraction", row_ids = rownames(data)[-candidate$rows]
      )
    )
  })
  rows <- Filter(Negate(is.null), rows)
  if (!length(rows)) {
    return(unavailable_attack("split", claim, "No valid design-preserving splits."))
  }
  bind_attack_rows(rows)
}

design_bootstrap <- function(model, claim, data, seed, group = NULL) {
  context <- attack_context(model)
  design <- context$design
  if (!is.null(group)) design$group <- group
  units <- design_units(data, design)
  if (length(units) < 3L) {
    return(unavailable_attack("standard_error", claim, "At least three resampling units are required."))
  }
  reps <- context$control$bootstrap_reps
  estimates <- with_local_seed(seed, {
    values <- rep(NA_real_, reps)
    for (i in seq_len(reps)) {
      sampled <- sample.int(length(units), length(units), replace = TRUE)
      index <- unlist(units[sampled], use.names = FALSE)
      fit <- try(refit_model(model, data[index, , drop = FALSE]), silent = TRUE)
      if (inherits(fit, "try-error")) next
      extracted <- try(extract_claim(fit, claim$term,
                         alpha = claim$alpha,
                         alternative = claim$alternative, kill_rule = claim$kill_rule
                       ), silent = TRUE)
      if (!inherits(extracted, "try-error")) values[i] <- extracted$estimate
    }
    values
  })
  valid <- estimates[is.finite(estimates)]
  family <- if (context$family == "cluster_inference") "cluster_inference" else "standard_error"
  if (length(valid) < max(2L, ceiling(0.8 * reps))) {
    return(unavailable_attack(family, claim, "Fewer than 80% of design bootstrap refits produced valid claims."))
  }
  adjusted <- claim
  centered <- valid - claim$estimate
  adjusted$p_value <- if (claim$alternative == "two.sided") {
    (1 + sum(abs(centered) >= abs(claim$estimate))) / (length(valid) + 1)
  } else if (claim$alternative == "greater") {
    (1 + sum(centered >= claim$estimate)) / (length(valid) + 1)
  } else {
    (1 + sum(centered <= claim$estimate)) / (length(valid) + 1)
  }
  ci <- stats::quantile(valid, c(claim$alpha / 2, 1 - claim$alpha / 2), names = FALSE)
  adjusted$conf_low <- ci[1]
  adjusted$conf_high <- ci[2]
  adjusted$std_error <- stats::sd(valid)
  candidate_attack(
    family, if (is.null(design$group)) "Time-block bootstrap" else "Group bootstrap",
    adjusted, claim, 1, list(
      method = "design_bootstrap", B = reps,
      successful = length(valid), estimates = valid, design = design,
      unit = "resampling method", seed = seed
    )
  )
}
