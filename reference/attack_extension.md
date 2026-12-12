# Define a custom perturbation family

The callback receives `(model, data, claim, refit)`. Use
`refit(data, formula = NULL)` so constraints and budgets apply. Return a
list of candidates; each candidate is a list with `model`, nonnegative
`distance`, and optional `label`. Distances must have the declared unit.
Callbacks which bypass `refit` cannot be included in refit counts or
budget enforcement.

## Usage

``` r
attack_extension(name, run, unit)
```

## Arguments

- name:

  Unique lower-case family name.

- run:

  Function returning candidate fitted models.

- unit:

  Natural unit of the perturbation distance.

## Value

An extension for the `extensions` list in
[`attack()`](https://msaule.dev/falsifyr/reference/attack.md).
