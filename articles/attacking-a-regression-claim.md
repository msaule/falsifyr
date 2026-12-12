# Attacking a Regression Claim

`falsifyr` attacks claims, not whole models. The core question is:

> What would it take to kill this result?

Start with an ordinary fitted model and a term.

``` r
library(falsifyr)

fit <- lm(score ~ treatment + age + baseline_score, data = fragile_trial)
res <- attack(
  fit,
  term = "treatment",
  attacks = c("row_deletion", "missingness", "noise"),
  intensity = "fast",
  seed = 1
)

res
#> 
#> ── FALSIFYR ATTACK ─────────────────────────────────────────────────────────────
#> Claim
#> treatment -> score
#> formula: score ~ treatment + age + baseline_score
#> estimate: 0.443
#> p-value: 0.041
#> confidence interval: [0.0177, 0.868]
#> 
#> Verdict
#> COLLAPSES | survival score: 11/100
#> 
#> Smallest kill
#> Influential row deletion: remove 1 row -> p = 0.069
#> Rows: 43
#> Method: ranked
#> 
#> Weakest assumptions
#> 1. Row deletion / influence: remove 1 row -> p = 0.069
#> 2. Missing data: Median imputation -> p = 0.109
#> 3. Missing data: Mean imputation -> p = 0.097
#> 
#> Died under
#> Influential row deletion; Median imputation; Mean imputation;
#> Mode/explicit-missing imputation; Binary label flip; Outcome noise
#> 
#> Survived
#> Missingness-indicator imputation; Predictor noise: age
#> 
#> A killed claim is fragile under an attack; that does not prove it is false.
#> Use plot(x) for survival map.
#> Use report(x, "attack.html") for full report.
```

The headline is the smallest kill found within the stated search. The
attack table orders killed claims first, then uses the declared family
priority and distance within each family. Distances in different units
are not directly comparable. A minimum is certified only within an
exhaustively evaluated finite search space.

``` r
res$attacks[, c("leaderboard_rank", "attack_family", "attack_name", "status", "p_value", "explanation")]
#> # A tibble: 8 × 6
#>   leaderboard_rank attack_family     attack_name      status p_value explanation
#>              <int> <chr>             <chr>            <chr>    <dbl> <chr>      
#> 1                1 row_deletion      Influential row… killed  0.0694 remove 1 r…
#> 2                2 missingness       Median imputati… killed  0.109  Median imp…
#> 3                3 missingness       Mean imputation  killed  0.0972 Mean imput…
#> 4                4 missingness       Mode/explicit-m… killed  0.0972 Mode/expli…
#> 5                5 measurement_error Binary label fl… killed  0.0559 50% kill r…
#> 6                6 measurement_error Outcome noise    killed  0.0547 50% kill r…
#> 7                7 missingness       Missingness-ind… survi…  0.0367 Missingnes…
#> 8                8 measurement_error Predictor noise… survi…  0.0405 no 50% kil…
```

A killed claim is fragile under that attack. It does not prove that the
original claim is false, and it does not say the perturbed analysis is
preferable.

Reports are standalone HTML files with controls for selecting stored
evidence. The controls do not refit models. Reports can be written to
temporary paths in scripted workflows, or exported as Quarto documents
and CSV tables.

``` r
report_file <- report(res, file = tempfile(fileext = ".html"))
basename(report_file)
#> [1] "file27c019e61b1b.html"
```
