# delphi/

Work in progress: what a Delphi build of `TTyAdvanceChart` needs besides `source/`, and the programs that
check it. The chart cannot be used from Delphi yet: the control unit and five others (Render, Images,
DirtyRect, ToolboxDlg, KeyNav) need the LCL or BGRABitmap, and two units exist only as compile-only
placeholders (see the last section). Lazarus never sees this folder: it is on none of the packages' or projects' search paths,
and a Lazarus build uses FPC's own units.

## core/ and core-delphi/

`core/` is a copy of 20 core units of TyControls (the style engine), edited only so that both compilers
compile them; `core-delphi/` holds the Delphi side of the units and the include that exist twice (the
Lazarus side is `core/lazarus/`, which no dcc call sees). The chart's units under `source/` use them under
Delphi. How the copy is kept honest, and what still differs from FPC, is in `core/README.md`. Lazarus
never sees any of it: the chart builds against TyControls itself.

## fcl/

Delphi-only units: under the names of the Free Pascal units the chart's sources and the core copy use, so
that the same `uses` clauses compile with both compilers, and two helper units of this project's own that
the JSON ports use. Each unit's header says what it is and how it differs from FPC's.

- `fpjson`, `jsonscanner`, `jsonreader`, `jsonparser`: ports of Free Pascal 3.2.2's fcl-json
  (`packages/fcl-json/src/`), under its licence (`COPYING.FPC` here; see `THIRD-PARTY-NOTICES.md`).
- `DOM`, `XMLRead`: a small reader of this project's own with fcl-xml's names, for the part the map
  reader (`Geo`, `GeoSvg`) uses; it builds a read-only tree. Not a port of FPC's code.
- `zipper`: the reading half of FPC's `TUnZipper` (`packages/paszlib/src/zipper.pp`), which the core copy's
  theme bundles use. It reads ZIP itself, following FPC's order of reading, with `System.ZLib` doing the
  inflating; it is not built over `System.Zip`, which decides some damaged archives otherwise than FPC
  (see its header and `THIRD-PARTY-NOTICES.md`). It writes nothing.
