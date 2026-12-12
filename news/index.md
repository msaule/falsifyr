# Changelog

## falsifyr 1.1.0

- Added explicit perturbation constraints, protected terms and
  observations, whole-unit deletion, stratum-size limits and bounded
  noise.
- Added finite exhaustive deletion searches with scoped minimum
  certificates, refit coverage, failed/rejected counts and explicit
  family-priority ranking.
- Changed survival scoring to penalize killed families rather than the
  number of attack variants. Untested runs have no score. Scores remain
  heuristic.
- Added fixed-reference estimands, average comparisons and coefficient
  contrasts.
- Added fixest refits, clustered inference, small-sample CR2 tests,
  optional wild cluster bootstrap, group bootstrap and
  chronological/group holdouts.
- Added optional benchmarked OLS confounding sensitivity and pooled MNAR
  outcome-shift analyses. Unsupported estimators are reported
  explicitly.
- Added bounded deletion/noise combinations, raw-data preprocessing
  variants, and validated user-defined perturbation families.
- Added per-invocation refit/time budgets, family checkpoints and
  resume.
- Added executable local replay bundles, source-data fingerprints and
  compatibility-aware comparisons of analysis versions.
- Added cached report exploration, stored estimate paths with intervals,
  CSV output, Quarto output and a targets pipeline example.
- Corrected uncertainty intervals in robust-SE attacks and the
  denominator of stochastic kill rates when some refits fail. Restored
  caller random state.

## falsifyr 1.0.0

CRAN release: 2026-08-07

### First CRAN release

- Added the claim-first `attack(model, term)` engine and ranked
  smallest-kill output.
- Added row deletion (ranked, greedy, beam, and grouped), uncertainty,
  covariate, missingness, measurement-error, placebo, specification, and
  split attack families.
- Added support for `lm`, `glm`, `aov`, `lmerMod`, `glmerMod`, and
  `coxph` perturbation workflows, plus explicit limited support for
  `htest` and `anova` objects that do not retain refittable source data.
- Added optional
  [`broom::tidy()`](https://generics.r-lib.org/reference/tidy.html) and
  [`broom::glance()`](https://generics.r-lib.org/reference/glance.html)
  methods for attack leaderboards and claim summaries.
- Added deterministic fast/normal/deep/insane intensity profiles, claim
  and attack registries, and two-worker parallel family execution.
- Added survival scoring, verdicts, smallest-kill and leaderboard
  accessors, console/plot output, standalone HTML reports, and the
  RStudio addin.
- Added synthetic fragile/resilient data, vignettes, a GitHub-only
  validation corpus, and cross-platform R CMD check automation.
