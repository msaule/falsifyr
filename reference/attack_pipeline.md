# Attack a user-supplied analysis pipeline

Each named variant transforms the original raw data before `fit` is
rerun. Distances express the user's declared cost of changing
preprocessing, not the fraction of observations changed. The same fit
function is used for every variant. The original data are never
modified.

## Usage

``` r
attack_pipeline(
  data,
  fit,
  variants,
  costs = stats::setNames(rep(1, length(variants)), names(variants)),
  ...
)
```

## Arguments

- data:

  Original raw data frame.

- fit:

  Function taking a data frame and returning a supported model.

- variants:

  Named list of data transformation functions.

- costs:

  Named numeric costs, one per variant.

- ...:

  Further arguments to
  [`attack()`](https://msaule.dev/falsifyr/reference/attack.md).

## Value

A `falsifyr_attack` including preprocessing candidates.
