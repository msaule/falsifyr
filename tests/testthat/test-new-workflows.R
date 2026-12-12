test_that("coefficient contrasts reproduce model inference and their kills replay", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  result <- attack(fit,
    claim = contrast_claim(c(treatment = 1), "treatment"),
    data = fragile_trial, attacks = "row_deletion", intensity = "fast"
  )
  expected <- summary(fit)$coefficients["treatment", ]
  expect_equal(result$claim$estimate, unname(expected[1]))
  expect_equal(result$claim$p_value, unname(expected[4]))
  expect_true(replay_attack(result)$verified)
  expect_identical(result$claim$effect_scale, "coefficient contrast")
  html <- tempfile(fileext = ".html")
  on.exit(unlink(html))
  report(result, html)
  expect_match(
    paste(readLines(html), collapse = ""),
    "<b>Effect scale:</b> coefficient contrast", fixed = TRUE
  )
})

test_that("custom estimands use a fixed reference population", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  original_n <- nrow(fragile_trial)
  spec <- claim_spec(function(model, data) {
    stopifnot(nrow(data) == original_n)
    data.frame(estimate = coef(model)[["treatment"]], std.error = sqrt(vcov(model)["treatment", "treatment"]))
  }, "treatment", reference = fragile_trial)
  result <- attack(fit, claim = spec, data = fragile_trial, attacks = "row_deletion", intensity = "fast")
  expect_true(any(result$attacks$killed))
  expect_error(attack(fit, claim = claim_spec(function(model, data) data.frame(estimate = 1), "treatment")), "one finite estimate")
})

test_that("custom attacks use the same constraints and replay contract", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  extension <- attack_extension("reviewer", function(model, data, claim, refit) {
    list(list(model = refit(data[-43, ]), distance = 1, label = "Reviewer exclusion"))
  }, "observations")
  result <- attack(fit, "treatment", data = fragile_trial, attacks = "reviewer", extensions = list(extension))
  expect_true(result$attacks$killed)
  expect_equal(result$coverage$attempted, 1)
  expect_true(replay_attack(result)$verified)
  blocked <- attack(fit, "treatment",
    data = fragile_trial, attacks = "reviewer", extensions = list(extension),
    constraints = attack_constraints(protect_rows = "43")
  )
  expect_equal(blocked$coverage$rejected, 1)
  expect_identical(blocked$verdict, "UNTESTED")
})

test_that("raw-data preprocessing reruns the declared fit function", {
  result <- attack_pipeline(fragile_trial,
    fit = function(data) lm(score ~ treatment + age + baseline_score, data),
    variants = list(exclude = function(data) data[-43, ]), costs = c(exclude = 1),
    term = "treatment", attacks = "preprocessing", intensity = "fast"
  )
  expect_true(result$attacks$killed)
  expect_equal(result$coverage$successful, 1)
  expect_true(replay_attack(result)$verified)
})

test_that("local bundles are executable and cannot overwrite unrelated files", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  result <- attack(fit, "treatment", data = fragile_trial, attacks = "row_deletion", intensity = "fast")
  directory <- tempfile()
  on.exit(unlink(directory, recursive = TRUE))
  export_bundle(result, directory)
  expect_true(all(file.exists(file.path(directory, c("bundle.rds", "replay.R", "attacks.csv", "session.txt")))))
  expect_true(replay_attack(file.path(directory, "bundle.rds"))$verified)
  expect_error(export_bundle(result, directory), "new or empty")
  changed <- fragile_trial
  changed$score[1] <- changed$score[1] + 1
  expect_error(replay_attack(result, data = changed), "fingerprint")
})

test_that("dependency lockfiles do not record a different installed falsifyr build", {
  skip_if_not_installed("renv")
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  result <- attack(fit, "treatment", attacks = "row_deletion", intensity = "fast")
  directory <- tempfile()
  on.exit(unlink(directory, recursive = TRUE))
  invisible(capture.output(export_bundle(result, directory, lockfile = TRUE)))
  lock <- renv::lockfile_read(file.path(directory, "renv.lock"))
  expect_null(lock$Packages$falsifyr)
  expect_equal(lock$Packages$ggplot2$Version, as.character(packageVersion("ggplot2")))
  expect_match(
    paste(readLines(file.path(directory, "replay.R")), collapse = ""),
    "bundle$runtime$package_version", fixed = TRUE
  )
})

test_that("comparison flags changes in claim or attack protocol", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  a <- attack(fit, "treatment", attacks = "row_deletion", intensity = "fast")
  b <- attack(fit, "treatment", attacks = "row_deletion", intensity = "fast", alpha = 0.01)
  expect_true(compare_attacks(a, a)$compatible)
  difference <- compare_attacks(a, b)
  expect_false(difference$compatible)
  expect_true("alpha" %in% difference$differences)
  expect_true(all(c("p_value_before", "p_value_after") %in% names(difference$attacks)))
})

test_that("a substantive effect claim fails when its direction reverses", {
  original <- list(estimate = 0.5)
  changed <- list(estimate = -0.6, effect_threshold = 0.2)
  expect_true(is_killed(changed, original, kill_rule = "effect_below_threshold"))
  original$estimate <- -0.5
  expect_false(is_killed(changed, original, kill_rule = "effect_below_threshold"))
})

test_that("reports expose cached evidence and export Quarto and CSV", {
  fit <- lm(score ~ treatment + age + baseline_score, fragile_trial)
  result <- attack(fit, "treatment", attacks = "row_deletion", intensity = "fast")
  html <- tempfile(fileext = ".html")
  qmd <- tempfile(fileext = ".qmd")
  csv <- tempfile(fileext = ".csv")
  on.exit(unlink(c(html, qmd, csv)))
  report(result, html)
  report(result, qmd)
  report(result, csv)
  text <- paste(readLines(html), collapse = "\n")
  expect_match(text, "Search coverage", fixed = TRUE)
  expect_match(text, "They do not run new models", fixed = TRUE)
  expect_match(text, "id='attack-choice'", fixed = TRUE)
  expect_match(paste(readLines(qmd), collapse = "\n"), "format: html", fixed = TRUE)
  expect_equal(nrow(read.csv(csv)), nrow(result$attacks))
  result$attacks$attack_name[1] <- "<script>bad()</script>"
  report(result, html)
  expect_match(paste(readLines(html), collapse = ""), "&lt;script&gt;bad()&lt;/script&gt;", fixed = TRUE)
})
