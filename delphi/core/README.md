# delphi/core/

A copy of 20 core units of TyControls (the style engine: CSS lexer, parser and values, the style model,
theme bundles, the controller, built-in themes), for Delphi's use only. Copied from TyControls commit
`591575de1ef68eba7cdbca6f27556625ddd82121` (the file `BASELINE`; first copied from `126d20a2` and moved
to `591575de` by merging, see "Changing the copy"), under TyControls' licence (modified
LGPL, see `COPYING.modifiedLGPL.txt` at the root). The chart under Lazarus never compiles this copy: it
uses TyControls itself.

## Three guard rails

1. The copy receives only changes that make it compile under both compilers: neutral rewrites, no
   change of behaviour on Lazarus, no bug fixes. The units contain no conditional compilation by
   compiler or framework (`CONDITIONALS` holds the number of directives allowed, 0; one that names only
   operating systems does not count). What must differ goes into a unit or include of the same name:
   `lazarus/` holds the Lazarus side, `../core-delphi/` the Delphi side.
2. `scripts/core-copy-check.py run` overlays the copy on a pristine export of TyControls at the baseline,
   builds, and runs TyControls' tests and the chart's tests: both trees must give the same suites with
   the same counts, all green, and the same core transcript. One TyControls test is widened on the
   overlay tree only (below).
3. No Lazarus package or project of this repository has a path under `delphi/` (`verify` and the chart's
   test `TAdvChartCoreCopyTest` check every `.lpk` and `.lpi` outside `delphi/`, in any letter case).

## What is here

- `BASELINE`: the TyControls commit. `CHECKSUMS`: FNV-1a 64 of every file under `units/` and `lazarus/`
  (line ends read as LF). `CONDITIONALS`: the number of conditional directives.
- `units/`: the 20 units, CRLF, with their encoding and non-ASCII characters kept.
- `lazarus/`: the Lazarus side of what exists twice: `tyControls.Compiler.inc` (`{$mode objfpc}{$H+}` and
  the `classicprocvars` switch) and `tyControls.RtlCompat.pas`. In the check `run` adds them to the
  overlay tree's `source/`, and the unit to its `tycontrols.lpk`. They are not part of TyControls.
- `../core-delphi/`: the Delphi side of the same names. `../fcl/` holds the Delphi versions of the FPC
  units the core uses (`zipper` among them). (Until the move to `591575de` there were two more:
  `tyControls.FwGraphics`, both sides, for the names of the LCL's `Graphics` that `tyControls.Types` and
  `tyControls.SystemTheme` used, and a Delphi `tyControls.PlatformWS` for SystemTheme. TyControls #227
  took the LCL out of both units, so nothing names them any more.)
- `../tests/tyadvchart_core.dpr` with `../tests/core-fixtures/`: the transcript, what the copied units give
  for a fixed set of inputs. `../tests/expected/core.txt` is FPC's output, the same on the pristine and
  the overlay tree;
  `core.dcc32.txt` and `core.dcc64.txt` pin the informational lines each Delphi compiler prints differently.

## Commands (from the repository root)

```
python -B scripts/core-copy-check.py verify   # no compiler; format, line lengths, checksums, conditionals,
                                              # project paths
python -B scripts/core-copy-check.py diff     # lines added and removed per file against the baseline
python -B scripts/core-copy-check.py run      # the proof: builds and tests both trees (see below for how long)
python -B scripts/delphi-probe.py --core      # the transcript with dcc32 and dcc64 against core.txt
python -B scripts/delphi-probe.py --all       # every neutral unit of source/ and the copy, both compilers
```

`run` ends with `CORE CHECK OK` or `CORE CHECK FAILED`. It builds the core transcript on both trees:
the overlay's must equal the pristine one line by line, with `--write` too, since a line that differs is
a change of behaviour on Lazarus whether or not a test counts it; without `--write` it must also equal
`core.txt`. `run --write` also rewrites `CHECKSUMS`, `CONDITIONALS` and `core.txt`, only after
`CORE CHECK OK`. `diff --patch FILE` writes what would go back to TyControls as a unified diff. The
chart's test `TAdvChartCoreCopyTest` fails when `CHECKSUMS` and the files disagree, so a change to the
copy needs `run --write` and its result committed.

