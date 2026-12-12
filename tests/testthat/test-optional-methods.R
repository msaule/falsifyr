test_that("fixest refits preserve fixed effects, weights and clustered inference", {
  skip_if_not_installed("fixest")
  data <- mtcars
  data$weight <- seq_len(nrow(data)) / nrow(data) + 1
  data$site <- rep(seq_len(8), 4)
  fitted <- fixest::feols(mpg ~ wt + hp | cyl, data,
    weights = ~weight, vcov = ~site, nthreads = 1
  )
  changed <- data[-c(1, 7), ]
  direct <- fixest::feols(mpg ~ wt + hp | cyl, changed,
    weights = ~weight, vcov = ~site, nthreads = 1
  )
  refitted <- refit_model(fitted, changed)
  expect_equal(unname(coef(refitted)), unname(coef(direct)), tolerance = 1e-10)
  expect_equal(unname(vcov(refitted)), unname(vcov(direct)), tolerance = 1e-10)
  result <- attack(fitted, "wt", data = data, attacks = "row_deletion", intensity = "fast")
  expect_true(any(result$attacks$status %in% c("killed", "survived")))
  if (any(result$attacks$killed)) expect_true(replay_attack(result)$verified)
  specification <- attack(fitted, "wt", data = data, attacks = "covariate_drop", intensity = "fast")
  expect_identical(specification$attacks$attack_name, "Drop hp")
  expect_true(specification$attacks$status %in% c("killed", "survived"))
  expect_true(replay_attack(specification)$verified)
})

test_that("average comparison claims agree with marginaleffects on fixed data", {
  skip_if_not_installed("marginaleffects")
  data <- mtcars
  fit <- glm(am ~ wt + hp, data, family = binomial())
  expected <- marginaleffects::avg_comparisons(fit, variables = "wt", newdata = data, type = "response")
  result <- attack(fit,
    claim = comparison_claim("wt", reference = data), data = data,
    attacks = "row_deletion", intensity = "fast", control = attack_control(max_refits = 2)
  )
  expect_equal(result$claim$estimate, expected$estimate)
  expect_equal(result$claim$std_error, expected$std.error)
  expect_equal(result$claim$p_value, expected$p.value)
})

test_that("CR2 evidence agrees with clubSandwich", {
  skip_if_not_installed("clubSandwich")
  data <- fragile_trial
  data$site <- rep(seq_len(10), 8)
  fit <- lm(score ~ treatment + age + baseline_score, data)
  reference <- clubSandwich::coef_test(fit, vcov = "CR2", cluster = data$site, test = "Satterthwaite")
  result <- suppressWarnings(attack(fit, "treatment",
    data = data, cluster = "site",
    attacks = "cluster_inference", control = attack_control(bootstrap_reps = 19)
  ))
  row <- result$attacks[result$attacks$attack_name == "CR2 Satterthwaite", ]
  expect_equal(nrow(row), 1)
  expect_equal(row$p_value, reference["treatment", "p_Satt"])
  expect_true(replay_attack(result, row$attack_id)$verified)
})

test_that("wild cluster bootstrap agrees with its optional backend", {
  skip_if_not_installed("fwildclusterboot")
  data <- fragile_trial
  data$site <- rep(seq_len(10), 8)
  fit <- lm(score ~ treatment + age + baseline_score, data)
  set.seed(23)
  direct <- suppressWarnings(getExportedValue("fwildclusterboot", "boottest")(
    fit, param = "treatment", clustid = "site", B = 199, engine = "R",
    sampling = "standard", sign_level = 0.05
  ))
  result <- attack(
    fit, "treatment", data = data, cluster = "site", seed = 23,
    attacks = "cluster_inference", control = attack_control(bootstrap_reps = 199)
  )
  row <- result$attacks[result$attacks$attack_name == "Wild cluster bootstrap", ]
  expect_equal(nrow(row), 1)
  expect_equal(row$p_value, as.numeric(direct$p_val))
  expect_true(replay_attack(result, row$attack_id)$verified)
})

