# Validation for falsifyr 1.1.0

The release candidate adds all fifteen planned workflow updates. The implementation
and usage are documented in `README.md`, `NEWS.md`, and the installed help pages.

## Local release check

Windows 11, R 4.6.1, source built with vignettes and checked using
`R CMD check --as-cran`: **0 errors, 0 warnings, 0 notes**. Both PDF and HTML
manuals were checked. The installed-package suite passed 379 assertions; one
optional wild-bootstrap test was skipped because `Enhances` packages are not
exposed by that check. A separate run with the installed backend passed all 40
optional-method assertions without skips or warnings.

Source archive: `docs/check-final/falsifyr_1.1.0.tar.gz`.

SHA-256: `5550ea1c0abd90dc218d3eaad6ffec5bbf37718640ad7b247a137abedc81ec72`.

Check log: `docs/check-final/falsifyr.Rcheck/00check.log`.

## Other verification

- Regression comparisons against independent deletion enumeration, `fixest`,
  `marginaleffects`, `clubSandwich`, `sensemakr`, `mice::pool`, and the wild
  bootstrap backend.
- Deterministic validation corpus, standalone bundle replay, lockfile generation,
  checkpoint/resume, and the installed targets example.
- Package lint and spelling checks; pkgdown build and Quarto HTML rendering.
- Browser inspection of the native HTML report, including the cached-result
  selector, estimate intervals, and console error check.

## Cross-platform release checks

The six-job GitHub Actions matrix runs manual-enabled `--as-cran` checks on Linux
with R release, oldrel-1 and devel, Apple Silicon and Intel macOS, and Windows.
All six configurations have passed with `Status: OK` and both manuals checked.

| Configuration | Evidence |
|---|---|
| Windows, R release | [Check log](https://github.com/msaule/falsifyr/actions/runs/48964889329/job/150602299034) |
| Linux, R release | [Check log](https://github.com/msaule/falsifyr/actions/runs/48964889329/job/150602299075) |
| Linux, R oldrel-1 | [Check log](https://github.com/msaule/falsifyr/actions/runs/48964889329/job/150602299100) |
| Linux, R devel | [Check log](https://github.com/msaule/falsifyr/actions/runs/48964447902/job/150600912951) |
| macOS, Apple Silicon, R release | [Check log](https://github.com/msaule/falsifyr/actions/runs/48964889329/job/150602299089) |
| macOS, Intel, R 4.6.2 | [Check log](https://github.com/msaule/falsifyr/actions/runs/48964889329/job/150602299078) |

The R-devel evidence is from `aff58c2`; the other evidence is from `a564566`.
The package source is identical between these revisions; only CI setup changed.
The final documentation commit updates excluded release records only.

## Deliberate limits

Exact minima apply only to the stated finite, fully evaluated search space.
Distances retain their family-specific units; the survival score is heuristic.
Confounding and MNAR methods have explicit estimator restrictions. Dependence-aware
placebos require a study-specific exchangeability rule. Time budgets are checked
between fits. Checkpoints and exported bundles contain local source data.

No CRAN submission or merge is performed as part of validation.
