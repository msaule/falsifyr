# Define an average comparison or a coefficient contrast

Define an average comparison or a coefficient contrast

## Usage

``` r
comparison_claim(
  variable,
  values = NULL,
  reference = NULL,
  label = variable,
  scale = "risk difference"
)

contrast_claim(weights, term, label = term, scale = "coefficient contrast")
```

## Arguments

- variable:

  Exposure column for an average comparison.

- values:

  Optional pair of exposure values to compare.

- reference:

  Optional fixed standardization data.

- label:

  Description of the comparison.

- scale:

  Effect scale label.

- weights:

  Named numeric coefficient weights, including `(Intercept)` if
  required. All names must exist after each refit.

- term:

  Exposure formula variable which must remain in the model.

## Value

A [`claim_spec()`](https://msaule.dev/falsifyr/reference/claim_spec.md).
Average comparisons require the optional marginaleffects package.
Contrasts use the fitted covariance matrix.
