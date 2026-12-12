# Resume a checkpointed attack

Resume a checkpointed attack

## Usage

``` r
resume_attack(file, max_refits = Inf, max_seconds = Inf)
```

## Arguments

- file:

  RDS path written by
  [`attack()`](https://msaule.dev/falsifyr/reference/attack.md).

- max_refits, max_seconds:

  New per-invocation budgets.

## Value

A `falsifyr_attack` result. Completed families are reused; unfinished
families restart deterministically.
