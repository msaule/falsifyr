# Write an HTML attack report

Creates a standalone static HTML report for a `falsifyr_attack` object.

## Usage

``` r
report(result, file, format = NULL)
```

## Arguments

- result:

  A `falsifyr_attack` object returned by
  [`attack()`](https://msaule.dev/falsifyr/reference/attack.md).

- file:

  Output HTML file path. This argument is required; `report()` never
  writes to the working directory by default.

- format:

  Output format. By default `.qmd` selects Quarto and `.csv` selects a
  plain attack table; other extensions select standalone HTML.

## Value

The normalized output path, invisibly.

## Examples

``` r
fit <- lm(score ~ treatment + age, data = fragile_trial)
result <- attack(fit, term = "treatment", attacks = "row_deletion", intensity = "fast")
out <- report(result, file = tempfile(fileext = ".html"))
file.exists(out)
#> [1] TRUE
```
