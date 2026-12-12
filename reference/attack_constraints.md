# Bound the perturbations an attack may use

Constraints apply to refits, not just their reported results. `unit`
requires deletion of complete units; it does not change the meaning of
`cluster`. Noise limits are standard-deviation multipliers, not absolute
cell bounds.

## Usage

``` r
attack_constraints(
  protect = character(),
  max_delete = 1,
  protect_rows = character(),
  unit = NULL,
  strata = NULL,
  min_n = 1L,
  max_noise = Inf
)
```

## Arguments

- protect:

  Terms which must remain in the formula.

- max_delete:

  Maximum fraction of original observations removed.

- protect_rows:

  Row names which must remain in deletion attacks.

- unit:

  Optional column identifying indivisible observation units.

- strata:

  Optional column whose remaining levels need `min_n` rows.

- min_n:

  Minimum remaining rows per original stratum.

- max_noise:

  Maximum noise SD divided by the variable's original SD.

## Value

A constraint specification for
[`attack()`](https://msaule.dev/falsifyr/reference/attack.md).
