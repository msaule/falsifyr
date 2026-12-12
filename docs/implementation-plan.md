# falsifyr 1.1 implementation

The implementation keeps the fitted-claim API and adds explicit, optional
configuration. No service, database, job scheduler, or mandatory integration is
needed. Optional statistical methods must report unsupported cases clearly.

Work and verification:

- [x] Constraints: protected terms/rows, deletion limits, complete units,
  subgroup sizes, bounded noise.
- [x] Estimands and contrasts, with uncertainty and explicit effect scales.
- [x] fixest refits that preserve estimation settings.
- [x] Clustered inference and design-aware resampling.
- [x] Benchmarked confounding and pooled MNAR sensitivity.
- [x] Bounded combined attacks and preprocessing pipelines.
- [x] Search coverage, finite exact search, family summaries and ranking.
- [x] Replay bundles and comparisons with compatibility checks.
- [x] Cached report exploration, Quarto and tabular exports.
- [x] Refitting budgets, family checkpoints, extensions and targets example.
- [x] Regression tests, documentation, validation corpus and source build.
- [x] Full-manual Windows check; Linux/macOS/R-devel CI results.

Search minima are only certified within a stated, exhaustively evaluated finite
space. Distances from different families retain their own units. Interrupted
families restart from their deterministic seed; completed families are reused.
Time budgets are checked between refits and cannot interrupt a running fit.
