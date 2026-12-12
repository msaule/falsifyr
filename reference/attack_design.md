# Describe dependence in the observations

Describe dependence in the observations

## Usage

``` r
attack_design(group = NULL, time = NULL, block_size = 1L)
```

## Arguments

- group:

  Optional column identifying resampling units.

- time:

  Optional ordering column. Equal times remain together in splits.

- block_size:

  Number of consecutive observations per time block.

## Value

A design specification for
[`attack()`](https://msaule.dev/falsifyr/reference/attack.md).
