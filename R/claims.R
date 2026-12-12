#' Define a quantity of interest to attack
#'
#' The callback must return exactly one row with `estimate` and `std.error`.
#' Optional `df` selects a t reference distribution; otherwise normal inference
#' is used. Reference data stay fixed across refits, keeping the target
#' population constant. The callback must refit no models itself if budgets
#' and coverage are to include all fitting work.
#' @param estimate Function of `(model, data)` returning one estimate row.
#' @param term Formula variable identifying the exposure being attacked.
#' @param label Human-readable description of the claim.
#' @param scale Explicit effect scale, such as `"risk difference"`.
#' @param reference Optional fixed reference data for standardization.
#' @return A claim specification for the `claim` argument of [attack()].
#' @export
claim_spec <- function(estimate, term, label = term, scale = "response", reference = NULL) {
  if (!is.function(estimate)) stop("`estimate` must be a function.", call. = FALSE)
  check_names(term, "term", scalar = TRUE)
  check_names(label, "label", scalar = TRUE)
  check_names(scale, "scale", scalar = TRUE)
  if (!is.null(reference) && !is.data.frame(reference)) stop("`reference` must be a data frame.", call. = FALSE)
  structure(list(
    estimate = estimate, term = term, label = label,
    scale = scale, reference = reference
  ), class = "falsifyr_claim_spec")
}

#' Define an average comparison or a coefficient contrast
#' @param variable Exposure column for an average comparison.
#' @param values Optional pair of exposure values to compare.
#' @param reference Optional fixed standardization data.
#' @param label Description of the comparison.
#' @param scale Effect scale label.
#' @return A [claim_spec()]. Average comparisons require the optional
#'   marginaleffects package. Contrasts use the fitted covariance matrix.
#' @export
comparison_claim <- function(variable, values = NULL, reference = NULL,
                             label = variable, scale = "risk difference") {
  check_names(variable, "variable", scalar = TRUE)
  if (!is.null(values) && (length(values) != 2L || anyNA(values))) {
    stop("`values` must contain two non-missing values.", call. = FALSE)
  }
  spec <- claim_spec(function(model, data) {
    require_optional("marginaleffects")
    variables <- if (is.null(values)) variable else stats::setNames(list(values), variable)
    out <- marginaleffects::avg_comparisons(model,
      variables = variables,
      newdata = data, type = "response"
    )
    as.data.frame(out)
  }, variable, label, scale, reference)
  spec$parameters <- list(variable = variable, values = values)
  spec
}

#' @rdname comparison_claim
#' @param weights Named numeric coefficient weights, including `(Intercept)`
#'   if required. All names must exist after each refit.
#' @param term Exposure formula variable which must remain in the model.
#' @export
contrast_claim <- function(weights, term, label = term, scale = "coefficient contrast") {
  if (!is.numeric(weights) || !length(weights) || any(!is.finite(weights)) ||
        is.null(names(weights)) || anyDuplicated(names(weights)) || any(!nzchar(names(weights)))) {
    stop("`weights` must be a finite, named numeric vector with unique names.", call. = FALSE)
  }
  spec <- claim_spec(function(model, data) {
    coefficients <- stats::coef(model)
    if (!all(names(weights) %in% names(coefficients))) stop("Contrast coefficients unavailable.", call. = FALSE)
    covariance <- stats::vcov(model)[names(weights), names(weights), drop = FALSE]
    data.frame(
      estimate = sum(weights * coefficients[names(weights)]),
      std.error = sqrt(drop(crossprod(weights, covariance %*% weights))),
      df = if (inherits(model, "lm") && !inherits(model, "glm")) stats::df.residual(model) else Inf
    )
  }, term, label, scale)
  spec$parameters <- list(weights = weights)
  spec
}

extract_estimand <- function(model, spec, term = NULL, alpha = 0.05,
                             alternative = c("two.sided", "less", "greater"),
                             kill_rule = "p_over_alpha", effect_threshold = NULL, ...) {
  alternative <- match.arg(alternative)
  context <- attack_context(model)
  reference <- spec$reference %||% context$baseline
  bare <- model
  attr(bare, "falsifyr_context") <- NULL
  out <- spec$estimate(bare, reference)
  if (!is.data.frame(out) || nrow(out) != 1L ||
        !all(c("estimate", "std.error") %in% names(out)) ||
        !is.finite(out$estimate) || !is.finite(out$std.error) || out$std.error <= 0) {
    stop("Claim callback must return one finite estimate and positive std.error.", call. = FALSE)
  }
  df <- out$df %||% Inf
  check_scalar(df, "claim df", .Machine$double.eps, Inf)
  statistic <- out$estimate / out$std.error
  two_sided <- 2 * stats::pt(abs(statistic), df = df, lower.tail = FALSE)
  p <- if (alternative == "two.sided") {
    two_sided
  } else {
    stats::pt(statistic, df = df, lower.tail = alternative == "less")
  }
  critical <- stats::qt(1 - alpha / 2, df = df)
  list(
    model_class = class(model)[1], formula = stats::formula(model),
    outcome = all.vars(stats::formula(model))[1], term = spec$term,
    label = spec$label, effect_scale = spec$scale,
    estimate = out$estimate, std_error = out$std.error,
    statistic = statistic, p_value = p,
    conf_low = out$estimate - critical * out$std.error,
    conf_high = out$estimate + critical * out$std.error,
    alpha = alpha, alternative = alternative, kill_rule = kill_rule,
    effect_threshold = effect_threshold
  )
}

require_optional <- function(package) {
  if (!requireNamespace(package, quietly = TRUE)) {
    stop("This method requires the optional ", package, " package.", call. = FALSE)
  }
}
