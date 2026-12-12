# Package index

## Attack a claim

- [`attack()`](https://msaule.dev/falsifyr/reference/attack.md) : Attack
  a statistical claim
- [`smallest_kill()`](https://msaule.dev/falsifyr/reference/smallest_kill.md)
  : Extract the smallest kill from an attack result
- [`attack_leaderboard()`](https://msaule.dev/falsifyr/reference/attack_leaderboard.md)
  : Extract the attack leaderboard
- [`report()`](https://msaule.dev/falsifyr/reference/report.md) : Write
  an HTML attack report
- [`attack_constraints()`](https://msaule.dev/falsifyr/reference/attack_constraints.md)
  : Bound the perturbations an attack may use
- [`attack_design()`](https://msaule.dev/falsifyr/reference/attack_design.md)
  : Describe dependence in the observations
- [`attack_control()`](https://msaule.dev/falsifyr/reference/attack_control.md)
  : Configure search budgets and optional attack families
- [`resume_attack()`](https://msaule.dev/falsifyr/reference/resume_attack.md)
  : Resume a checkpointed attack
- [`attack_pipeline()`](https://msaule.dev/falsifyr/reference/attack_pipeline.md)
  : Attack a user-supplied analysis pipeline
- [`attack_extension()`](https://msaule.dev/falsifyr/reference/attack_extension.md)
  : Define a custom perturbation family
- [`replay_attack()`](https://msaule.dev/falsifyr/reference/replay_attack.md)
  : Reproduce an individual attack
- [`export_bundle()`](https://msaule.dev/falsifyr/reference/export_bundle.md)
  : Export a local, executable reproduction bundle
- [`compare_attacks()`](https://msaule.dev/falsifyr/reference/compare_attacks.md)
  : Compare robustness across analysis versions

## Claim and model infrastructure

- [`extract_claim()`](https://msaule.dev/falsifyr/reference/extract_claim.md)
  : Extract the statistical claim from a model
- [`refit_model()`](https://msaule.dev/falsifyr/reference/refit_model.md)
  : Refit a model on perturbed data
- [`is_killed()`](https://msaule.dev/falsifyr/reference/is_killed.md) :
  Decide whether a perturbed claim is killed
- [`score_survival()`](https://msaule.dev/falsifyr/reference/score_survival.md)
  : Score claim survival
- [`claim_spec()`](https://msaule.dev/falsifyr/reference/claim_spec.md)
  : Define a quantity of interest to attack
- [`comparison_claim()`](https://msaule.dev/falsifyr/reference/comparison_claim.md)
  [`contrast_claim()`](https://msaule.dev/falsifyr/reference/comparison_claim.md)
  : Define an average comparison or a coefficient contrast
- [`tidy.falsifyr_attack()`](https://msaule.dev/falsifyr/reference/broom-methods.md)
  [`glance.falsifyr_attack()`](https://msaule.dev/falsifyr/reference/broom-methods.md)
  : Convert an attack result to a tidy leaderboard

## RStudio

- [`attack_this_claim()`](https://msaule.dev/falsifyr/reference/attack_this_claim.md)
  : Launch the Attack This Claim RStudio addin

## Data

- [`fragile_trial`](https://msaule.dev/falsifyr/reference/fragile_trial.md)
  : Synthetic fragile trial data
- [`resilient_trial`](https://msaule.dev/falsifyr/reference/resilient_trial.md)
  : Synthetic resilient trial data
