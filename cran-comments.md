## Test environments

- Local Windows 11, R 4.6.1.
- GitHub Actions Ubuntu: R release, oldrel-1 and devel.
- GitHub Actions macOS: Apple Silicon R release and Intel R 4.6.2.
- GitHub Actions Windows: R release.

## R CMD check results

0 errors | 0 warnings | 0 notes

All checks use `--as-cran` with PDF and HTML manual checks enabled. The local
source build includes vignettes. The installed-package tests pass 379 assertions.
The optional wild-bootstrap test is checked separately with its backend installed.

## Version 1.1.0

Adds constrained searches, fixed-reference estimands, fixest refits, clustered
inference, confounding and MNAR sensitivity, design-aware resampling, combined
perturbations, preprocessing variants, search coverage, revised scoring, replay
bundles, comparisons, reports, and resumable/extensible runs.

- Statistical integrations remain optional and use `requireNamespace()` guards.
- `fwildclusterboot` is an optional `Enhances` package available from the
  maintainer's R-universe, declared in `Additional_repositories`. Incoming checks
  report its availability as INFO, with no warning or note.
- Examples and vignettes use temporary output paths. Exporting user data and
  writing a checkpoint or report require explicit user-supplied paths.
- Exact minimum claims are scoped to fully evaluated finite search spaces.
  Incomplete searches and unsupported methods are reported explicitly.
- Parallel family execution is opt-in and capped at two workers.

The validation record and platform evidence are in `docs/validation-1.1.0.md`.
The checked source archive has been submitted to CRAN and its maintainer email
confirmation is complete. CRAN review is pending.
