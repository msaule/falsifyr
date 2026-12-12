test_that("constraints block protected terms and observations before fitting", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  result <- attack(fit, "treatment",
    data = fragile_trial,
    attacks = c("row_deletion", "covariate_drop"), intensity = "fast",
    constraints = attack_constraints(protect = "age", protect_rows = "43", max_delete = 0.05),
    control = attack_control(exact = 80)
  )
  expect_gte(sum(result$coverage$rejected), 1)
  for (payload in result$attacks$payload) {
    if (!is.null(payload$recipe)) {
      expect_true("43" %in% rownames(payload$recipe$data))
      expect_true("age" %in% all.vars(payload$recipe$formula))
    }
  }
})

test_that("exhaustive deletion agrees with an independent one-row enumeration", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  reference <- vapply(seq_len(nrow(fragile_trial)), function(i) {
    p <- summary(lm(score ~ treatment + age + baseline_score, fragile_trial[-i, ]))$coefficients["treatment", 4]
    p > 0.05
  }, logical(1))
  result <- attack(fit, "treatment",
    data = fragile_trial, attacks = "row_deletion",
    intensity = "fast", control = attack_control(exact = nrow(fragile_trial))
  )
  payload <- result$attacks$payload[[1]]
  expect_true(any(reference))
  expect_true(reference[payload$rows])
  expect_true(payload$minimum_verified)
  expect_equal(length(payload$rows), 1)
  expect_equal(result$coverage$successful, nobs(fit))
})

test_that("whole-unit searches never delete part of a unit", {
  data <- fragile_trial
  data$patient <- rep(seq_len(40), each = 2)
  fit <- lm(score ~ treatment + age + baseline_score, data)
  result <- attack(fit, "treatment",
    data = data, attacks = "row_deletion", intensity = "fast",
    constraints = attack_constraints(unit = "patient", max_delete = 0.1),
    control = attack_control(exact = 40)
  )
  removed <- result$attacks$payload[[1]]$rows
  expect_equal(sort(removed), which(data$patient %in% data$patient[removed]))
  expect_lte(length(removed) / nrow(data), 0.1)
})

test_that("no admissible search is untested, and budgets never overrun refit count", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  none <- attack(fit, "treatment", attacks = "row_deletion", constraints = attack_constraints(max_delete = 0))
  expect_true(is.na(none$survival_score))
  expect_identical(none$verdict, "UNTESTED")
  partial <- attack(fit, "treatment",
    attacks = c("covariate_drop", "row_deletion"),
    control = attack_control(max_refits = 1)
  )
  expect_equal(sum(partial$coverage$attempted), 1)
  expect_false(partial$runtime$search_complete)
  expect_true(any(partial$attacks$status == "incomplete"))
})

test_that("checkpoint resume reuses completed families and matches an uninterrupted run", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  file <- tempfile(fileext = ".rds")
  on.exit(unlink(file))
  partial <- attack(fit, "treatment",
    attacks = c("row_deletion", "covariate_drop"),
    intensity = "fast", seed = 37, control = attack_control(max_refits = 1, checkpoint = file)
  )
  expect_true(file.exists(file))
  expect_error(attack(fit, "treatment", control = attack_control(checkpoint = file)), "Checkpoint exists")
  saved <- readRDS(file)
  expect_named(saved$completed, "row_deletion")
  resumed <- resume_attack(file)
  full <- attack(fit, "treatment", attacks = c("row_deletion", "covariate_drop"), intensity = "fast", seed = 37)
  expect_true(resumed$runtime$search_complete)
  expect_equal(resumed$attacks$estimate, full$attacks$estimate)
  expect_equal(resumed$attacks$p_value, full$attacks$p_value)
  expect_equal(resumed$attacks$attack_id, full$attacks$attack_id)
})

test_that("replicating an attack variant does not change the score", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  result <- attack(fit, "treatment", attacks = "row_deletion", intensity = "fast")
  duplicated <- rbind(result$attacks, result$attacks)
  expect_identical(score_survival(duplicated, result$smallest_kill), result$survival_score)
})

test_that("family priority is explicit rather than comparing unlike distances", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  a <- attack(fit, "treatment",
    attacks = c("combined", "row_deletion"), intensity = "fast",
    control = attack_control(family_order = c("combined", "row_deletion"))
  )
  expect_identical(a$smallest_kill$attack_family, "combined")
  reversed <- a$attacks[rev(seq_len(nrow(a$attacks))), ]
  expect_identical(score_survival(reversed), a$survival_score)
  expect_match(a$runtime$ranking, "no common cross-family distance")
  expect_true(all(nzchar(a$attacks$distance_unit)))
})

test_that("random state is restored and invalid controls fail early", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  set.seed(923)
  before <- .Random.seed
  attack(fit, "treatment", attacks = "row_deletion", intensity = "fast")
  expect_identical(.Random.seed, before)
  expect_error(attack_control(max_refits = -1), "max_refits")
  expect_error(attack_constraints(max_delete = 2), "max_delete")
  expect_error(attack(fit, alpha = 0), "alpha")
  expect_error(attack(fit, constraints = list()), "attack_constraints")
})
