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
| Linux, R devel | [Check log](https://github.com/msaule/falsifyr/actions/runs/48964889329/job/150602298885) |
| macOS, Apple Silicon, R release | [Check log](https://github.com/msaule/falsifyr/actions/runs/48964889329/job/150602299089) |
| macOS, Intel, R 4.6.2 | [Check log](https://github.com/msaule/falsifyr/actions/runs/48964889329/job/150602299078) |

All six results are from `a564566`. The final documentation commit updates
excluded release records only.

## Deliberate limits

Exact minima apply only to the stated finite, fully evaluated search space.
Distances retain their family-specific units; the survival score is heuristic.
Confounding and MNAR methods have explicit estimator restrictions. Dependence-aware
placebos require a study-specific exchangeability rule. Time budgets are checked
between fits. Checkpoints and exported bundles contain local source data.

## Submission

The exact archive above passed a final full-manual `--as-cran` recheck with
0 errors, 0 warnings, and 0 notes. The log is in
`docs/check-submission/falsifyr.Rcheck/00check.log`.

PR #1 was merged as `9ef1dd4c8f5253950461bff818bb8b5831ea4f56`.
The archive was uploaded through CRAN's submission form as submission 366328.
The form confirmed that an email was sent to the maintainer; the maintainer
confirmed that email in this chat. Version 1.1.0 is submitted for CRAN review.
Version 1.0.0 remains the published CRAN release until acceptance.

## Published release and websites

- [GitHub release](https://github.com/msaule/falsifyr/releases/tag/v1.1.0):
  tag `v1.1.0` points to the merged release commit above. Assets include the
  exact submitted source archive and its checked PDF manual.
- [Package documentation](https://msaule.dev/falsifyr/): built from the submitted
  source archive and published as `22664227002ca5c225bae795d0f61eb780eecc83`.
- [Portfolio case study](https://msaule.dev/projects/falsifyr.html): published as
  `4f1f6bb2051c1b84ad7334a9fb23a0feee9cb115`, with the new feature summary,
  verified assertion counts, refreshed report, and confirmed-submission status.
  Concurrent Ravel changes were preserved.

GitHub Pages reports both website builds as successful. The merged main-branch
six-platform check run, 49019280482, also completed successfully.