`run` widens one TyControls test on the overlay tree, and says so in its output (`overlay: widened
TyControls' tests/test.engine.nolcl.pas: ...`). That test (`TEngineWithoutLclTest`, TyControls #227)
reads the uses clauses of the theme engine's units in `source/` and allows only the engine and a fixed
list of RTL and FCL units outside it. The copy's units also name `tyControls.RtlCompat` (it exists on
both sides because the units hold no conditional compilation), so on the overlay tree the test would
fail although nothing of the LCL is named. Before building the overlay tree `run` adds to that list
every unit of `lazarus/` that a unit of the copy names, after checking that each of them names only
units the test allows already (today `tyControls.RtlCompat`, which names only `Classes`): the test still
proves that the copy's engine takes nothing from the LCL. If TyControls writes the list differently,
`run` stops and says so; the pristine tree's test is never touched. The clean fix would be in
TyControls' test.

`run` takes about 20 minutes when the pristine tree's results are cached and 40 to 50 minutes when they
are not. They are cached in the work folder with the pristine transcript, keyed on the baseline and on
what the chart's tests are built from and read, and used only while the transcript's program and fixtures
are still those the cached transcript was built from; a commit that only touches `delphi/core/` keeps
them. `run --no-cache`
runs the pristine tree again. Nothing in the key covers `scripts/core-copy-check.py`, Lazarus, FPC or
BGRABitmap: after changing one of them, use `--no-cache`.

What `run` needs, with the script's defaults:

- Windows.
- Lazarus in `C:\lazarus` (`--lazbuild PATH` names another `lazbuild.exe`), with its configuration in
  `%LOCALAPPDATA%\lazarus`: each tree's private configuration starts from its `environmentoptions.xml`.
- BGRABitmap as Lazarus' online package manager installs it,
  `%LOCALAPPDATA%\lazarus\onlinepackagemanager\packages\BGRABitmap\bgrabitmap\bgrabitmappack.lpk`
  (`--bgrabitmap LPK` names another).
- A clone of TyControls named `ty-controls` or `TyControls` next to this repository (for a worktree:
  next to its main checkout) that holds the commit in `BASELINE` (`--ty-repo DIR` names another). Only
  `git archive` is run in it.
- A work folder: `tyadvancechart-core-check` in the temporary directory, or `--work DIR`.

## Changing the copy

Only neutral rewrites, and the commit message says so. A change of behaviour goes into TyControls first,
and comes here with a new baseline.

Moving to a new baseline, by hand:

1. Export the old and the new baseline commit of TyControls (`git archive ... | tar -x -m`).
2. For each unit, `git merge-file` the copy (current), the old baseline (base) and the new baseline
   (other). Resolve a conflict so that FPC sees what the new baseline has and dcc still compiles it, and
   look in `../core-delphi/` and `lazarus/` for what nothing names any more.
3. Put the new commit into `BASELINE` and run `verify`. It checks that no line is longer than 1020 bytes:
   dcc reads a source file in blocks of 4 KB, and a longer line that runs over the end of a block stops
   it with F2069, so whether such a line compiles depends on what comes before it (a line of 1023 bytes
   in `tyControls.BuiltinThemeData` compiled at `126d20a2` and did not after the merge with `591575de`).
   Split a long string literal into two literals joined by `+`, as the copy does elsewhere. Then only the
   checksums should be wrong.
4. `diff --patch` before and after: the copy's own changes must be the same, but for the conflicts'
   resolutions and the split lines.
5. Untyped float constants: under the copy's `{$EXCESSPRECISION OFF}` dcc64 makes some of them Single,
   and dcc32 keeps all of them Extended (`../README.md`, "Untyped float constants"). Build the Lazarus
   test program and run `TAdvChartDelphiSyntaxTest`: its `TestUntypedFloatConstants` reads `units/` too
   and lists every untyped constant whose value has a float literal, a `/` or `Pi`, or names such a
   constant. Write each value it lists `Double(...)`, a neutral rewrite. At `591575de` the copy has none.
