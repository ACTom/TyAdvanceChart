# Contributing

> 中文: [CONTRIBUTING.md](CONTRIBUTING.md)

Bug reports, suggestions and pull requests are all welcome. Please file issues on [GitHub](https://github.com/ACTom/TyAdvanceChart/issues), in English or Chinese.

## Reporting a bug

Check section 12 of [docs/advancechart.md](docs/advancechart.md), "Differences from ECharts", first; it may already be listed there.

Please include:

- The TyAdvanceChart version, and the TyControls, Lazarus and FPC versions (on a `main` branch, the commit)
- Operating system and widgetset (win32 / gtk2 / gtk3 / qt5 / qt6 / cocoa); on Linux, whether it's X11 or Wayland
- Display scaling (100%, 150%, …) and the theme in use
- How to reproduce it: ideally the option itself; otherwise a minimal project that compiles
- What you see and what you expected; for anything drawn wrong, a screenshot, and if you can, one of the same option drawn by ECharts

## Suggesting a feature

Have a look at the [roadmap](https://github.com/ACTom/TyAdvanceChart/milestones) first; it may already be planned.

Tell us what you want to do with it rather than only the solution you have in mind. There is often a better fit for the same need.

## Roadmap and releases

Each version has a Milestone whose description says what the release is mainly about. Each major feature has a tracking issue you can subscribe to and discuss.

Versions are ordered, not dated. A finished Milestone doesn't mean an immediate release: a bug-fix release usually waits a while longer, until no new problem reports come in.

## Versions and support

This project follows TyControls' versions:

- Until TyControls releases 4.0, this project depends on TyControls' `main` branch, makes no formal release, and its version stays 3.99.0.
- Until then there is no long-term support line and no maintenance branch.
- When TyControls 4.0 is out, this project depends on TyControls 4.0 and releases its own 4.0, its first formal release.
- After that, this project's minor versions are its own, but it stays compatible with the latest stable TyControls.

From 4.0 on:

Versions are `major.minor.patch`. Patch releases only fix bugs; minor releases add features but stay compatible, as described below.

**Support window**: the latest minor version gets fixes and releases. The one before it keeps getting fixes and releases too, until the next minor version after that ships; then it gets one last release and support ends. For example, the last 4.0.x comes out together with 4.2. Severe problems are exempt from this.

**Compatibility**: within a major version, a minor release guarantees that:

- Public API is neither removed nor changed in signature. Anything on its way out is marked `deprecated` first and only removed in the next major version.
- Properties stored in form files (`.lfm`) are neither removed nor renamed, and their default values don't change.
- Existing `.tycss` files keep working: the chart's token names are only ever added to.
- The minimum requirements don't go up: Lazarus 3.0, FPC 3.2.2.
- The control keeps its default size, so upgrading doesn't shift your layout. Colors in the built-in styles may be fine-tuned.

Fixing a bug doesn't count as breaking compatibility, even if some code relied on the old, wrong behavior.

## Pull requests

For anything sizeable, open an issue or comment on an existing one first, so the work doesn't end up going in a different direction.

**Branches**: everything goes on `main`; larger features are built on a feature branch and merged back into `main`.

**Build and test**:

```
lazbuild tests/tyadvchart_tests.lpi
tests/tyadvchart_tests --all --format=plain
```

- lazbuild has to find TyControls' packages and this project's: install them in the IDE, or register them with `--add-package-link`. The test runner, like the example, also requires SynEdit, which comes with Lazarus.
- A few tests compare the chart with TyControls' source. Set the environment variable `TY_CORE_DIR` to a TyControls checkout; without it they are skipped.

Bug fixes should come with a test that fails without the fix.

**Ground rules**:

- Expected values come from the real ECharts: `tests/fixtures/advchart-*.json` are written by the node scripts in `tools/advchart-oracle/`, run against the ECharts 6.1 dist. Never edit them by hand; change the script and run it again.
- Visual values (colors, sizes) come from theme tokens, never hard-coded. The chart's tokens and rules are in `themes/advchart.tycss`; after changing it, run `powershell -File scripts/gen-advchart-theme.ps1` to regenerate `tyControls.AdvanceChart.Theme.pas`. Two fixtures record what TyControls makes of it; re-record one only when changing that is the point, and read its diff:
  - `tests/fixtures/advchart-theme-baseline.json` holds what every built-in theme, in both modes, resolves for each of the chart's tokens and theme keys. It changes when `advchart.tycss` does, or when TyControls' themes do. From `tests/`, run `TY_WRITE_BASELINE=1 ./tyadvchart_tests --suite=TAdvChartThemeTest.TestTheThemesResolveAsBefore` (in PowerShell, set `$env:TY_WRITE_BASELINE='1'` first).
  - `tests/fixtures/advchart-theme-lint.txt` holds what TyControls' theme linter says about `advchart.tycss`. From `tests/`, run `TY_WRITE_GOLDEN=1 ./tyadvchart_tests --suite=TAdvChartThemeLintGoldenTest` (in PowerShell, `$env:TY_WRITE_GOLDEN='1'`).
- No native LCL controls (`TEdit`, `TButton`, …) inside owner-drawn UI.
- Add new units to `tyadvancechart.lpk` (design-time ones to `tyadvancechart_dt.lpk`); add new test units to `tests/tyadvchart_tests.lpr`.
- `TTyCustomAdvanceChart` holds the implementation and `TTyAdvanceChart` is just a `published` section (see TyControls' [subclassing.en.md](https://github.com/ACTom/TyControls/blob/main/docs/subclassing.en.md)). After changing `TTyAdvanceChart`'s `published` section, do two more steps and read each diff:
  - Run `python scripts/gen-mimic.py` to regenerate `tests/test.advchart.customclasses.mimic.pas`. The diff should only show the lines you changed. The script copies `TTyAdvanceChart`'s *current* published section, so if other lines change, the publish order was changed by accident; regenerating copies the wrong order, it doesn't fix it.
  - From `tests/`, run `TY_WRITE_FRESH_STREAMS=1 ./tyadvchart_tests --suite=TAdvChartCustomClassesGuardTest.TestFreshFormFileTextUnchanged` (in PowerShell, set `$env:TY_WRITE_FRESH_STREAMS='1'` first) to update `tests/fixtures/customclasses/fresh-streams.txt`. Every line in the diff is a change to what a fresh instance writes to a form file.
- User-visible text goes in a `resourcestring` in `tyControls.AdvanceChart.StrConsts`, with the zh_CN `.po` under `languages/` updated to match.
- Examples use `.lfm` forms, have a title bar and can switch themes at runtime.
- Don't use LCL API newer than Lazarus 3.0; where you must, keep a path for older versions behind `LCL_FULLVERSION`.
- The units under `source/` are written so that both FPC and Delphi compile them (Delphi support is in progress). `TAdvChartDelphiSyntaxTest` checks most of the rules below and names the file and line when one is broken:
  - A unit starts with `{$I tyControls.AdvanceChart.Compiler.inc}`, not a `{$mode}` line; the units are in `{$mode delphi}`. Of the test units, those that need neither the LCL, the controls nor BGRA include `tests/tyadvchart.tests.inc` (`{$I ../tyadvchart.tests.inc}` under `tests/support/`), keep the rules of `source/` (except that they may branch on `FPC`) and run under Delphi too; the other tests, design-time units, examples and tools stay in `{$mode objfpc}`.
  - Those test units keep a few more rules, each a trap met under Delphi. They read files through `tests/support/test.support.rtl.pas`, `TyTestLoadLines` for the lines, `TyTestReadText` for the text and `TyTestReadBytes` for the bytes, and never call `LoadFromFile` or `LoadFromStream` themselves: Delphi's `TStrings` reads the ANSI code page by default and garbles a UTF-8 fixture. Nor do they read a file's bytes into a `string` (Delphi's is UTF-16); bytes go into a `RawByteString`. A test double (a fake text measurer, say) that counts in UTF-16 units takes the characters from the helpers of `tyControls.AdvanceChart.NativeStr` (`TyCodePointAt`, for one), and one that counts UTF-8 bytes uses `TyTestUtf8Len`; none looks at UTF-8 bytes itself. A path with a `/` in it is not split by `ExtractFilePath`: Delphi on Windows does not take `/` as a separator. Malformed UTF-8 that only FPC's `string` can hold (a lone escape of `#$80` or above) goes in the first branch of an `{$IFDEF FPC}`. `TAdvChartDelphiSyntaxTest` checks the calls of `LoadFromFile` and `LoadFromStream`.
  - A method used as an event or callback takes no `@`: `OnTimer := TimerFired`, not `@TimerFired`. `@` stays for the address of data and of plain unit-level routines.
  - A comment in braces can't contain another `{`; write such a comment with `(* … *)`.
  - An integer becomes a Double by `Double(1.0)` for a literal and `TyIntToDouble(n)` for an expression, never `Double(n)`: FPC in Delphi mode reads the integer's bits instead of converting it, and says nothing. A bare `1.0` is a Double as well: on Win64, float constants in `source/` are Double under both compilers, because `tyControls.AdvanceChart.Compiler.inc` sets FPC's `{$MINFPCONSTPREC 64}` (without it, as in the tests outside that set and in tools, FPC types a constant that a Single holds exactly, such as `1.0` or `0.5`, as Single); under dcc32, and under FPC where its best real type is the 80-bit `Extended`, a literal no Double holds exactly, such as `0.1`, and an expression of `Pi` stay `Extended`, as the next rule says.
  - An untyped constant of a `const` section whose value has a float literal, a `/` or `Pi` (`0.1`, `1e-4`, `6 * 3600000.0`, `Pi / 180`, `2 * Pi`) is written `Double(…)` as a whole: `cTouch = Double(0.1)` and `cRadian = Double(Pi / 180)`, not `cTouch = 0.1` and `cRadian = Pi / 180`. dcc64 under `{$EXCESSPRECISION OFF}` gives some such constants only single precision (`0.1` yes, `0.123456` no, by no rule one could keep), and dcc32, like FPC on its targets whose best real type is the 80-bit `Extended` (i386, for one), keeps every one `Extended`, computing and comparing with its 64-bit mantissa on the x87 (`{$MINFPCONSTPREC 64}` raises a constant to Double and no further, so only where FPC's best real type is Double (Win64, for one) does it make them all Doubles); written `Double(…)`, or as a typed constant, it is a Double under every compiler and on every target, as Lazarus for Win64 has it. `TAdvChartDelphiSyntaxTest` checks `source/` and the neutral test units.
  - Both arguments of `Min` and `Max` are integers or both are Doubles: write `Max(x, 0.0)`, not `Max(x, 0)`. With one of each, FPC picks the Single overload and rounds the result to single precision, while Delphi computes in double. With two Doubles they still differ at a NaN and at signed zeros: when the first argument is a NaN, FPC returns the second argument and Delphi the NaN; for a +0 and a -0, FPC returns the second argument, while Delphi's `Min` returns -0 and its `Max` +0. Where an argument can be a NaN or a -0, don't expect both compilers to agree (`MinValue`, `MaxValue`, `Hypot`, `Sign`, `Frac` and `Ldexp` differ at such edges too; `delphi/README.md` lists them). After changing floating-point code, run `python scripts/fpc-single-census.py`: it looks for single-precision code in FPC's assembler and compares it with the list in `scripts/fpc-single-census.txt` (`--selftest` only checks the script itself).
  - No calls of the run-time library's trigonometric, logarithmic and power functions (`Sin`, `Cos`, `Tan`, `ArcTan`, `ArcTan2`, `ArcCos`, `ArcSin`, `Ln`, `Log10`, `Power`, `IntPower`, …): call JsMath's `TyJs*` in `tyControls.AdvanceChart.JsMath` instead, `TyJsSin`, `TyJsCos`, `TyJsTan`, `TyJsAtan`, `TyJsAtan2`, `TyJsAcos`, `TyJsAsin`, `TyJsLog`, `TyJsLog10` and `TyJsPow`. They are fdlibm, as V8's `Math` is, and give the same bits under FPC and dcc64 (under dcc32 the x87 may leave a result a unit off in the last place); the run-time library's differ in the last bits between the compilers, and from upstream. For a function JsMath lacks (`Exp`, the hyperbolic ones, …), add its fdlibm transcription to JsMath first.
  - Numbers and text convert through `tyControls.NumberText`: `TyValFloat`, `TyTextToFloat`, `TyFloatToStr`, `TyFloatToStrG`, and for integers `TyValInt`, `TyStrToInt`, `TyStrToIntDef`, `TyTextToInt` and the rest; or through `TyJs*` (`TyJsNumberToString`, `TyJsToNumber`, …) where JavaScript's semantics are wanted. No calls of the run-time library's conversions (`Val`, `StrToFloat`, `TryStrToFloat`, `FloatToStr`, `FloatToStrF`, `FormatFloat`, the `StrToInt` and `StrToBool` families, …), and no float format specifier (`%g`, `%f`, `%e`, `%n`, `%m`) in a string: these read and write differently under FPC and Delphi, and some follow the locale. NumberText is FPC 3.2.2's own conversion code, so both compilers get the same digits, values and errors (on Lazarus for Win64, the target whose code it copies, bit for bit the run-time library's; on other Lazarus targets Win64's results, but for the digit count of `TyFloatToStrG`, which follows the target as FPC's does, and those differ from that target's run-time library as `delphi/README.md` lists), with a `.` for the decimal separator whatever the locale.
  - Nothing may depend on a floating-point exception being raised. FPC starts a program with invalid operation, division by zero and overflow unmasked, Delphi 13 with all six masked, and a Lazarus application may mask them itself: the same operation raises on one side and gives Inf or NaN on the other, and the chart has to get it right on both. Arithmetic that gives Inf or NaN in JavaScript goes inside `SetExceptionMask` the way the code does it today (`TyMaskJs` / `TyUnmaskJs`, for instance): mask all six, clear the sticky flags afterwards (on x86_64 MXCSR's too, which `ClearExceptions` leaves), and give the old mask back; Delphi masks all six by default, so there the wrapping changes nothing. Tests likewise: to check that the chart hands the host's floating-point traps back, compare the mask and the flags with `HostTrapsBefore` and `HostTrapsChange` from `tests/test.advchart.hosttraps.pas`, and make a test's own `1/0` only where division by zero is unmasked. After changing such code, run the tests both ways: as usual, and with `TY_FP_MASK_ALL=1` (in PowerShell, `$env:TY_FP_MASK_ALL='1'` first), which makes the test program mask all six exceptions as Delphi does.
  - Integer types go by the names both compilers know: `UInt64`, `IntPtr`, `UIntPtr`, `Cardinal`, `Integer`, not `QWord`, `PtrInt`, `PtrUInt`, `LongWord`, `LongInt`. Don't swap `PtrInt` for `NativeInt` either; in FPC that is a different type.
  - Conditional symbols are `MSWINDOWS` and `CPUX64`, not `WINDOWS` and `CPUX86_64`.
  - No `{$push}` / `{$pop}`. To switch range and overflow checks off for a stretch of code, include `tyControls.AdvanceChart.ChecksOff.inc` before it and `tyControls.AdvanceChart.ChecksBack.inc` after it; the pair doesn't nest. A directive only FPC knows goes inside `{$IFDEF FPC}` on the same line.
  - Overloaded routines carry `overload;` on every declaration.
  - No `case` over strings, no nested procedure variables (`is nested`), no `specialize`, no `+=`.
  - Code that depends on the native string's encoding goes through `tyControls.AdvanceChart.NativeStr`: a length or an index as JavaScript counts it, a string from a code point, the code point at a position, the first or the last character. No `UTF8Decode` / `UTF8Encode`, and no testing of UTF-8 bytes by hand: FPC's `string` is UTF-8 bytes, Delphi's is UTF-16.
  - Dynamic arrays that are assigned to each other or passed as `var` have the same named type on both sides: an existing `TTy…Array = array of T`, or a new one, declared once; string arrays are `TTyStringArray`. Delphi takes two separately written `array of T` for different types. Not `TArray<T>` either: with it FPC 3.2.2 can crash, depending on the order the units are compiled in.
  - A plain pointer list is a `TTyList`; `TyFloor64`, `TyCeil64` and `TyBoolText` take the place of `Floor64`, `Ceil64` and the three-argument `BoolToStr`; `GetTickCount64` is written `TThread.GetTickCount64`.
  - A non-ASCII character in a string constant is written as the character itself, or as a contiguous run of byte escapes (`#$E5#$9B#$BD`); never as single bytes joined by `+`, and never as a lone escape of `#$80` or above: Delphi reads those as an invalid character, and FPC doesn't notice.
  - A table from names to pointers is a `TTyHashList` (in `tyControls.AdvanceChart.HashList`), and a name in it is a `TTyHashKey`; no `TFPHashList`, and no `contnrs` in `uses`. Under FPC it is `TFPHashList` and a name is a `ShortString`; under Delphi a name is a `string`, since Delphi's `ShortString` holds ANSI only.
  - A stream made from a string for a parser holds UTF-8 bytes under both compilers: `TStringStream.Create(s, TEncoding.UTF8)` under Delphi, plain `TStringStream.Create(s)` under FPC. Delphi's `TStringStream.Create(s)` encodes as ANSI by default; FPC's `string` already is UTF-8 bytes.
  - After changing the public or published part of `TTyCustomAdvanceChart` / `TTyAdvanceChart`, or the package's dependencies, run `python scripts/api-manifest.py --check`; it fails when they no longer match `scripts/api-manifest.txt`. If the change is intended, rewrite the list with `--write` and commit it with the change.
  - With Delphi installed, `python scripts/delphi-probe.py` compiles the units that need only the RTL with dcc32 and dcc64; with `--values` it also builds and runs a small Delphi program that checks the values of the helpers that have a branch of their own for Delphi (optional; it needs RAD Studio).
- `delphi/core/` is a copy of TyControls' core units, for Delphi only; Lazarus never compiles it. The only changes allowed there are neutral rewrites that let both FPC and Delphi compile a unit: no change of behaviour, no bug fixes, and the commit message says so; a change of behaviour goes into TyControls first. After one, run `python -B scripts/core-copy-check.py run --write` (about twenty minutes with the pristine tree's results cached, forty to fifty without) and commit what it updates (`CHECKSUMS`, `CONDITIONALS` and `delphi/tests/expected/core.txt`) with the change, or the chart's `TAdvChartCoreCopyTest` fails. It writes only after `CORE CHECK OK`, and that needs the same test counts and the same core transcript from TyControls with and without the copy. `run` needs Windows, Lazarus in `C:\lazarus` (elsewhere: `--lazbuild`), BGRABitmap from Lazarus' online package manager (elsewhere: `--bgrabitmap`), and a clone of TyControls next to this repository, named `ty-controls` or `TyControls`, that holds the commit in `delphi/core/BASELINE` (elsewhere: `--ty-repo`). After changing the check script or the toolchain (Lazarus, FPC, BGRABitmap), add `--no-cache`: the cache's key does not cover them. Details are in `delphi/core/README.md`.
- A unit that cannot be written neutrally exists twice, under one name in two folders, never as one unit with branches by compiler: its Lazarus side, on what only FPC, the LCL or BGRABitmap give, in `source/lazarus/`; its Delphi side in `delphi/chart/` (`tyControls.AdvanceChart.Images`, `FastBatch`, `DeepSame`), or in `delphi/painter/` when it belongs to the painter (`tyControls.Bitmap`). `source/` itself stays neutral; dcc never sees `source/lazarus/`, and no Lazarus package has a path under `delphi/`. The two sides declare the same names with the same parameters. Change them together, and run what checks each: on Lazarus the test program (both ways after a change to floating-point code), whose `TAdvChartDelphiSyntaxTest` reads `delphi/painter/` and `delphi/chart/` too; on Delphi `python -B scripts/delphi-probe.py --all` and `--tests`, and `--paint` when what is drawn or measured can change (it needs `--pcp`; see `delphi/README.md`).
- Otherwise, follow the code around you.

**Commit messages** are in English, as `type(scope): summary`, e.g. `fix(tooltip): the box leaves the chart at the right edge`. If it fixes an issue, put `Fixes #N` in the body.

## Changelog

Each release's changes go in [CHANGELOG.en.md](CHANGELOG.en.md). It only records changes users can notice, each linked to its issue; docs, refactoring and tests are left out. Don't edit the changelog in a PR; it's written up at release time.
