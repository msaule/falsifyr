# falsifyr: Chaos Monkey for Statistical Claims

## Portfolio summary

I built `falsifyr`, a CRAN-native R package and RStudio addin that turns a fitted
statistical result into an adversarial robustness test. The user supplies one
model and one target term. The engine searches for the smallest plausible
perturbation that changes the conclusion, then returns a ranked attack
leaderboard, survival score, plot, and standalone report.

The memorable workflow is deliberately small:

```r
fit <- lm(score ~ treatment + age + baseline_score, data = fragile_trial)
attack(fit, term = "treatment")
```

## What I engineered

The engine coordinates row/influence deletion, grouped deletion, robust and
bootstrap uncertainty, covariate dependence, missing-data alternatives,
measurement noise, label permutation and fake-predictor placebos, bounded
specification changes, and split stability. Fast, normal, deep, and insane
profiles trade runtime for search breadth; expensive families can run on two
deterministic workers.

The package supports ordinary linear and generalized models, ANOVA fits, mixed
models, and Cox proportional-hazards models. It also extracts claims from
hypothesis tests and ANOVA tables while clearly reporting that those objects do
not retain enough source information for automatic perturbation refits.

Version 1.1.0 adds fixed-reference estimands and contrasts, fixest support,
protected observations and terms, bounded exact searches, design-aware group
and time resampling, optional clustered inference, confounding and pooled MNAR
sensitivity, preprocessing and combined perturbations, checkpoints, replay
bundles, compatible-run comparisons, and cached HTML, CSV and Quarto reports.

## Validation evidence

The deterministic validation corpus currently records:

| Scenario | Score | Verdict | Expected behavior |
|---|---:|---|---|
| Known fragile linear claim | 29 | FRAGILE | Killed by influential-row deletion |
| Known resilient linear claim | 100 | RESILIENT | No tested attack kills the claim |
| Grouped-deletion workflow | 29 | FRAGILE | Group-aware path executes and reports units |
| Factor coefficient | 100 | RESILIENT | Factor level maps back to its source variable |
| Binomial GLM | 100 | RESILIENT | Claim extraction and attacks execute |
| Linear mixed model | 100 | RESILIENT | Optional mixed-model refits execute |
| Cox model | 29 | FRAGILE | Survival claim and row refits execute |

These scores are validation fixtures, not scientific calibration claims. The
package repeatedly states that a killed result is fragile under an attack, not
proven false.

## Product differentiation

Existing tools help define multiverses, diagnose fitted models, compute robust
covariances, or study a specific sensitivity mechanism. `falsifyr` starts from
one fitted claim, attacks it across multiple bounded families, and makes the
smallest kill the headline. That keeps the package out of generic diagnostics
and user-authored multiverse territory.

## Release engineering

Version 1.0.0 is published on CRAN. Version 1.1.0 has been submitted for CRAN
review, with maintainer email confirmation complete. Until acceptance, the
published CRAN version remains 1.0.0; the 1.1.0 source is available on GitHub.

The exact submitted archive passes full-manual `R CMD check --as-cran` with
zero errors, warnings, or notes. CI passed all six configurations: Windows R
release; Linux release, oldrel-1 and devel; Apple Silicon macOS release; and
Intel macOS R 4.6.2. The installed-package suite passes 379 assertions, and a
separate backend-enabled run passes all 40 optional-method assertions.

Independent reference tests compare statistical results with upstream methods
and exhaustive enumeration. Validation also covers replay bundles, lockfiles,
checkpoint/resume, the targets example, lint, spelling, pkgdown, Quarto, and
native browser behavior. The [validation record](validation-1.1.0.md) links the
platform logs and records the submitted archive's SHA-256 checksum.