6. `--all`, the other probe modes and `run --write`; then `delphi-probe.py --core --write-expected` and
   `--core`, and explain every pinned line of `core.dcc32.txt` and `core.dcc64.txt` that changed.

Changes that go back into TyControls need the two generators changed with them: the generated units
`tyControls.DefaultTheme.pas` and `tyControls.BuiltinThemeData.pas` have long lines split to at most
1020 bytes and a `uses tyControls.RtlCompat`, so `scripts/gen-defaulttheme.ps1` and
`scripts/gen-builtinthemes.ps1` of TyControls must write that too, or the next generation undoes it.

## Things a maintainer would trip over

- `tyControls.Css.AddOns` compares procedural values as `@GListeners[i] = @AProc`. That is right only under
  the `classicprocvars` switch of `lazarus/tyControls.Compiler.inc`; the include must keep it.
- The edits are behaviour-neutral, not always code-identical on Lazarus. `TTyStyleModel.CacheCurrent`
  lost `inline`, because Delphi refuses the directive there, so one call site in `ResolveStyle` is a real
  call now. The names of generic specializations get other `$crc` values in five TyControls units outside the
  copy (the ones with `specialize TDictionary`); the code is the same after renaming.
- On Delphi for macOS the system appearance is not read. `tyControls.SystemTheme` reads it under `DARWIN`
  through `MacOSAll`, an FPC unit, into a `Char` buffer it fills with UTF-8 (a `Char` is UTF-16 under
  Delphi), so `../core-delphi/tyControls.Compiler.inc` does not define `DARWIN`, and on macOS Delphi takes
  the unit's branch for other systems: the scheme comes back `tssUnknown`, and a theme that follows the
  system keeps its mode. `tyControls.Controller`, which does not compile under Delphi yet, would take its
  branch for other systems there too and not seed `PingFang SC` as the fallback font. Both need a unit
  of the same name on each side; it is to come with Controller's Delphi side (phase 3, the controls).
- The conditional count treats a directive whose symbols are all operating-system names as one by
  operating system. But in the copy `DARWIN`, `UNIX` and `BSD` are defined only by FPC, `POSIX` and
  `MACOS` only by Delphi (`WINDOWS` by both: the Delphi include defines it from `MSWINDOWS`), so away from
  Windows a directive on those names selects by compiler, though it is not counted.

## Known differences from FPC that are not handled

Under dcc32 and dcc64 these print differently from FPC. They are pinned as informational (`~ `) lines in
`../tests/expected/core.dcc32.txt` and `core.dcc64.txt` (43 lines each; line number, tab, the line): a
line that starts or stops differing, or differs otherwise, fails `--core`.

- Columns: after non-ASCII text earlier in the source, the lexer's column counts bytes under FPC and the
  characters of the string under Delphi (20 lines).
- Non-ASCII outside a string or comment: FPC's lexer makes one delimiter token per byte, Delphi's one per
  character (3 lines). The same shows in an unquoted value such as a Chinese font name: FPC keeps the bytes
  apart in the raw value, Delphi keeps the characters (4 lines).
- Exception text: the message of a failed float conversion, of a damaged deflate stream, and the part of a
  parser message that quotes the offending character (5 lines).
- Bytes that are not valid UTF-8 in a stylesheet, a manifest, a file in a theme folder or archive, or an
  entry name: FPC keeps them, Delphi gives U+FFFD (9 lines).
- `\u` escapes in `theme.json`: FPC 3.2.2's JSON scanner damages some (a second escape in a row loses
  bytes, a surrogate pair after one escape is dropped); the Delphi port in `../fcl/` does not copy that, so
  a theme whose manifest writes its name that way loads with a damaged name on Lazarus and a correct one on
  Delphi (2 lines).