- `dynlibs`: FPC's `LoadLibrary`, `GetProcedureAddress` and `UnloadLibrary` over `Winapi.Windows`
  (`Data` reaches kernel32's time zone routines through it). Windows only.
- `tyfclnum` (this project's own, no FPC unit of that name): every conversion between floating-point
  numbers and text that the JSON ports make, and `StrToBool`: FPC's own conversions, as
  `source/tyControls.NumberText.pas` ports them, with the locale's separators where FPC's take them. The
  ports read integers with that unit's ports of FPC's `StrToInt` family.
- `tyfclutf8` (this project's own, no FPC unit of that name): every conversion of bytes read from a
  stream into a string in the JSON ports.

## Known differences from FPC

- JSON object member names are not cut at 255 bytes. FPC keeps them as `ShortString`s: a longer name is
  cut, and two names that differ only after byte 255 are a duplicate, which raises.
- Each `\uXXXX` escape is one UTF-16 code unit, appended as it is: a valid surrogate pair stays a pair, an
  unpaired surrogate is kept, `\u0000` is kept as `#0`. FPC 3.2.2 damages a valid pair that follows an odd
  number of escapes, drops unpaired surrogates and drops `\u0000`.
- `JSONStringToString` drops the character after an unknown escape, as FPC's drops an ASCII one
  (`a\qb` gives `ab`); a non-ASCII character goes as a whole, where FPC's drops only its first UTF-8
  byte and leaves the rest as invalid bytes.
- The options `joUTF8` and `UseUTF8` change nothing: the ports' strings are UTF-16 whatever they say.
- Bytes read from a stream are decoded as UTF-8, and an invalid sequence becomes U+FFFD; nothing raises.
  FPC keeps the raw bytes in its string.
- `DumpJSON` writes UTF-8, as FPC's does; an unpaired surrogate the port kept comes out as the encoder's
  replacement character (`EF BF BD`), while `AsJSON` keeps the unit.
- Numbers and their text convert as in FPC: the JSON ports call FPC 3.2.2's own `Str`, `Val`,
  `FloatToStr`, `TryStrToFloat`, `StrToInt` family and `TryStrToBool`, ported in
  `source/tyControls.NumberText.pas`. A Double is written and read with FPC's digits and bits, the
  last-place errors of FPC's conversions included: `-0.0` keeps its sign, `1e309`, `-1e309` and the
  other out-of-range literals read as +Inf or -Inf, `1.7976931348623157e308` reads as
  `7FEFFFFFFFFFFFFF`, and a number text of more than 255 characters is refused (`EJSONParser` from the
  reader, `EConvertError` from a number's `AsString` and a `TJSONString`'s conversions). A
  `TJSONString`'s `AsInteger`, `AsInt64`, `AsQWord`, `AsFloat` and `AsBoolean` read the shapes FPC's
  read: `%101` is 5, `&17` is 15, `2147483648` wraps to an Integer, a leading tab is accepted, and
  `AsFloat` and `AsBoolean` accept a trailing line feed and read `e5` as 0. The transcript's `jsonnum`
  section compares all of these. Where `Val` cannot read the text, `AsFloat` tries the locale's
  separators, and setting `AsFloat` writes the locale's decimal separator, as FPC's do. One difference
  is left: `AsBoolean` of a text read as a NaN (`Nan`) raises `EInvalidOp` under FPC, which does not
  mask invalid operations, and is True under Delphi, which masks them (the number transcript pins it).
- Two quirks of FPC's lists on the JSON array side are not copied: setting `TJSONArray.Items[i]` to the
  object already there frees it in FPC; `Move(i, i)` with `i` out of range raises in FPC.
- Deliberate limits, where FPC has none, each raising the unit's own exception instead of overflowing the
  stack (the readers and the destructors recurse per level, and a Delphi program's default stack
  overflows at depths FPC survives): JSON arrays and objects nest at most 1000 levels (`EJSONParser`);
  XML elements at most 4096 levels and XML entity references at most 64 levels (`EXMLReadError`).
- The four JSON ports are compiled without range and overflow checks (`{$R-}{$Q-}`), as FPC builds its
  fcl-json, whatever the project sets: with them on, `TJSONInt64Number` of 2^40 gives `AsInteger` 0 as
  in FPC, not `ERangeError`.
- `XMLRead` implements only the option set the chart uses (PreserveWhitespace and ExpandEntities on,
  Namespaces and Validate off) and raises `EXMLReadError` for any other. It also raises, where FPC reads
  on, for an XML 1.1 declaration; in an internal subset, for parameter entities, external entity
  declarations and ELEMENT, ATTLIST and NOTATION declarations (only internal general entity declarations,
  comments and processing instructions are read); and beyond the limits above. FPC applies the defaults
  of an internal-subset `<!ATTLIST>` (measured: `<!ATTLIST svg id CDATA "dflt">` gives the root
  `id="dflt"`); the stand-in rejects such a declaration, a known candidate for later. Its name-character
  tables follow XML 1.0 (fifth edition) and may differ from FPC's for some names outside ASCII. Its
  error messages are its own.
- `TTyHashList` (`source/tyControls.AdvanceChart.HashList.pas`, FPC's `TFPHashList` under FPC) is keyed
  by `string` under Delphi, so its names are not cut at 255 bytes.

## tests/

- `compile-only/`: two placeholders, `Graphics` and `tyControls.Painter`, that stand for the LCL's
  `Graphics` and TyControls' painter so that the chart's measuring unit compiles. They are on dcc's paths
  in every mode of `scripts/delphi-probe.py` (its `DCC_PATH`), but only `--all` compiles units that use
  them: they compile, but are wrong at run time.

- `tyadvchart_fcl.dpr` and its `.inc` files: the transcript. It prints one line per result for a fixed
  set of JSON and XML inputs, and is built with FPC (FPC's own units) and with dcc32 and dcc64 (the
  ports). Every compiler must print `expected/fcl.txt`, except that for dcc a line starting with `~ ` is
  informational: the informational lines a compiler prints differently are pinned, and must be exactly
  those of `expected/fcl.dcc32.txt` or `expected/fcl.dcc64.txt` (line number, tab, the line it prints).
  A line that starts to differ, stops differing or differs otherwise fails the run.
- `tyadvchart_values.dpr`: Delphi only. Assertions on what the transcript cannot show: the Delphi branches
  of chart helpers, the JSON ports' strings, escapes and limits, the XML reader's limits and entity
  expansion, `TTyHashList`, `dynlibs`. It prints `DELPHI VALUES OK` as its last line.
- `expected/fcl.txt`: FPC's output of the transcript; `expected/fcl.dcc32.txt` and `fcl.dcc64.txt`: the
  informational lines each Delphi compiler prints differently.
- `tyadvchart_num.dpr` and its `.inc` files: the number transcript, the same way: what the chart's
  arithmetic gives for fixed inputs, built with FPC, dcc32 and dcc64 under the chart's switches (it
  includes `source/tyControls.AdvanceChart.Compiler.inc`). Its inputs come from an integer generator
  (`NumNext`, xorshift64*), and a section that sums up many results prints their FNV-1a digest
  (`NumDigestAdd`). `expected/num.txt` is FPC's output; `expected/num.dcc32.txt` and `num.dcc64.txt` pin
  the informational lines each Delphi compiler prints differently. In the `single` section (Single
  arithmetic) dcc64 differs only for the square root of a Single expression stored in a Double (FPC
  takes it in single precision, dcc64 in double), dcc32 (the x87) in six classes. In the `jsmath`
  section (JsMath's `TyJs*` functions, 120,000 inputs each) dcc64 gives FPC's bits for every function,
  and dcc32 differs in all ten digests and in one of the sampled results. The `text` section runs
  `source/tyControls.NumberText.pas`, the port of FPC's own float and text conversions, on the texts of
  `tests/fixtures/numtext-corpus.txt` and on the doubles of its Lazarus test; its lines are compared
  lines, and dcc32 and dcc64 print every one of them as FPC does. The `int` section runs the same unit's
  readers of integers and Booleans (FPC's `Val` for integers, its `StrToInt` family and `TryStrToBool`)
  on the same texts; dcc32 and dcc64 print every line as FPC does but one, pinned for both: the texts
  `TyTextToBool` reads as a NaN, which raise `EInvalidOp` under FPC and give True under Delphi.
- `tyadvchart_core.dpr` with `core-fixtures/`: the transcript of the core copy, the same way: FPC builds it
  against TyControls as it is and with the copy laid over it (`scripts/core-copy-check.py run` does both,
  requires the same output, and writes `expected/core.txt`), dcc32 and dcc64 build it with `--core`, and
  the lines they print differently are pinned in `expected/core.dcc32.txt` and `core.dcc64.txt`.

## Running

From the repository root, on Windows with Delphi's `dcc32`/`dcc64` and FPC 3.2.2 (Lazarus's):

```
python -B scripts/delphi-probe.py --fcl      # the transcript with FPC, dcc32 and dcc64
python -B scripts/delphi-probe.py --num      # the number transcript with FPC, dcc32 and dcc64
python -B scripts/delphi-probe.py --values   # the units that need only the RTL, then the values program
python -B scripts/delphi-probe.py --core     # the core transcript with dcc32 and dcc64
python -B scripts/delphi-probe.py --all      # every neutral unit of source/ and the core copy
python -B scripts/delphi-probe.py            # the units that need only the RTL
```

`--bin` and `--fpc` point at other installations. After changing the transcript program, regenerate the
expected files with `python -B scripts/delphi-probe.py --fcl --write-expected` (it runs all three
compilers and writes `expected/fcl.txt` and the two pinned files, or nothing when a compared line of
dcc32 or dcc64 differs from FPC's), then review the diff before committing it; `--num --write-expected`
does the same for the number transcript (`expected/num.txt` and its two pinned files). For the core
transcript, `core.txt` comes from `scripts/core-copy-check.py run --write`, and `--core --write-expected`
writes only the two pinned files.

## Still missing

`python -B scripts/delphi-probe.py --all` compiles every unit under `source/` except the six above (110
units) and every unit of the core copy except `tyControls.Controller` (19 units), with both compilers
(129 on each). It needs no placeholder folder: the two placeholders in `tests/compile-only/` are on
dcc's paths. `Graphics` and `tyControls.Painter` have no Delphi implementation yet, and neither has
`tyControls.Controller`, which needs the painter and the control classes.
