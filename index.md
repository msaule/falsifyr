# falsifyr

`falsifyr` is Chaos Monkey for statistical claims. Give it one fitted
result and one term; it searches for the smallest plausible perturbation
that changes the conclusion.

> What would it take to kill this result?

``` r
library(falsifyr)

fit <- lm(score ~ treatment + age + baseline_score, data = fragile_trial)
result <- attack(fit, term = "treatment")

result
plot(result)
smallest_kill(result)
```

The headline is the smallest kill found within a stated search,
alongside its coverage and limits. A minimum is certified only within an
exhaustively evaluated finite search space. A killed claim is fragile
under the named attack; it is not proof that the claim is false or that
the perturbed analysis is preferable.

## Installation

The development release is available from GitHub:

``` r
pak::pak("msaule/falsifyr")
```

## Attack engine

The engine searches across:

- influence-ranked, greedy, beam, and grouped row deletion;
- bootstrap uncertainty and optional HC0-HC3 robust standard errors;
- drop-one covariate dependence and bounded specification changes;
- mean, median, factor/mode, and missingness-indicator alternatives;
- outcome/predictor noise and binary label flips;
- label permutation, fake predictors, and supplied placebo outcomes;
- random and stratified split stability.

`intensity = "fast"`, `"normal"`, `"deep"`, or `"insane"` controls
search breadth. `parallel = TRUE` runs independent attack families on at
most two workers. All stochastic attacks are deterministic for a fixed
`seed`.

Grouped deletion is enabled when observations belong to meaningful
units:

``` r
attack(
  fit,
  term = "treatment",
  data = trial_data,
  cluster = "site",
  attacks = "row_deletion"
)
```

## Model support