test_that("confounding adjustment agrees with sensemakr", {
  skip_if_not_installed("sensemakr")
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  expected <- sensemakr::adjusted_estimate(fit, treatment = "treatment", r2dz.x = 0.01, r2yz.dx = 0.01)
  result <- attack(fit, "treatment",
    data = fragile_trial, attacks = "confounding",
    control = attack_control(benchmarks = "age", confounding_grid = 0.01)
  )
  expect_equal(result$attacks$estimate, as.numeric(expected))
  expect_true(is.data.frame(result$attacks$payload[[1]]$bounds))
  expect_true(replay_attack(result, result$attacks$attack_id[1])$verified)
})

test_that("MNAR estimates and uncertainty agree with pooled multiple imputation", {
  skip_if_not_installed("mice")
  set.seed(916)
  data <- data.frame(treatment = rep(0:1, 50), age = rnorm(100))
  data$score <- 0.6 * data$treatment + 0.3 * data$age + rnorm(100)
  data$score[seq(4, 100, by = 7)] <- NA_real_
  fit <- lm(score ~ treatment + age, data)
  seed <- 18
  method <- mice::make.method(data)
  method["score"] <- "mnar.norm"
  reference <- mice::mice(data,
    m = 3, maxit = 2, method = method,
    blots = list(score = list(ums = "-1")), seed = seed, printFlag = FALSE
  )
  pooled <- mice::pool(with(reference, lm(score ~ treatment + age)))
  expected <- summary(pooled)
  expected <- expected[expected$term == "treatment", ]
  result <- attack(fit, "treatment",
    data = data, attacks = "mnar", seed = seed,
    control = attack_control(mnar_deltas = -1, imputations = 3, imputation_iterations = 2)
  )
  expect_equal(result$attacks$estimate, expected$estimate, tolerance = 1e-8)
  expect_equal(result$attacks$p_value, expected$p.value, tolerance = 1e-8)
  expect_equal(result$attacks$payload[[1]]$df, expected$df, tolerance = 1e-8)
})

test_that("design splits preserve complete groups and chronological boundaries", {
  data <- fragile_trial
  data$site <- rep(seq_len(10), 8)
  data$date <- rep(seq_len(40), each = 2)
  fit <- lm(score ~ treatment + age + baseline_score, data)
  grouped <- attack(fit, "treatment",
    data = data, attacks = "split",
    design = attack_design(group = "site")
  )
  eligible <- data[rownames(model.frame(fit)), ]
  original_sizes <- table(eligible$site)
  expect_equal(nrow(grouped$attacks), 10)
  for (payload in grouped$attacks$payload) {
    selected <- payload$recipe$data
    sizes <- table(selected$site)
    expect_equal(unname(sizes), unname(original_sizes[names(sizes)]))
  }
  timed <- attack(fit, "treatment",
    data = data, attacks = "split",
    design = attack_design(time = "date", block_size = 4)
  )
  expect_equal(nrow(timed$attacks), 2)
  for (payload in timed$attacks$payload) {
    cutoff <- max(payload$recipe$data$date)
    expect_equal(rownames(payload$recipe$data), rownames(eligible)[eligible$date <= cutoff])
  }
  bootstrap <- attack(fit, "treatment",
    data = data, attacks = "standard_error",
    design = attack_design(group = "site"), control = attack_control(bootstrap_reps = 19)
  )
  expect_equal(bootstrap$coverage$attempted, 19)
  expect_identical(bootstrap$attacks$payload[[1]]$method, "design_bootstrap")
})

test_that("combined attacks retain both component costs and obey noise bounds", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  result <- attack(fit, "treatment",
    data = fragile_trial, attacks = "combined",
    constraints = attack_constraints(max_noise = 0.03, max_delete = 0.02),
    control = attack_control(noise_grid = c(0.025, 0.05), combined_rows = 2)
  )
  expect_equal(nrow(result$attacks), 1)
  payload <- result$attacks$payload[[1]]
  expect_equal(payload$components, c(deleted_units = 1, noise_sd = 0.025))
  expect_true(replay_attack(result, result$attacks$attack_id[1])$verified)
})
