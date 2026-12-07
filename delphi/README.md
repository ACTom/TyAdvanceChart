# delphi/

Work in progress: what a Delphi build of `TTyAdvanceChart` needs besides `source/`, and the programs that
check it. The chart cannot be used from Delphi yet: the control unit and five others (Render, Images,
DirtyRect, ToolboxDlg, KeyNav) need the LCL or BGRABitmap, and two units exist only as compile-only
placeholders (see the last section). Lazarus never sees this folder: it is on none of the packages' or projects' search paths,
and a Lazarus build uses FPC's own units.

## core/ and core-delphi/

`core/` is a copy of 20 core units of TyControls (the style engine) at the commit in `core/BASELINE`
(591575de), edited only so that both compilers compile them; `core-delphi/` holds the Delphi side of the
unit and the include that exist twice (the Lazarus side is `core/lazarus/`, which no dcc call sees). The
chart's units under `source/` use them under Delphi. How the copy is kept honest, and what still differs
from FPC, is in `core/README.md`. Lazarus never sees any of it: the chart builds against TyControls
itself.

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

What a Delphi build does otherwise than a Lazarus build, as far as phase 1 can compare them (the units of
`source/` that need no LCL, the core copy, the FCL stand-ins, and the neutral test set). Each item says
what differs and by how much, what it affects, and what pins it: a pinned line of an expected file
(`tests/expected/`), a check of the values program (`tyadvchart_values.dpr`), a test, a rule of
`TAdvChartDelphiSyntaxTest`, or nothing yet. A transcript line that starts with `~ ` is informational
(the section tests/ below); "fcl lines" are the lines pinned in both `expected/fcl.dcc32.txt` and
`fcl.dcc64.txt`.

- JSON object member names are not cut at 255 bytes. FPC keeps them as `ShortString`s: a longer name is
  cut, and two names that differ only after byte 255 are a duplicate, which raises. It affects only a
  member name longer than 255 bytes. Pinned: the values program (`CheckJsonLongKeys`) and fcl cases
  `json 12` and `json 13`.
- Each `\uXXXX` escape is one UTF-16 code unit, appended as it is: a valid surrogate pair stays a pair, an
  unpaired surrogate is kept, `\u0000` is kept as `#0`. FPC 3.2.2 damages a valid pair that follows an odd
  number of escapes, drops unpaired surrogates and drops `\u0000`. It affects JSON text with those
  escapes. Pinned: the values program (`CheckJsonEscapes`) and fcl cases `jsonstr 14` to `jsonstr 20`.
- `JSONStringToString` drops the character after an unknown escape, as FPC's drops an ASCII one
  (`a\qb` gives `ab`); a non-ASCII character goes as a whole, where FPC's drops only its first UTF-8
  byte and leaves the rest as invalid bytes. It affects only a string with an unknown escape before a
  non-ASCII character. Pinned: fcl cases `jsonstr 33` and `jsonstr 34`.
- The options `joUTF8` and `UseUTF8` change nothing: the ports' strings are UTF-16 whatever they say. It
  affects only code that reads the strings as UTF-8 bytes, which Delphi's strings are not. The
  transcript's cases read with `joUTF8` give FPC's text (compared lines).
- Bytes read from a stream are decoded as UTF-8, and an invalid sequence becomes U+FFFD; nothing raises.
  FPC keeps the raw bytes in its string. It affects a JSON stream that is not valid UTF-8. Pinned: the
  values program (`CheckJsonInvalidBytes`) and fcl case `jsonstr 31`.
- `DumpJSON` writes UTF-8, as FPC's does; an unpaired surrogate the port kept comes out as the encoder's
  replacement character (`EF BF BD`), while `AsJSON` keeps the unit. It affects only a string that holds
  an unpaired surrogate. Pinned: the transcript's `DumpJSON` lines (compared) and the values program
  (`EF BF BD` for a lone `$D83D`).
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
  separators, and setting `AsFloat` writes the locale's decimal separator, as FPC's do. Two differences
  are left, both where a text is read as a Boolean (`AsBoolean`, and setting a `TJSONBoolean`'s
  `AsString`): a text read as a NaN (`Nan`) is the `StrToBool('NaN')` case under Numbers below; and the
  port reads only FPC's default words, `True` and `False` in any case, and ignores an application's
  `TrueBoolStrs` and `FalseBoolStrs`, which FPC's `StrToBool` reads (the port used to call Delphi's
  `StrToBool`, which reads Delphi's arrays). Nothing pins the second.
- Two quirks of FPC's lists on the JSON array side are not copied: setting `TJSONArray.Items[i]` to the
  object already there frees it in FPC; `Move(i, i)` with `i` out of range raises in FPC. It affects
  only code that does either. Nothing pins them.
