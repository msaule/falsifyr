# Compare robustness across analysis versions

Compatibility covers claim definition, alpha, direction, kill rule,
design, constraints, seed, family selection and search settings. Data
and fitted estimates may differ. Incompatible runs remain inspectable
but must not be interpreted as changes under a matched robustness
protocol.

## Usage

``` r
compare_attacks(before, after)
```

## Arguments

- before, after:

  Attack results.

## Value

A list with `compatible`, reasons, and an outer-joined attack table.
