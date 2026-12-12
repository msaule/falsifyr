#' Bound the perturbations an attack may use
#'
#' Constraints apply to refits, not just their reported results. `unit` requires
#' deletion of complete units; it does not change the meaning of `cluster`.
#' Noise limits are standard-deviation multipliers, not absolute cell bounds.
#' @param protect Terms which must remain in the formula.
#' @param max_delete Maximum fraction of original observations removed.
#' @param protect_rows Row names which must remain in deletion attacks.
#' @param unit Optional column identifying indivisible observation units.
#' @param strata Optional column whose remaining levels need `min_n` rows.
#' @param min_n Minimum remaining rows per original stratum.
#' @param max_noise Maximum noise SD divided by the variable's original SD.
#' @return A constraint specification for [attack()].
#' @export
attack_constraints <- function(protect = character(), max_delete = 1,
                               protect_rows = character(), unit = NULL,
                               strata = NULL, min_n = 1L, max_noise = Inf) {
  check_names(protect, "protect")
  check_names(protect_rows, "protect_rows")
  check_scalar(max_delete, "max_delete", 0, 1)
  check_scalar(min_n, "min_n", 1, .Machine$integer.max, integer = TRUE)
  check_scalar(max_noise, "max_noise", 0, Inf)
  structure(
    list(
      protect = protect, max_delete = max_delete,
      protect_rows = protect_rows, unit = normalize_cluster(unit),
      strata = normalize_cluster(strata), min_n = min_n, max_noise = max_noise
    ),
    class = "falsifyr_constraints"
  )
}

#' Describe dependence in the observations
#' @param group Optional column identifying resampling units.
#' @param time Optional ordering column. Equal times remain together in splits.
#' @param block_size Number of consecutive observations per time block.
#' @return A design specification for [attack()].
#' @export
attack_design <- function(group = NULL, time = NULL, block_size = 1L) {
  check_scalar(block_size, "block_size", 1, .Machine$integer.max, integer = TRUE)
  structure(list(
    group = normalize_cluster(group), time = normalize_cluster(time),
    block_size = block_size
  ), class = "falsifyr_design")
}

#' Configure search budgets and optional attack families
#'
#' Budgets are checked between refits. Checkpoints store completed families;
#' an interrupted family restarts from its seed when resumed. They contain
#' source data and fitted objects and should be stored like the source data.
#' @param max_refits Maximum attempted refits per invocation.
#' @param max_seconds Soft elapsed-time limit in seconds.
#' @param checkpoint Optional new RDS checkpoint path. Existing files are not
#'   overwritten by a new run; use [resume_attack()].
#' @param exact Maximum candidate subsets for exhaustive row deletion. Zero
#'   uses the existing approximate search.
#' @param benchmarks Covariates for the optional confounding attack.
#' @param confounding_grid Partial R-squared values to search.
#' @param mnar_deltas Numeric shifts of the incomplete outcome, in outcome
#'   units, for the optional MNAR attack.
#' @param imputations Number of multiple imputations (at least two).
#' @param imputation_iterations Number of imputation iterations.
#' @param noise_grid Noise SD multipliers for combined attacks.
#' @param combined_rows Maximum rows (or complete units) removed by combined
#'   attacks. Both components must be nonzero.
#' @param bootstrap_reps Replicates for design and cluster bootstrap methods.
#' @param family_order Optional explicit priority order across attack families.
#'   This is a reporting preference, not a common distance scale.
#' @return A control specification for [attack()].
#' @export
attack_control <- function(max_refits = Inf, max_seconds = Inf, checkpoint = NULL,
                           exact = 0L, benchmarks = character(),
                           confounding_grid = c(0.01, 0.025, 0.05, 0.1),
                           mnar_deltas = c(-1, 0, 1), imputations = 5L,
                           imputation_iterations = 5L,
                           noise_grid = c(0.025, 0.05, 0.1), combined_rows = 2L,
                           bootstrap_reps = 199L, family_order = character()) {
  for (nm in c("max_refits", "max_seconds", "exact")) {
    check_scalar(get(nm), nm, 0, if (nm == "exact") .Machine$integer.max else Inf, integer = nm != "max_seconds")
  }
  for (nm in c("imputations", "imputation_iterations", "combined_rows", "bootstrap_reps")) {
    check_scalar(get(nm), nm, if (nm == "imputations") 2 else 1, .Machine$integer.max, integer = TRUE)
  }
  check_names(benchmarks, "benchmarks")
  check_names(family_order, "family_order")
  for (nm in c("confounding_grid", "mnar_deltas", "noise_grid")) {
    x <- get(nm)
    if (!is.numeric(x) || !length(x) || any(!is.finite(x))) {
      stop("`", nm, "` must contain finite numbers.", call. = FALSE)
    }
  }
  if (any(confounding_grid <= 0 | confounding_grid >= 1) || any(noise_grid <= 0)) {
    stop("Confounding values must be in (0, 1); noise values must be positive.", call. = FALSE)
  }
  if (!is.null(checkpoint)) check_names(checkpoint, "checkpoint", scalar = TRUE)
  structure(list(
    max_refits = max_refits, max_seconds = max_seconds,
    checkpoint = checkpoint, exact = exact, benchmarks = benchmarks,
    confounding_grid = sort(unique(confounding_grid)), mnar_deltas = sort(unique(mnar_deltas)),
    imputations = imputations, imputation_iterations = imputation_iterations,
    noise_grid = sort(unique(noise_grid)), combined_rows = combined_rows,
    bootstrap_reps = bootstrap_reps, family_order = family_order
  ), class = "falsifyr_control")
}

check_names <- function(x, name, scalar = FALSE) {
  if (!is.character(x) || anyNA(x) || any(!nzchar(x)) ||
        (scalar && length(x) != 1L)) {
    stop("`", name, "` must be ", if (scalar) "one non-empty string" else "a character vector",
      ".",
      call. = FALSE
    )
  }
}

check_scalar <- function(x, name, lower, upper, integer = FALSE) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) || x < lower || x > upper ||
        (integer && is.finite(x) && x != floor(x))) {
    stop("Invalid `", name, "`.", call. = FALSE)
  }
}

attack_context <- function(model) attr(model, "falsifyr_context", exact = TRUE)

with_local_seed <- function(seed, code) {
  present <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (present) previous <- get(".Random.seed", envir = .GlobalEnv)
  on.exit(if (present) {
    assign(".Random.seed", previous, envir = .GlobalEnv)
  } else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
    rm(".Random.seed", envir = .GlobalEnv)
  }, add = TRUE)
  set.seed(seed)
  force(code)
}
