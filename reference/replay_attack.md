# Reproduce an individual attack

A saved refit recipe reproduces the exact changed data and formula.
Aggregate or inference-only attacks rerun their deterministic family and
verify its reported estimate and p-value. This distinction is returned
in `mode`. A refit must reproduce its numerical evidence before
`verified` is true; replay is not a certification of statistical
correctness.

## Usage

``` r
replay_attack(result, attack_id = NULL, data = NULL)
```

## Arguments

- result:

  An attack result, or the `bundle.rds` path from
  [`export_bundle()`](https://msaule.dev/falsifyr/reference/export_bundle.md).

- attack_id:

  Attack identifier; defaults to the selected smallest kill, or the
  first completed attack when no kill was found.

- data:

  Optional original data, checked against the saved fingerprint.

## Value

A list with reproduced evidence, verification status and replay mode.
