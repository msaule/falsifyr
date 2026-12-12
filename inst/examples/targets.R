# Copy to _targets.R in an analysis project with falsifyr and targets installed.
# targets caches unchanged branches; changing data or model code invalidates
# the relevant dependencies. Each branch uses an explicit deterministic seed.
library(targets)
library(falsifyr)

list(
  tar_target(trial, fragile_trial),
  tar_target(model, lm(score ~ treatment + age + baseline_score, trial)),
  tar_target(claim_term, c("treatment", "age")),
  tar_target(robustness,
             attack(model, term = claim_term, data = trial,
                    attacks = c("row_deletion", "covariate_drop"), intensity = "fast", seed = 1),
             pattern = map(claim_term), iteration = "list"),
  tar_target(summary, do.call(rbind, lapply(robustness, function(x) {
    data.frame(term = x$claim$term, score = x$survival_score, verdict = x$verdict)
  })))
)