- Deliberate limits, where FPC has none, each raising the unit's own exception instead of overflowing the
  stack (the readers and the destructors recurse per level, and a Delphi program's default stack
  overflows at depths FPC survives): JSON arrays and objects nest at most 1000 levels (`EJSONParser`);
  XML elements at most 4096 levels and XML entity references at most 64 levels (`EXMLReadError`). It
  affects only text nested deeper than that. Pinned: the values program (`CheckJsonHostile`,
  `CheckXmlLimits`, `CheckXmlEntities`).
- The four JSON ports are compiled without range and overflow checks (`{$R-}{$Q-}`), as FPC builds its
  fcl-json, whatever the project sets: with them on, `TJSONInt64Number` of 2^40 gives `AsInteger` 0 as
  in FPC, not `ERangeError`. It affects a program built with range or overflow checks on. The values
  program checks the value (`CheckJsonHostile`); the switch itself is checked only when that program is
  built with `-$R+ -$Q+`, which the probe does not do (it builds it with dcc's defaults, both checks off).
- `XMLRead` implements only the option set the chart uses (PreserveWhitespace and ExpandEntities on,
  Namespaces and Validate off) and raises `EXMLReadError` for any other. It also raises, where FPC reads
  on, for an XML 1.1 declaration; in an internal subset, for parameter entities, external entity
  declarations and ELEMENT, ATTLIST and NOTATION declarations (only internal general entity declarations,
  comments and processing instructions are read); and beyond the limits above. FPC applies the defaults
  of an internal-subset `<!ATTLIST>` (measured: `<!ATTLIST svg id CDATA "dflt">` gives the root
  `id="dflt"`); the stand-in rejects such a declaration, a known candidate for later. Its name-character
  tables follow XML 1.0 (fifth edition) and may differ from FPC's for some names outside ASCII. Its
  error messages are its own. It affects an SVG map (`Geo`, `GeoSvg`) or other XML text that uses one of
  those constructs: Lazarus reads it, Delphi raises `EXMLReadError`. Pinned: the values program
  (`CheckXmlLimits`: ELEMENT, ATTLIST, a parameter entity declared and referred to, `version="1.1"`, the
  nesting limit; `CheckSvgBytes`: `Namespaces` on); the transcript's invalid inputs give the same
  exception class as FPC (compared lines). Nothing pins the refusal of external entity and NOTATION
  declarations or of the other options, the name tables, or the messages (the transcript prints only the
  exception's class).
- `TTyHashList` (`source/tyControls.AdvanceChart.HashList.pas`, FPC's `TFPHashList` under FPC) is keyed
  by `string` under Delphi, so its names are not cut at 255 bytes. It affects only a name longer than
  255 bytes. Pinned: the values program (`CheckHashList`: a 300-character name is found, and one that
  differs only in its last character is not).

### Numbers

In what has been compared between dcc64 and Lazarus's Win64 build, the numbers come out the same, bit
for bit, but for the items below. Compared are the number transcript (Single arithmetic, JsMath,
NumberText's conversions), the numbers of the fcl transcript (the JSON ports) and of the core
transcript, and, measured once, the RTL routines `source/` calls. The chart as a whole does not run
under Delphi yet, so its results have not been compared end to end. Each item says how much differs,
what it affects and what pins it.

- Single precision and the RTL's mathematical functions: in the code of `source/` nothing differs any
  more on Win64, but for JsMath's fallback past 2^19 pi/2 (the item on RTL routines, below), and three
  things keep it so. FPC gives an untyped float constant at least double precision (`{$MINFPCONSTPREC 64}`
  in the chart's include; the core copy does not take it, the switch would change five places of its
  `Css.Values`, and every built-in theme's tokens read the same under both compilers). Where a call
  mixes an integer and a Double (`Min(1, x)`), FPC picks the Single overload, so `source/` passes two
  Doubles there (47 lines), and `scripts/fpc-single-census.py` lists every routine of the neutral units
  whose FPC assembler computes in single precision against `scripts/fpc-single-census.txt`; dcc64 picked
  the Single `Power` for integer arguments (three places, now `TyJsPow`). The RTL's trigonometric,
  logarithmic and power functions are JsMath's `TyJs*` everywhere in `source/` (235 places;
  `TAdvChartDelphiSyntaxTest` refuses a direct call), and JsMath gives FPC's bits under dcc64. Pinned:
  the `single` and `jsmath` sections of the number transcript (compared lines under dcc64), the census
  and the syntax test.
- dcc32 (Win32) is not a target. The x87 keeps intermediate results in 80 bits: six of the fourteen
  classes of Single expressions in the number transcript differ from FPC, and so do all ten JsMath
  functions (`TyJs*`) in their digests of 120,000 inputs each (one of the 30 sampled results shows it).
  Its `Extended` is the 80-bit type, so NumberText's ffGeneral precision clamp is 17 there, as FPC's
  is on i386 (the item on `Extended` below): `TyFloatToStrG(x, 17, 0)` and `%g` give 17 digits where
  Lazarus for Win64 gives 15. It also evaluates a float expression written inline in `Extended`
  (`2 * Pi`, `x * 0.1`; `Pi` is written 346 times in the code of `source/`), so a comparison close to a
  boundary can come out otherwise than on Win64. Measured with the chart's include on 100,000 Doubles:
  `x * 0.1` written inline gives another Double than `x * Double(0.1)` for 33,715 of them, and a Double
  2 * Pi is less than `2 * Pi` written inline; FPC for i386-win32 gives the same (33,715, and less),
  dcc64 and FPC for Win64 give 0 and equal. The neutral units compile there (`--all`), and the probe's
  programs and the neutral test set run under it (The tests, below). Pinned: the 17 `single` and
  `jsmath` lines and the 52 `g17` and `g%` lines of `expected/num.dcc32.txt`; for inline expressions,
  only what the tests find (the x87 failures of `expected/tests.dcc32.txt`).
- The square root of an expression FPC types as Single, stored in a Double: FPC takes it in single
  precision, dcc64 in double, so the results differ (the transcript's `d:=Sqrt(a*a)`, 200,000 inputs).
  No unit of `source/` or of the core copy takes such a square root (counted in FPC's assembler and in
  the sources); new code must not either. Pinned: case `single 11` of `expected/num.dcc64.txt`.
- Untyped float constants. Under the `{$EXCESSPRECISION OFF}` of the chart's include, dcc64 gives an
  untyped constant declared with some short float literals (`const C = 0.1`; 0.05, 0.3 and 0.8 too, not
  0.123456 or 1e-4) only single precision, so that `x * C` multiplies a Double by 0.100000001490116.
  dcc32 keeps every untyped float constant `Extended`, a literal or an expression (`C = 0.1`,
  `C = Pi / 180`, `C = Pi * 2`): the x87 computes and compares with its 64-bit mantissa, so a product
  rounds once at the store, for some inputs a unit in the last place off the Double one, and a Double
  2 * Pi is less than the constant (Pie's layout took its second pass for every whole turn, and an
  all-zero pie and a rose 'area' pie came out wrong: `TAdvChartPieTest`'s
  `TestAllZeroesStillShowOrDoNot` and `TestRoseTypeAreaEqualisesTheAnglesAndRadiusDoesNot` under dcc32).
  FPC does the same where its best real type is the x87's 80-bit `Extended`: `{$MINFPCONSTPREC 64}`
  raises a constant to Double and no further, so a literal no Double holds exactly, or an expression of
  `Pi`, stays `Extended`. Measured with FPC 3.2.2 for i386-win32: an untyped `C = 0.1` is 10 bytes and
  gives dcc32's bits, and before the rewrite below the same 44 constants of `source/` as under dcc32
  held a value no Double holds, with dcc32's products. x86_64-linux and x86_64-darwin: FPC's
  assembler shows the same 10-byte constants used through the x87 (not run). Only where FPC's best real
  type is Double (Win64) does it make all of these Doubles. A constant written `Double(0.1)` or
  `Double(Pi / 180)`, or a typed one, is a Double under every compiler and on every target. Which
  literals dcc64 shortens follows no rule, so every untyped constant of `source/` and of the neutral
  test set whose value has a float literal, a `/` or `Pi`, or names such a constant, is written
  `Double(...)` as a whole (113 of them, 82 in `source/`; `TAdvChartDelphiSyntaxTest.TestUntypedFloatConstants` keeps it so). Before
  that, measured on the constants of `source/` by FPC for Win64, dcc32 and dcc64 (the core copy has no
  untyped float constant, at TyControls 126d20a2 and again at 591575de), 12 were Single under dcc64,
  which failed three tests, and 44 held a value no Double holds under dcc32, whose untyped float
  constants are all `Extended` (32 with a float literal and the 12 `Pi / 180`, `2 * Pi` and `Pi * 2`).
  On Lazarus for Win64 the rewrite changed no code (FPC's assembler, unit by unit). On FPC's 80-bit
  targets it changes results: those 44 constants are Doubles there now, as on Win64, whose results the
  tests' oracles pin; Pie no longer takes its second pass for a whole turn there (an all-zero pie and a
  rose 'area' pie, measured with FPC for i386 on a copy of that path). The rule also reaches a
  constant that names another (`C = cOther * 3` is `Extended` under dcc32 even when `cOther` is
  `Double(...)`, so it is written `Double(cOther * 3)`; there is none) and reads the core copy as well;
  it does not reach a float expression written inline (the dcc32 item above). Pinned:
  the `const` section of the number transcript, whose compared lines multiply four Doubles by
  `Double(0.1)` and by a typed 0.1, and whose informational `cShort` lines multiply them by an untyped
  0.1: cases `const 1` to `const 4` of `expected/num.dcc64.txt` (single precision) and `const 1` and
  `const 3` of `expected/num.dcc32.txt` (`Extended`). The probe builds the number transcript with one FPC,
  Lazarus's for Win64 unless `--fpc` names another, and `expected/num.txt` is that build's output, so
  no FPC target with an 80-bit `Extended` is compared.
- Floating-point exceptions. FPC starts a program with invalid operation, division by zero and
  overflow unmasked; Delphi 13 masks all six. The chart leaves the process's mask to the application
  and relies on no exception being raised: where JavaScript gives Inf or NaN, it masks all six around
  the arithmetic and gives the mask back with the sticky flags cleared, and nothing in it catches a
  floating-point exception class. An operation it does not wrap raises `EOverflow`, `EZeroDivide` or
  `EInvalidOp` under FPC and gives Inf or NaN under Delphi, which goes on with it. With all six masked,
  the whole Lazarus test suite passes as it does unmasked. Pinned: the test program's
  `TY_FP_MASK_ALL=1` run, which masks them as Delphi does (`CONTRIBUTING.md` asks for both runs after
  changing such code).
- RTL routines at a NaN, a signed zero or an infinity. Measured with FPC 3.2.2 and dcc64, every
  exception masked under both, on the RTL routines `source/` calls: `Min` and `Max` of two Doubles with
  a NaN first argument (FPC returns the second argument, dcc64 the NaN) and with zeros of both signs
  (FPC returns the second argument; dcc64's `Min` returns -0 and its `Max` +0); `MinValue` and
  `MaxValue` with a NaN after the first element (FPC skips it, dcc64 returns it) and with zeros of both
  signs (FPC keeps the first; dcc64's `MinValue` gives -0 and its `MaxValue` +0); `Hypot` with a NaN
  first argument and a second that is not one (FPC gives the second's absolute value, dcc64 NaN); `Sign`
  of a NaN (FPC 0, dcc64 -1 or 1 by its sign bit); `Frac` of a NaN or an infinity (FPC NaN, dcc64 +0);
  and `Ldexp` beyond the exponent range: FPC multiplies by `IntPower(2, P)`, which is infinite from P =
  1024 and 0 below P = -1074, so it gives an infinity, a zero, or NaN (a zero times an infinity) where
  dcc64 scales exactly (`Ldexp(1.5, -1075)`: FPC +0, dcc64 the smallest subnormal; `Ldexp(0.5, 1024)`:
  FPC +Inf, dcc64 2^1023). `source/` calls `Min` and `Max` at 1,081 places (integer and Double ones
  together), `Frac` at 67, `MinValue` and `MaxValue` at 6 each, `Sign` at 4, `Hypot` at 2 and `Ldexp`
  once. That call cannot meet the `Ldexp` difference: it is in
  `source/tyControls.AdvanceChart.Scale.pas`'s `WideDivToDouble`, which only `TyJsToFixed` reaches, with
  a numerator of at least 2^53 (a smaller one takes a single division instead) and a denominator of 10^p
  for p at most 20, of a number below 2^53; so the quotient it scales lies between 2^53 / 10^20 (about
  9e-5) and 2^53, the power of two it scales by between 2^-66 and 1, and FPC and dcc64 give the same,
  exact result. JsMath also falls back on the RTL's `Sin`, `Cos` and `Tan` past 2^19 pi/2 (about 823,550
  radians, further than a chart turns anything), and there FPC and dcc64 differ: for a quarter of 20,000
  random sines and cosines between 2^20 and 2^60, and for every tangent. The other RTL routines
  `source/` calls (`Abs`, `Sqrt`, `Sqr`, `Int`, `Trunc`, `Round`, `Floor`, `Ceil`, FPC's `Floor64` and
  `Ceil64` against the Delphi branch of `TyFloor64` and `TyCeil64`, `IsNan`, `IsInfinite`, `DegToRad`,
  `RadToDeg`, `SameValue`, `IfThen` and `Pi`) gave the same bits on NaNs, signed zeros, infinities and
  20,000 random arguments each. Nothing pins any of this yet; whether the chart should get neutral
  versions of these routines is the user's decision.
- The core copy's own conversions stay Delphi's RTL, since the copy takes only neutral edits: ten
  sites, the float reads in `tyControls.Css.Values` (one) and `tyControls.StyleModel` (two),
  `StrToInt` and `StrToIntDef` in `tyControls.StyleModel` (five), and a `FloatToStr` and a `Format` in
  `tyControls.Types`. Every built-in theme's tokens read the same under both compilers; a theme that
  writes a number with more than 15 significant digits, or an integer in a shape only FPC reads
  (`%101`, `&17`), may read differently under Delphi, and the message of a failed float conversion
  differs (`core/README.md` lists it with the other exception texts). Pinned: the core transcript,
  case `values 23` of `expected/core.dcc32.txt` and `core.dcc64.txt` for the message. The copy's other
  differences (the lexer's columns and tokens after non-ASCII text, exception texts, bytes that are not
  UTF-8, `\u` escapes in `theme.json`) are in `core/README.md`, pinned by the other 42 lines of each.
- `TyChartNumToStr` (`source/tyControls.AdvanceChart.Handlers.pas`) formats with the RTL's
  `FormatFloat`, the one RTL conversion left in `source/` (FPC's `FormatFloat` would be about 540 more
  lines to port). The chart no longer calls it; an application that does may get another last digit
  under Delphi for some values (not measured). Nothing pins its digits; `TAdvChartDelphiSyntaxTest`
  lets this one call through by name.
- `StrToBool('NaN')`: NumberText's `TyTextToBool` compares the NaN it reads with 0, as FPC's
  `TryStrToBool` does, which raises `EInvalidOp` under FPC, where invalid operations trap, and gives
  True under Delphi (and under FPC in an application that masks them). It affects a text read as a
  Boolean that reads as a NaN (`NaN`, `nan`, `-NaN`, ...), such as a JSON string's `AsBoolean`.
  Pinned: case `int 141` of `expected/num.dcc32.txt` and `num.dcc64.txt`.
- FPC's own errors, on both sides. NumberText copies FPC 3.2.2's conversions, which are not correctly
  rounded (Grisu1 without a fallback), so Lazarus and Delphi now share their errors: measured before
  the port, FPC's `Str` gets the 17th digit one off for 246 of 202,828 doubles (all of them still read
  back), and its `Val` reads 18,794 of 200,089 texts one unit in the last place off, 18,724 of them
  texts built to lie near a halfway point, 58 of 100,000 random ones and 4 of 30,000 short ones. A fix
  has to change both sides together. Pinned: the `text` and `int` sections of the number transcript
  (compared lines) and the Lazarus tests of NumberText against FPC's RTL.
- FPC targets where `ValReal` is `Extended`: i386, on any system, and x86_64 but Windows (Linux, macOS
  on Intel, the BSDs), where `Extended` is the x87's 80-bit type and FPC's RTL reads and writes numbers
  through it. NumberText follows FPC's x86_64-win64 conversions, where `ValReal` is Double. The number
  of digits follows the target: FPC clamps an ffGeneral precision of -1, or of more than the clamp, to
  17 digits where `Extended` is the 80-bit type and to 15 where it is Double, and `TyFloatToStrG` clamps
  it the same way (by `SizeOf(Extended) > SizeOf(Double)`, which under Delphi holds for Win32, Linux64
  and macOS on Intel), so the chart's four `FloatToStrF(x, ffGeneral, 17, 0)` texts (a state's dash
  lengths, a box's percentage, the tooltip's key) and its `%g` (the data zoom's key) keep 15 significant
  digits on Win64 and 17 on those targets, as FPC gives them there. What differs there is the digits and
  values themselves: the chart's `Str`, `Val`, `TryStrToFloat` and integer reads give the Win64 results
  on every Lazarus platform, and those are not always the target's own. A 32-bit FPC also refuses a
  decimal above `High(Integer)` (unsigned: `High(Cardinal)`) read into a 32-bit integer, where the port
  wraps the value around, as a 64-bit FPC does. Measured once with FPC 3.2.2 for i386-win32 on the
  corpus and the doubles of `tests/test.advchart.numbertext.pas`: the port gives the x86_64 results
  there too (but for the out variable of `TyTextToBool` on a text read as a NaN: the x87 reports the
  `EInvalidOp` only after True is stored), and the i386 RTL differs in `Str` for 251 of 202,892 doubles
  (248 one off in the 17th digit, one whose 17 digits the port rounds up to the next power of ten,
  `1.0000000000000000E-090` against `9.9999999999999999E-091`, and two signalling NaNs it will not
  load); in `FloatToStrF(x, ffGeneral, 17, 0)` for the same 251 (249 within one unit of the 17th digit
  and the two NaNs) and in `%g`, which goes through `Extended` there, for 553 (551 within one unit of
  the 17th digit and the two NaNs), where 171,684 of each differed while the port clamped to 15 there
  too; in `Val` and `TryStrToFloat` for 4,292 of 50,165 texts (2,303 beyond the Double's range, for
  which the i386 `Val` raises `EOverflow` and `TryStrToFloat` returns False where a 64-bit FPC gives an
  infinity; 1,989 one unit in the last place off, nearly all of them texts of more than 17 digits); in
  `FloatToStr` only for those two NaNs; and in the readers of 32-bit integers for the decimals beyond
  their range (2,607 texts for `StrToInt`; `Val` into an Integer also reports another position for 5,927
  texts both refuse). The readers of 64-bit integers agree but for one text, a lone tab, where FPC reads
  a byte past the end of the text (NumberText's header describes it). So in one process there the chart
  and FPC's own readers can take a text differently: the chart's JSON reader reads a float token with
  `TyValFloat` (`source/tyControls.AdvanceChart.Option.pas`, line 1289) and FPC's fpjson (`GetJSON`)
  with the target's `Val`, so a literal beyond the Double's range is an infinity to the chart and an
  `EOverflow` from `GetJSON`, and a long literal can start one unit in the last place apart, as 1,989 of
  the corpus's texts do (the chart then gives every float token the value JavaScript's `Number()` gives
  it, `TyJsonTokenNumber`, on every target, which fpjson does not). x86_64 Linux was not measured.
  Nothing pins this.

### The tests

What differs when the neutral test set (the section tests/ below says what it is) runs under Delphi,
and what its runs give.

- The stand-in of fpcunit (`delphi/tests/fpcunit/`) has FPC 3.2.2's overloads, so a call takes the
  overload it takes under FPC, but where the compiler decides otherwise (counted when the set was
  made). An `AssertEquals` of two Doubles without a delta takes the `Currency` overload under both
  compilers (83 calls), so those compare to four decimals on both sides alike; the stand-in keeps that
  overload on purpose. A `UInt64` argument takes the `Int64` overload under dcc64 where FPC takes the
  `QWord` one (51 calls): equal or not alike, but a failure message prints a value above `High(Int64)`
  as a negative number. `Length` gives an `Integer` under Delphi and a `SizeInt` under FPC (Int64 on
  x86_64), so about 16 calls take the `Integer` overload instead of the `Int64` one, which changes
  nothing. The failure messages and the report are FPC's (the self-test compares them line by line);
  a Double in a message is FPC's `FloatToStr`, through `tyControls.NumberText`. Pinned: the stand-in's
  self-test (`--tests`), whose two Doubles without a delta take the `Currency` overload under FPC, dcc32
  and dcc64 alike; the `UInt64` and `Length` cases are not (the self-test's `UInt64` stays below 2^63).
- Delphi's `TStrings.LoadFromFile` and `LoadFromStream` decode the ANSI code page unless they are
  given an encoding, where FPC's string takes the file's bytes: a UTF-8 fixture loses its characters.
  The set reads files through `tests/support/test.support.rtl.pas` (`TyTestLoadLines`, `TyTestReadText`,
  `TyTestReadBytes`), and `TAdvChartDelphiSyntaxTest` keeps the two calls out of the rest of the set. A
  file's bytes go into a `RawByteString`, never a `string` (a UTF-16 string would hold them two to a
  character); a test double that counts characters walks the text with NativeStr's helpers
  (`TyCodePointAt`), and UTF-8 bytes are counted with `TyTestUtf8Len`; a path given to
  `ExtractFilePath` uses `PathDelim`, since Delphi's does not split at `/`. Pinned: the syntax test for
  the two calls; the other three are `CONTRIBUTING.md`'s rules, which nothing checks but the Delphi run
  (`--tests`), where a test that breaks one fails.
- Malformed UTF-8 exists only in FPC's string. Four tests feed it to FPC's branch of NativeStr and give
  Delphi's branch unpaired surrogates instead, with each compiler's own expectations: NativeStr's
  `TestFirstCharLen`, `TestCodePointAt` and `TestCharStartAt` (lengths and positions count bytes under
  FPC and UTF-16 units under Delphi, the values `tyadvchart_values.dpr` checks) and RawValue's
  `TestJsTrimByCodePoint`. Pinned: those four tests, under each compiler.
- Delphi keeps a routine's temporary strings until the routine returns. A test that measures the heap
  around code that builds strings puts that code in a routine of its own
  (`TAdvChartDataTest.TestRepeatedRefillDoesNotGrowTheHeap`); `TyTestHeapUsed` sums FastMM's allocated
  blocks under Delphi and is FPC's `GetFPCHeapStatus.CurrHeapUsed` under FPC. Pinned: that test, under
  FPC, dcc32 and dcc64.
- Fourteen tests are about FPC's own run-time library and ignore themselves under Delphi, saying why:
  NumberText's 13 comparisons with FPC's conversions, and JsMath's `TestTheRunTimeLibraryIsNot`.
  Pinned: their `ignored` lines in `expected/tests.dcc64.txt` and `tests.dcc32.txt`.
- dcc64, as Delphi starts a program and with `TY_FP_MASK_FPC=1` alike: 924 tests run, 14 ignored, none
  fails. (Three failed while the chart's untyped float constants were not yet written `Double(...)`:
  `TAdvChartBarLayoutTest.TestTheDerivedBandHandlesTheDegenerateCases` and two of
  `TAdvChartStyleTest`'s; the item on untyped float constants under Numbers.) Pinned:
  `expected/tests.dcc64.txt`, which lists the 14 and nothing else; `--tests` requires both runs to give
  it.
- dcc32: 924 tests run, 14 ignored, 32 fail on the x87, whose 80-bit intermediate results miss the
  Win64 oracles: AnimEngine 5, AxisNames 4, BoxMerge 1, GridBounds 3, IntervalScale 1, JsMath 8,
  LabelThinning 3, Morph 5, Pie 1 and Stack 1. They are pinned as a class, not analysed line by line:
  where a test counts the cases or items that differ, a flipped comparison (a label shown or hidden,
  say) may be among them, not only last bits. Pie's `TestAWholeTurnComesOutExact` is analysed: it gets
  the same bits as dcc64 (`401921FB54442D18`), but compares them with `2 * Pi` written in the test,
  which dcc32 evaluates as an `Extended` constant. Pie's seat loop, which
  stopped on `currentSum + 1 = currentSum`, used to run on past 2^53 there (the x87 compared the sum in
  80 bits) and hung the suite; it now compares the sum as the Double it is stored as, which changes
  nothing on x86-64. FPC for i386 computes there as dcc32 does: the Lazarus test program built for
  i386-win32 (fpcupdeluxe's Lazarus 4.8, measured once) runs the whole Pie suite without a hang, passes
  the all-zero and rose 'area' tests and fails `TestAWholeTurnComesOutExact` as dcc32 does. Pinned:
  `expected/tests.dcc32.txt` and `expected/tests.dcc64.txt`, each line with its reason.

## tests/

- `compile-only/`: two placeholders, `Graphics` and `tyControls.Painter`, that stand for the LCL's
  `Graphics` and TyControls' painter so that the chart's measuring unit compiles. They are on dcc's paths
  in every mode of `scripts/delphi-probe.py` (its `DCC_PATH`). `--all` compiles the units that use them,
  and `--tests` links them into `tyadvchart_dtests` (the set's `test.advchart.parsevalue` uses
  `tyControls.AdvanceChart.Funnel`, which uses `tyControls.AdvanceChart.Measure`), though no test reaches
  them: only the control creates the measurer that draws through them. They compile, but are wrong at
  run time.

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
  lines but for `g17` and `g%` (the precisions 17 and -1, which is Format's `%g`), which are
  informational because NumberText clamps that precision as FPC does on the target: dcc64 prints every
  line as FPC does, and dcc32, whose `Extended` is the 80-bit type, prints those two with 17 digits (52
  lines, pinned). The `int` section runs the same unit's readers of integers and Booleans (FPC's `Val`
  for integers, its `StrToInt` family and `TryStrToBool`) on the same texts; dcc32 and dcc64 print
  every line as FPC does but one, pinned for both: the texts `TyTextToBool` reads as a NaN, which raise
  `EInvalidOp` under FPC and give True under Delphi. The `const` section multiplies four Doubles by 0.1
  as an untyped constant, as `Double(0.1)` and as a typed constant; the untyped one's lines are
  informational, and dcc64 prints all four of them differently, dcc32 two (Known differences, Numbers).
- `tyadvchart_core.dpr` with `core-fixtures/`: the transcript of the core copy, the same way: FPC builds it
  against TyControls as it is and with the copy laid over it (`scripts/core-copy-check.py run` does both,
  requires the same output, and writes `expected/core.txt`), dcc32 and dcc64 build it with `--core`, and
  the lines they print differently are pinned in `expected/core.dcc32.txt` and `core.dcc64.txt`.
- The neutral test set: the units of `tests/` and `tests/support/` that include
  `tests/tyadvchart.tests.inc` (54: 53 units of tests and `test.support.rtl`; 924 tests in 53 suites).
  They keep `source/`'s syntax (`CONTRIBUTING.md`), run under Lazarus as before and under Delphi here.
  To add a unit to the set, write it in that syntax and start it with `{$I tyadvchart.tests.inc}`
  (`{$I ../tyadvchart.tests.inc}` under `tests/support/`), add it to `tests/tyadvchart_tests.lpr` and to
  the uses clause of `tyadvchart_dtests.dpr` in the same order (the syntax test checks), then run
  `--tests --write-expected` and give a reason for every new pinned line.
- `fpcunit/`: a stand-in of FPC 3.2.2's fpcunit for Delphi, so that the set compiles as it is:
  `fpcunit`, `testregistry` and `testutils` under FPC's names, and `tyconsolerunner`, the console
  runner, with the Lazarus runner's options (`--list`, `--suite=NAME`, `--all`, `--format=plain`) and
  FPC's plain report. Each file's header says which FPC file it follows and what it leaves out. Only
  `--tests` puts the folder on dcc's paths; Lazarus never sees it.
- `tyadvchart_dtests.dpr`: the runner of the set under Delphi, its uses clause the set's units.
  `TY_FP_MASK_FPC=1` unmasks invalid operation, division by zero and overflow as an FPC program starts;
  `TY_RUNNER_TRACE=1` names each test on standard error before it runs.
- `test.fpcunit.selftest.pas` and `tyadvchart_fpcunit.dpr`: the stand-in's self-test, one suite whose
  tests pass, fail, raise and are ignored in every way the set can. Built with FPC it uses FPC's own
  fpcunit and runner, built with dcc the stand-in; `--tests` requires the same output from all three
  for `--list` and `--all --format=plain`, line by line, but for the times and code addresses.
- `expected/tests.txt`: the set's tests as FPC lists them, `Suite.Test` in its order; the Delphi
  runner's `--list` must give the same lines. `expected/tests.dcc64.txt` and `tests.dcc32.txt`: every
  test that does not pass under that compiler, with its outcome (`failure`, `error` or `ignored`) and
  the reason, tab-separated. A suite that hangs fails `--tests` and cannot be pinned: a hang is fixed,
  not pinned.

## Running

From the repository root, on Windows with Delphi's `dcc32`/`dcc64` and FPC 3.2.2 (Lazarus's):

```
python -B scripts/delphi-probe.py --fcl      # the transcript with FPC, dcc32 and dcc64
python -B scripts/delphi-probe.py --num      # the number transcript with FPC, dcc32 and dcc64
python -B scripts/delphi-probe.py --values   # the units that need only the RTL, then the values program
python -B scripts/delphi-probe.py --core     # the core transcript with dcc32 and dcc64
python -B scripts/delphi-probe.py --tests    # the neutral test set and the fpcunit self-test
python -B scripts/delphi-probe.py --all      # every neutral unit of source/ and the core copy
python -B scripts/delphi-probe.py            # the units that need only the RTL
```

`--bin` and `--fpc` point at other installations. After changing the transcript program, regenerate the
expected files with `python -B scripts/delphi-probe.py --fcl --write-expected` (it runs all three
compilers and writes `expected/fcl.txt` and the two pinned files, or nothing when a compared line of
dcc32 or dcc64 differs from FPC's), then review the diff before committing it; `--num --write-expected`
does the same for the number transcript (`expected/num.txt` and its two pinned files). For the core
transcript, `core.txt` comes from `scripts/core-copy-check.py run --write`, and `--core --write-expected`
writes only the two pinned files. `--tests --write-expected` writes `expected/tests.txt` from the Lazarus
runner's `--list` (build `tests/tyadvchart_tests.lpi` first) and the two pinned files from the run: a
line pinned before with the same outcome keeps its reason, a new one gets `TODO`, and `--tests` fails
until every `TODO` is replaced by a reason. `--tests` runs each suite in a process of its own (`--jobs`,
default 8) and counts a suite that runs longer than `--suite-timeout` seconds (default 300) as hung;
the runner programs are copied into `tests/` while they run, as the tests find their files from there.

## Still missing

Phase 1, the language layer, is done: `python -B scripts/delphi-probe.py --all` compiles every unit
under `source/` except the six above (111 units) and every unit of the core copy except
`tyControls.Controller` (19 units), with both compilers (130 on each), and the neutral test set runs
under both (The tests, above). `--all` needs no placeholder folder of its own: the two placeholders in
`tests/compile-only/` are on dcc's paths. What a Delphi build of the chart still lacks:

- The painter (phase 2). `Graphics` and `tyControls.Painter` have no Delphi implementation, only the
  compile-only placeholders, which are wrong at run time: no canvas on Image32, no Windows text, no
  neutral bitmap type, and no pixel tests comparing Delphi's drawing with Lazarus's.
- The controls (phase 3, VCL and FMX together): the base classes, the chart control itself and the
  units that need the LCL or BGRABitmap (the control unit, Render, Images, DirtyRect, ToolboxDlg, KeyNav),
  the "save as image" and data view dialogs, the examples, the design-time packages, and the high-DPI
  checks (phase 0 left the real high-DPI screen unverified).
- The rest of the Delphi acceptance, also phase 3: a performance comparison with Lazarus on the same
  charts, a check that a Delphi build needs no DLL, FMX built with `dccosx64` and `dccosxarm64`, and the
  installation and usage documentation.
- `tyControls.Controller` of the core copy, which needs the painter and the control classes (phase 3).
- The other 252 units of `tests/` and `tests/support/` (249 test units, 3 support units): they need the
  LCL, BGRABitmap or the control (and `test.danglingrefs` is written for FPC's memory manager), are
  `{$mode objfpc}` and run under Lazarus only. A unit joins the neutral set when what blocks it exists
  under Delphi (phases 2 and 3), converted as the section tests/ says.