| Model object | Claim extraction | Perturbation refits |
|----|---:|---:|
| `lm`, `glm`, `aov` | yes | yes |
| [`lme4::lmer`](https://rdrr.io/pkg/lme4/man/lmer.html), [`lme4::glmer`](https://rdrr.io/pkg/lme4/man/glmer.html) | yes | yes, when `lme4` is installed |
| [`survival::coxph`](https://rdrr.io/pkg/survival/man/coxph.html) | yes | yes, when `survival` is installed |
| `t.test`, `wilcox.test`, `cor.test` (`htest`) | yes | limited: source data are not retained |
| `anova` tables | yes | limited: fitted model is not retained |

For `lmerMod` objects, coefficient p-values use an explicitly labeled
Wald normal approximation when the fitted model does not provide
p-values.

When `broom` is installed, `broom::tidy(result)` returns the attack
leaderboard and `broom::glance(result)` returns a one-row claim and
verdict summary.

[`fixest::feols()`](https://lrberge.github.io/fixest/reference/feols.html)
and
[`fixest::feglm()`](https://lrberge.github.io/fixest/reference/feglm.html)
coefficient claims are also supported; refits preserve fixed effects,
weights and estimation settings through the model’s update method.
Supply the original data, including clustering and weight columns.
Instrumental-variable models are explicitly unsupported.

## Plausible attacks and search limits

``` r
result <- attack(
  fit, "treatment", data = fragile_trial, attacks = "row_deletion",
  constraints = attack_constraints(protect = "age", max_delete = 0.05),
  control = attack_control(exact = 1000, max_refits = 1000)
)
result$coverage
result$family_summary
```

`protect_rows` uses original row names. `unit` requires deletion of
complete units, and `strata`/`min_n` protect minimum sample sizes.
`max_noise` bounds the SD multiplier in Gaussian-noise attacks. Exact
search is deliberately bounded: when its candidate limit is reached it
reports what was searched, without silently claiming a global minimum.
`family_order` explicitly selects reporting priorities; row fractions,
noise levels and inference methods have different units and are not
directly comparable.

``` r
checkpoint <- tempfile(fileext = ".rds")
partial <- attack(fit, "treatment", attacks = c("row_deletion", "covariate_drop"),
  control = attack_control(max_refits = 1, checkpoint = checkpoint))
finished <- resume_attack(checkpoint, max_refits = 1000)
```

Budgets are checked between perturbation refits; an in-progress model
fit is not interrupted. Completed families are reused on resume. An
unfinished family restarts deterministically from its seed. Checkpoints
contain source data.

## Meaningful effects and optional methods

``` r
contrast <- contrast_claim(c(treatment = 1), term = "treatment")
result <- attack(fit, claim = contrast, data = fragile_trial,
  kill_rule = "effect_below_threshold", effect_threshold = 0.2,
  attacks = "row_deletion", intensity = "fast")
```

[`comparison_claim()`](https://msaule.dev/falsifyr/reference/comparison_claim.md)
uses optional `marginaleffects` to attack average response comparisons,
including risk differences for binary outcomes.
[`claim_spec()`](https://msaule.dev/falsifyr/reference/claim_spec.md)
accepts a callback for other scalar estimands. Standardization data
remain fixed across perturbations. Choosing an estimand does not
establish causal identification.

Additional families are explicitly requested through `attacks`:

| Family | Method and scope |
|----|----|
| `cluster_inference` | Cluster HC1, optional CR2/Satterthwaite and wild cluster bootstrap; supply `cluster` or `design$group`. |
| `confounding` | Optional `sensemakr` sensitivity for unweighted OLS coefficients; set `benchmarks` and `confounding_grid` in [`attack_control()`](https://msaule.dev/falsifyr/reference/attack_control.md). |
| `mnar` | Optional `mice` NARFCS sensitivity for incomplete numeric OLS outcomes; set `mnar_deltas` in outcome units. Estimates and uncertainty are pooled. |
| `combined` | Bounded deletion plus continuous-outcome noise. Both component costs remain visible. |

Use `attack_design(group = "patient")` for complete-group holdouts and
group bootstrap, or `attack_design(time = "date", block_size = 7)` for
chronological holdouts and non-overlapping time-block bootstrap. With
both settings, bootstrap resamples whole groups; the split family
evaluates both holdout designs. Placebo permutation under dependence
needs a user-defined exchangeability rule and is explicitly unavailable
without an appropriate extension.

`fwildclusterboot` is an optional enhancement, distributed through its
[maintainer’s R-universe](https://s3alfisc.r-universe.dev). It is not
required to install or use falsifyr. Unsupported methods and missing
optional packages are reported in the attack output.

## Pipelines, extensions and replay

``` r
result <- attack_pipeline(
  fragile_trial,
  fit = function(data) lm(score ~ treatment + age + baseline_score, data),
  variants = list(exclusion = function(data) data[-43, ]),
  costs = c(exclusion = 1), term = "treatment",
  attacks = "preprocessing", intensity = "fast"
)
replay_attack(result)
```

[`attack_extension()`](https://msaule.dev/falsifyr/reference/attack_extension.md)
accepts user-defined perturbations. Its callback receives a `refit`
function so the same constraints and budgets apply. See its help page
for the small candidate-result contract. A runnable `targets` example is
in `inst/examples/targets.R`; `targets` is not a package dependency.

`export_bundle(result, directory)` writes an executable local bundle
containing the original and perturbed data, model, evidence, source
fingerprint and session information. Optional `lockfile = TRUE` uses
`renv` for loaded dependencies; retain the exact falsifyr source or Git
revision separately. The replay script checks the falsifyr version.
Store a bundle with the same access controls as the source data.
Lockfile export also needs installed transitive build dependencies; it
reports missing dependencies before writing the bundle. A saved refit
replays the exact changed data; aggregate and inference-only results
rerun and verify their deterministic family.
`compare_attacks(before, after)` reports protocol differences before
comparing versions of an analysis.

## Reports and addin

``` r
attack_leaderboard(result)
report(result, file = tempfile(fileext = ".html"))
```

The standalone HTML report contains the claim card, score, smallest
kill, ranked attacks, family details, fragility curves, limitations, and
a reproducibility appendix. In RStudio, **Addins -\> Attack This Claim**
provides model, term, intensity, alpha, and attack-family controls and
opens the report in the Viewer.

The report’s explorer selects stored evidence without fitting new
models. `report(result, "attack.qmd")` exports an HTML-oriented Quarto
document; `report(result, "attacks.csv")` exports a plain table. Reports
include coverage, natural distance units and an explanation of
approximate search limits.

## Validation

The CRAN package includes fast deterministic unit tests and vignettes. A
larger GitHub-only corpus in `validation/` checks known
fragile/resilient claims, grouped deletion, factor terms, GLMs, mixed
models, Cox models, score ordering, and interpretation language.

The survival score is a heuristic communication device, not a
probability that the claim is true. Read every verdict together with the
attacks that were run and the report’s limitations.

## Design wedge

Existing tools help define, diagnose, or run robustness analyses.
`falsifyr` automatically attacks a fitted claim and searches for the
smallest plausible perturbation that changes the conclusion.
