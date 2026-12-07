# delphi/core/

21 units, for Delphi's use only: a copy of 20 core units of TyControls (the style engine: CSS lexer,
parser and values, the style model, theme bundles, the controller, built-in themes), and
`tyControls.PainterMath`, which holds the routines of TyControls' painter that touch no drawing backend,
moved out of `tyControls.Painter.pas` (see "PainterMath and PAINTER-MOVES"). Copied from TyControls commit
`591575de1ef68eba7cdbca6f27556625ddd82121` (the file `BASELINE`; first copied from `126d20a2` and moved
to `591575de` by merging, see "Changing the copy"), under TyControls' licence (modified
LGPL, see `COPYING.modifiedLGPL.txt` at the root). The chart under Lazarus never compiles this copy: it
uses TyControls itself.

## Three guard rails

1. The copy receives only changes that make it compile under both compilers: neutral rewrites, no
   change of behaviour on Lazarus, no bug fixes. The units contain no conditional compilation by
   compiler or framework. What must differ goes into a unit or include of the same name: `lazarus/`
   holds the Lazarus side, `../core-delphi/` the Delphi side. `CONDITIONALS` holds the number of
   conditional directives the files under `units/` and `lazarus/` may hold, 1: the CPU check in
   `lazarus/tyControls.RegVars.inc`, which only the Lazarus side compiles (one that names only operating
   systems does not count; the units themselves hold none).
2. `scripts/core-copy-check.py run` overlays the copy on a pristine export of TyControls at the baseline,
   carves that export's `tyControls.Painter.pas` by `PAINTER-MOVES`, builds, and runs TyControls' tests
   and the chart's tests: both trees must give the same suites with the same counts, all green, and the
   same core transcript. One TyControls test is widened on the overlay tree only (below).
3. No Lazarus package or project of this repository has a path under `delphi/` (`verify` and the chart's
   test `TAdvChartCoreCopyTest` check every `.lpk` and `.lpi` outside `delphi/`, in any letter case).

## What is here

- `BASELINE`: the TyControls commit. `CHECKSUMS`: FNV-1a 64 of every file under `units/` and `lazarus/`
  and of `PAINTER-MOVES` (line ends read as LF), one line each, `units/tyControls.PainterMath.pas` and
  `PAINTER-MOVES` among them; the chart's `TAdvChartCoreCopyTest.TestEveryCopiedFileIsListed` fails on a
  file under `units/` or `lazarus/` without its line. `CONDITIONALS`: the number of conditional
  directives.
- `units/`: the 20 units, CRLF, with their encoding and non-ASCII characters kept, and
  `tyControls.PainterMath.pas`, the one unit the baseline's `source/` does not have.
- `PAINTER-MOVES`: what of the baseline's `tyControls.Painter.pas` lives in `tyControls.PainterMath`, and
  how the check carves `Painter.pas` by it (below).
- `lazarus/`: the Lazarus side of what exists twice: `tyControls.Compiler.inc` (`{$mode objfpc}{$H+}` and
  the `classicprocvars` switch), `tyControls.RtlCompat.pas`, and `tyControls.RegVars.inc` and
  `tyControls.RegVarsEnd.inc` (`{$push}` and register variables on x86-64, then `{$pop}`, around
  `HairSegment`; see "PainterMath and PAINTER-MOVES"). In the check `run` adds them to the overlay tree's
  `source/`, and the unit to its `tycontrols.lpk`. They are not part of TyControls.
- `../core-delphi/`: the Delphi side of the same names (its `tyControls.RegVars.inc` and
  `tyControls.RegVarsEnd.inc` hold only a comment). `../fcl/` holds the Delphi versions of the FPC
  units the core uses (`zipper` among them). (Until the move to `591575de` there were two more:
  `tyControls.FwGraphics`, both sides, for the names of the LCL's `Graphics` that `tyControls.Types` and
  `tyControls.SystemTheme` used, and a Delphi `tyControls.PlatformWS` for SystemTheme. TyControls #227
  took the LCL out of both units, so nothing names them any more.)
- `../tests/tyadvchart_core.dpr` with `../tests/core-fixtures/`: the transcript, what the copied units give
  for a fixed set of inputs. `../tests/expected/core.txt` is FPC's output, the same on the pristine and
  the overlay tree but for the sections only the copy can give (below);
  `core.dcc32.txt` and `core.dcc64.txt` pin the informational lines each Delphi compiler prints differently.

## Commands (from the repository root)

```
python -B scripts/core-copy-check.py verify   # no compiler; format, line lengths, checksums, conditionals,
                                              # PAINTER-MOVES against units/, project paths
python -B scripts/core-copy-check.py diff     # lines added and removed per file against the baseline, the
                                              # carve, and what PainterMath changed in each moved text
python -B scripts/core-copy-check.py carve --out DIR [--ty-src DIR]
                                              # the overlay tree run builds, written into DIR, not built
python -B scripts/core-copy-check.py run      # the proof: builds and tests both trees (see below for how long)
python -B scripts/delphi-probe.py --core      # the transcript with dcc32 and dcc64 against core.txt
python -B scripts/delphi-probe.py --all       # every neutral unit of source/ and the copy, both compilers
```

