# Changelog

Notable changes to **TyAdvanceChart** are recorded in this file. Versions are `MAJOR.MINOR.PATCH`.

> 中文版见 [CHANGELOG.md](CHANGELOG.md)。

## 4.0 (unreleased)

- The chart was split out of TyControls, with its git history, as an independent project.
- On FPC targets whose best real type is the 80-bit `Extended` (32-bit Windows, x86_64 Linux, Intel macOS), the chart's untyped float constants are now Double, as on Win64, so results there move toward Win64's: an all-zero pie and a pie with `roseType: 'area'` now come out as on Win64, and a pie that fills a whole turn no longer takes a second layout pass. On 32-bit Windows a pie with a high `percentPrecision` (about 14 or more) no longer hangs. Win64 is unchanged. Measured with FPC for 32-bit Windows; for x86_64 Linux and Intel macOS read from FPC's assembler, not run.
