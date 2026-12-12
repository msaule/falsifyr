# Configure search budgets and optional attack families

Budgets are checked between refits. Checkpoints store completed
families; an interrupted family restarts from its seed when resumed.
They contain source data and fitted objects and should be stored like
the source data.

## Usage

``` r
attack_control(
  max_refits = Inf,
  max_seconds = Inf,
  checkpoint = NULL,
  exact = 0L,
  benchmarks = character(),
  confounding_grid = c(0.01, 0.025, 0.05, 0.1),
  mnar_deltas = c(-1, 0, 1),
  imputations = 5L,
  imputation_iterations = 5L,
  noise_grid = c(0.025, 0.05, 0.1),
  combined_rows = 2L,
  bootstrap_reps = 199L,
  family_order = character()
)
```

## Arguments

- max_refits:

  Maximum attempted refits per invocation.

- max_seconds:

  Soft elapsed-time limit in seconds.

- checkpoint:

  Optional new RDS checkpoint path. Existing files are not overwritten
  by a new run; use
  [`resume_attack()`](https://msaule.dev/falsifyr/reference/resume_attack.md).

- exact:

  Maximum candidate subsets for exhaustive row deletion. Zero uses the
  existing approximate search.

- benchmarks:

  Covariates for the optional confounding attack.

- confounding_grid:

  Partial R-squared values to search.

- mnar_deltas:

  Numeric shifts of the incomplete outcome, in outcome units, for the
  optional MNAR attack.

- imputations:

  Number of multiple imputations (at least two).

- imputation_iterations:

  Number of imputation iterations.

- noise_grid:

  Noise SD multipliers for combined attacks.

- combined_rows:

  Maximum rows (or complete units) removed by combined attacks. Both
  components must be nonzero.

- bootstrap_reps:

  Replicates for design and cluster bootstrap methods.

- family_order:

  Optional explicit priority order across attack families. This is a
  reporting preference, not a common distance scale.

## Value

A control specification for
[`attack()`](https://msaule.dev/falsifyr/reference/attack.md).