`run` ends with `CORE CHECK OK` or `CORE CHECK FAILED`. It builds the core transcript on both trees:
the overlay's must equal the pristine one line by line, with `--write` too, since a line that differs is
a change of behaviour on Lazarus whether or not a test counts it; without `--write` it must also equal
`core.txt`. The sections `blur`, `blend` and `hairline` are the exception: they run `tyControls.PainterMath`,
which the pristine tree does not have, so the program prints them only when `TY_PAINTERMATH` is defined,
which `run` passes to lazbuild (`--opt=-dTY_PAINTERMATH`) on the overlay tree only; the overlay's
transcript must hold them, the pristine one must not, and the two are compared without them. dcc's side
always defines it. `run --write` also rewrites `CHECKSUMS`, `CONDITIONALS` and `core.txt`, only after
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

## PainterMath and PAINTER-MOVES

TyControls' `tyControls.Painter.pas` draws with BGRABitmap and the LCL, but many of its routines touch
neither: the blend modes' formulas, the canvas shadow's blur, the hairline rasteriser's coverage, a few
helpers of text and scale. A painter on another backend (Delphi's) must compute the same, so those routines
live in `units/tyControls.PainterMath.pas`, which both compilers compile, under the same guard rails as the
other units. The copy holds no edited `Painter.pas`: `PAINTER-MOVES` lists what moved, and the check takes
it out of the baseline's `Painter.pas` each time (`run`, `carve`, `diff`). 17 routines moved, with the type
`THairCtx` and the variables `GHairCov` and `GHairTouched` that `HairSegment` needs. Four of them
(`TyIsCJKCodepoint`, `TySplitTextLines`, `TyClampRadiusPx`, `TyDeviceScaleOf`) are declared in `Painter.pas`'s
interface and used by other TyControls units: they are `forward` entries, which keep their declaration,
lead comment and header in `Painter.pas` and get a body of one call of the unit's routine. The other 13 are
`move` entries, deleted from `Painter.pas`. Other candidates (wrapping, ellipsis, the right-to-left test,
`MakeDistanceBand`...) stay, as moving them needs a change in TyControls first; the Delphi painter has
copies of them (`../README.md`, Known differences, The painter).

The unit holds each entry's text as the baseline has it, lead comment included, but for what both compilers
need (`diff` prints every difference). Today that is one: `HairSegment`'s `{$push}`,
`{$IFDEF CPUX86_64}{$OPTIMIZATION REGVAR}{$ENDIF}` and `{$pop}` (a conditional by CPU, which the units may
not hold, and dcc has no push and pop) are spelled as a pair of includes of the same name on both sides,
`{$I tyControls.RegVars.inc}` on the line before the routine and `{$I tyControls.RegVarsEnd.inc}` on the
line after it. `lazarus/` holds the push with register variables on x86-64, and the pop: what TyControls
has. `../core-delphi/` holds nothing in either, since dcc keeps locals in registers whenever it optimises
(`{$O+}`, its default). Register variables change no result, only the speed: the carve first left the three
lines out, and a microbenchmark then showed `HairSegment` 15 to 20 % slower on Lazarus for x86-64 without
them (359-366 ms against 319-331 ms over 20000 segments). `scripts/core-copy-check.py` reads the pair as
the push and the pop they are (`PUSH_POP_INCLUDES`), so rule 6 below holds in the unit as in `Painter.pas`.
The comment above `THairCtx`, which moves as its lead (rule 7), is `HairSegment`'s and speaks of the register
variables. On Lazarus the carve changes nothing else: the moved code is the same, compiled in the same
package with the same mode (`lazarus/tyControls.Compiler.inc`), the unit comes last in `Painter.pas`'s
implementation uses clause, so its names come before those of the other units as `Painter.pas`'s own did,
and each forwarded routine costs one more call.

`PAINTER-MOVES` (ASCII, `#` starts a comment) has a line `unit tyControls.PainterMath` and one line per
entry, `<kind> <name> <mode> [lead=auto|none|<lines>] fnv=<16 hex digits>`; kind is `routine`, `type` or
`var`, mode `move` or (a routine only) `forward`. The check carves by these rules:

1. `Painter.pas` is read with every CRLF as LF; for the search its comments, directives and strings are
   blanked, brace comments nesting as FPC reads them in objfpc mode (an extent must read the same when they
   do not, as dcc reads them).
2. A routine is a header at column 0 after the first `implementation` at column 0: `function`,
   `procedure`, `constructor`, `destructor` or `operator`, `class` before it or not. A dotted name is a
   method and never matches.
3. The header ends at the first `;` outside parentheses, with every calling directive after it
   (`inline;`, `overload;`, `forward;`...); with `forward` or `external` it declares, it has no body.
4. The body ends at the first `end;` at column 0.
5. An entry's name matches case-insensitively, and exactly one body must match.
6. A routine's extent is its lead comment, the lines of directives only directly above its header, the
   header and the body, and the lines of directives only after its `end;` that close what the extent opened
   (`{$pop}`, `{$ENDIF}`). Within an extent `{$push}` and `{$pop}`, `{$IF...}` and `{$ENDIF}` balance, and a
   switch lies inside a `{$push}` of the extent (it would outlive the extent otherwise). An extent must not
   start inside a `{$IF...}` or a `{$push}`. An include of `tyControls.RegVars.inc` counts as a `{$push}`,
   one of `tyControls.RegVarsEnd.inc` as a `{$pop}`.
7. The lead: `lead=auto`, the default, takes the comment lines directly above (no blank line between; an
   empty line inside the comment belongs to it) and refuses a comment that begins on a line of code;
   `lead=none` takes nothing; `lead=N` takes the N lines above, which must be one comment of their own.
   Two comments in `Painter.pas` stand above something else than what they describe: the one above
   `TyIsCJKCodepoint` is `TyWrapTextCJK`'s, and a blank line keeps it out; `HairSegment`'s stands above
   `type THairCtx`, so it moves as `THairCtx`'s lead.
8. A `type` entry is a declaration `  Name =` at column 2 in a top-level `type` section of the
   implementation, to its `  end;` (a record, object or class) or its `;`; a `var` entry is a line
   `  Name:` that declares that name alone. When the section holds nothing else, its `type` or `var` line
   belongs to the extent too, and the lead is the comment above that line.
9. `move` deletes the extent and one blank line next to it (the one after, else the one before).
   `forward` keeps the lead and the header and puts `begin`, `[Result := ]tyControls.PainterMath.Name(the
   parameters);` and `end;` in place of the body, qualified so that it does not call itself; it needs
   exactly one declaration in `Painter.pas`'s interface, and a `move` of a routine declared there is an
   error. A routine with a `forward;` declaration in the implementation is not handled.
10. `fnv` is FNV-1a 64 of the extent's text read as LF; another value is an error: the entry changed in the
    baseline.
11. Closure: an extent names nothing (but after a `.`, and but what it declares itself) that stays declared
    at the top level of the carved `Painter.pas`, routines, types, constants, variables and enumeration
    values; and no `move` entry stays declared there.
12. The unit: each entry is in `units/tyControls.PainterMath.pas` exactly once (routines in its
    implementation, types and variables in its interface) by the same rules, each routine is declared in its
    interface with the header its body has, and the unit declares nothing else at its top level. `verify`
    checks this part and the list's format; it cannot check the hashes, which are of TyControls' text.
13. The unit is appended last to `Painter.pas`'s implementation uses clause, and to `tycontrols.lpk` after
    the item of `tyControls.Types`, as the units of `lazarus/` are.

Every error stops `carve` and `run` before anything is built. `diff` prints, after the files, the lines the
carve took out or forwarded and, per entry, the difference between the baseline's text and the unit's.
`carve --out DIR` writes the overlay tree `run` builds (the copy over a TyControls export, `Painter.pas`
carved, TyControls' engine test widened) into a new folder without building it; `--ty-src DIR` starts from a
TyControls tree at the baseline instead of exporting one.

When the baseline moves and an entry's hash no longer matches, look at what changed in `Painter.pas`, bring
the change into the unit, and write the new hash (the error prints it). A routine the baseline deleted or
renamed is "not found". A new routine to move needs an entry with its hash and its text in the unit; the
transcript's sections `blur`, `blend` and `hairline` show what the moved arithmetic gives under each compiler.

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
`../tests/expected/core.dcc32.txt` (75 lines) and `core.dcc64.txt` (43 lines; line number, tab, the line):
a line that starts or stops differing, or differs otherwise, fails `--core`. The first five items make the
43 lines of each, the last the other 32 of dcc32's.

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
- The painter's arithmetic under dcc32 only (`tyControls.PainterMath`; 32 lines of `core.dcc32.txt`): dcc32
  computes on the x87 in extended precision and rounds where it stores, and takes the literals of the
  luminosity (0.3, 0.59, 0.11) as Extended values; FPC for Win64 and dcc64 round every operation to Double.
  The digest of the non-separable blend modes differs for every case of the `blend` section, with it the
  separable one of color-burn and soft-light, and the `blur` digests of the box blurs of deviation 2, 3.25
  and 6. Every input is a multiple of 1/16, the same Double everywhere. dcc64 prints all three sections as
  FPC does; dcc32 too the blurs of the Gaussian kernel (below a deviation of 2, through `Exp`), the
  Porter-Duff factors and the hairlines. Measured value by value: a blended channel (0 to 1) differs by at
  most 2.3e-16, a blurred value by one ulp of a Single, far below the 1/255 of the 8-bit channel the
  painter makes of them.
