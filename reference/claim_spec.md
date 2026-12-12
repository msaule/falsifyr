# Define a quantity of interest to attack

The callback must return exactly one row with `estimate` and
`std.error`. Optional `df` selects a t reference distribution; otherwise
normal inference is used. Reference data stay fixed across refits,
keeping the target population constant. The callback must refit no
models itself if budgets and coverage are to include all fitting work.

## Usage

``` r
claim_spec(estimate, term, label = term, scale = "response", reference = NULL)
```

## Arguments

- estimate:

  Function of `(model, data)` returning one estimate row.

- term:

  Formula variable identifying the exposure being attacked.

- label:

  Human-readable description of the claim.

- scale:

  Explicit effect scale, such as `"risk difference"`.

- reference:

  Optional fixed reference data for standardization.

## Value

A claim specification for the `claim` argument of
[`attack()`](https://msaule.dev/falsifyr/reference/attack.md).
