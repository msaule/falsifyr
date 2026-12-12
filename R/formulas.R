# fixest stores fixed effects after a top-level |. Formula operations on the
# linear component must not treat a fixed-effect expression as a covariate.
linear_formula <- function(formula) {
  rhs <- formula[[3]]
  while (is.call(rhs) && identical(rhs[[1]], as.name("|"))) rhs <- rhs[[2]]
  formula[[3]] <- rhs
  formula
}

formula_terms <- function(formula) attr(stats::terms(linear_formula(formula)), "term.labels")
