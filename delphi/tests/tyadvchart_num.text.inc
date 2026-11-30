{ Section text: tyControls.NumberText, the port of FPC 3.2.2's own conversions between a Double and its
  text, on the inputs of its Lazarus test (tests/test.advchart.numbertext.pas), which compares it there
  with FPC's own run-time library.

  The readers run on every text of the corpus tests/fixtures/numtext-corpus.txt (scripts/numtext-corpus.py
  writes it), read from ../../tests/fixtures: the program runs in delphi/tests. A corpus line's \xHH is the
  character of code HH under both compilers (a byte under FPC, a UTF-16 unit under Delphi), so every reader
  sees the same codes. Per corpus section: TyValFloat ('val': the code and the bits it leaves) and
  TyTextToFloat with the separators ('.', ','), ('.', #0) and (',', '.') ('ttf.,', 'ttf.0' and 'ttf,.': the
  result and the bits it leaves). The out variable holds the bits cTextSentinel before each call.

  The writers run on the doubles of the Lazarus test, the same classes from the same seed, in the same
  order (its BuildDoubles): random bits, subnormals, integers, short decimals, 17-digit decimals, the
  powers of two, the powers of ten and edges; the decimals are read with TyValFloat. Per class: TyStrFloat
  ('str'), TyFloatToStr with '.' and with ',' ('fts.' and 'fts,'), TyFloatToStrG with the precisions 1, 6,
  15 and 17 ('g1', 'g6', 'g15', 'g17'; ADigits 0, which ffGeneral does not use) and with -1 and 3, which
  is Format's %g ('g%').

  One case per routine and class, with compared lines: 'text <routine> <class> <count> <digest>', the
  NumDigestAdd digest of the results (a text as its characters' codes, one byte each, and a 0 byte; a code
  as its 4 bytes, a Boolean as 1 byte, a double as its 8), then its first three inputs and results,
  'text <routine> <class> <k> <input> = <result>': an input text as its corpus line in brackets, a
  double as its bits, a result text in brackets. Compared, not informational: the port is integer arithmetic but for
  k_comp's x * log10(2), which is exact in the x87's precision too, so FPC, dcc32 and dcc64 give the same
  lines (the plan's research, Q14, found the rough port bit-identical on all three). But for 'g17' and
  'g%', which are informational: TyFloatToStrG clamps their precision as FPC does on the target, to 15
  where Extended is Double (FPC for Win64, dcc64) and to 17 where it is the x87's 80-bit type (dcc32,
  as FPC for i386), so dcc32 prints them with 17 digits and they are pinned for it. }

const
  cTextCorpus = '..' + PathDelim + '..' + PathDelim + 'tests' + PathDelim + 'fixtures' + PathDelim +
    'numtext-corpus.txt';
  { what the out variable of a reader holds before the call }
  cTextSentinel = UInt64($4091A2B3C4D5E6F7);
  cTextReaders = 4;
  cTextReaderNames: array[0..cTextReaders - 1] of string = ('val', 'ttf.,', 'ttf.0', 'ttf,.');
  cTextWriters = 8;
  cTextWriterNames: array[0..cTextWriters - 1] of string = (
    'str', 'fts.', 'fts,', 'g1', 'g6', 'g15', 'g17', 'g%');
  { the first writer whose precision TyFloatToStrG clamps (g17; g% after it), so that the lines differ
    between targets }
  cTextFirstClamped = 6;
  cTextClasses = 8;
  cTextClassNames: array[0..cTextClasses - 1] of string = (
    'bits', 'subnormal', 'integer', 'short', 'digits17', 'pow2', 'pow10', 'edge');
  cTextSign = UInt64($8000000000000000);
  cTextMantissa = UInt64($000FFFFFFFFFFFFF);

type
  TTextStrings = array of string;
  TTextInts = array of Integer;
  TTextDoubles = array of Double;

var
  GTextLines: TTextStrings;      // a text's corpus line, as written
  GTexts: TTextStrings;          // the text it stands for
  GTextSection: TTextInts;       // its section: an index into GTextSections
  GTextSections: TTextStrings;
  GTextCount, GTextSectionCount: Integer;
  GTextDoubles: TTextDoubles;
  GTextDoubleCount: Integer;
  GTextClassStart: array[0..cTextClasses] of Integer;

function TextHex(const AValue: Double): string;
var
  bits: UInt64;
begin
  Move(AValue, bits, SizeOf(bits));
  Result := NumHex(bits);
end;

function TextDouble(ABits: UInt64): Double;
begin
  Move(ABits, Result, SizeOf(Result));
end;

function TextHexDigit(C: Char): Integer;
begin
  if (C >= '0') and (C <= '9') then
    Result := Ord(C) - Ord('0')
  else if (C >= 'A') and (C <= 'F') then
    Result := Ord(C) - Ord('A') + 10
  else
    Result := -1;
end;

{ A corpus line as the text it stands for: every \xHH the character of code HH. }
function TextDecode(const ALine: string): string;
var
  i, n, hi, lo: Integer;
begin
  Result := '';
  i := 1;
  n := Length(ALine);
  while i <= n do
    if ALine[i] = '\' then
    begin
      if i + 3 > n then
        raise Exception.Create('corpus: a backslash that does not start \xHH: ' + ALine);
      hi := TextHexDigit(ALine[i + 2]);
      lo := TextHexDigit(ALine[i + 3]);
      if (ALine[i + 1] <> 'x') or (hi < 0) or (lo < 0) then
        raise Exception.Create('corpus: not \xHH: ' + ALine);
      Result := Result + Chr(hi * 16 + lo);
      Inc(i, 4);
    end
    else
    begin
      Result := Result + ALine[i];
      Inc(i);
    end;
end;

procedure TextLoadCorpus;
var
  f: TextFile;
  s: string;
begin
  GTextCount := 0;
  GTextSectionCount := 0;
  AssignFile(f, cTextCorpus);
  Reset(f);
  try
    while not Eof(f) do
    begin
      ReadLn(f, s);
      if (s <> '') and (s[1] = '#') then
      begin
        if GTextSectionCount = Length(GTextSections) then
          SetLength(GTextSections, GTextSectionCount * 2 + 16);
        GTextSections[GTextSectionCount] := Copy(s, 2, MaxInt);
        Inc(GTextSectionCount);
        Continue;
      end;
      if GTextSectionCount = 0 then
        raise Exception.Create('corpus: a text before the first section name');
      if GTextCount = Length(GTexts) then
      begin
        SetLength(GTexts, GTextCount * 2 + 1024);
        SetLength(GTextLines, GTextCount * 2 + 1024);
        SetLength(GTextSection, GTextCount * 2 + 1024);
      end;
      GTextLines[GTextCount] := s;
      GTexts[GTextCount] := TextDecode(s);
      GTextSection[GTextCount] := GTextSectionCount - 1;
      Inc(GTextCount);
    end;
  finally
    CloseFile(f);
  end;
end;

procedure TextAddDouble(const AValue: Double);
begin
  if GTextDoubleCount = Length(GTextDoubles) then
    SetLength(GTextDoubles, GTextDoubleCount * 2 + 1024);
  GTextDoubles[GTextDoubleCount] := AValue;
  Inc(GTextDoubleCount);
end;

function TextRead(const AText: string): Double;
begin
  if TyValFloat(AText, Result) <> 0 then
    raise Exception.Create('the doubles: TyValFloat does not read ' + AText);
end;

{ tests/test.advchart.numbertext.pas's BuildDoubles, step for step }
procedure TextBuildDoubles;
const
  cEdges: array[0..25] of UInt64 = (
    UInt64($3EB0C6F7A0B5ED8D), UInt64($3EE4F8B588E368F1), UInt64($3F1A36E2EB1C432D),
    UInt64($3FF0000000000000), UInt64($42D6BCC41E900000), UInt64($430C6BF526340000),
    UInt64($4341C37937E08000), UInt64($4376345785D8A000), UInt64($3FE0000000000000),
    UInt64($3FA999999999999A), UInt64($4023000000000000), UInt64($4058E00000000000),
    UInt64($430C6BF52633FFFC), UInt64($444B1AE4D6E2EF50), UInt64($4480F0CF064DD592),
    UInt64($44B52D02C7E14AF6), UInt64($3FB999999999999A), UInt64($3FD5555555555555),
    UInt64($3FD3333333333334), UInt64($4029000000000000), UInt64($4340000000000000),
    UInt64($43E0000000000000), UInt64($43F0000000000000), UInt64($7FEFFFFFFFFFFFFF),
    UInt64($0010000000000000), UInt64($0000000000000001));
  cNaNs: array[0..5] of UInt64 = (
    UInt64($7FF8000000000000), UInt64($FFF8000000000000), UInt64($7FF0000000000001),
    UInt64($7FF4000000000000), UInt64($FFFFFFFFFFFFFFFF), UInt64($7FFFFFFFFFFFFFFF));
var
  i, d, e, k: Integer;
  bits, m, p: UInt64;
  t: string;
begin
  GTextDoubleCount := 0;
  // bits: random, finite
  GTextClassStart[0] := GTextDoubleCount;
  for i := 1 to 120000 do
  begin
    repeat
      bits := NumNext;
    until (bits shr 52) and $7FF <> $7FF;
    TextAddDouble(TextDouble(bits));
  end;
  // subnormal: any sign
  GTextClassStart[1] := GTextDoubleCount;
  for i := 1 to 20000 do
  begin
    bits := NumNext and UInt64($800FFFFFFFFFFFFF);
    if bits and cTextMantissa = 0 then
      bits := bits or 1;
    TextAddDouble(TextDouble(bits));
  end;
  // integer: 1 to 53 bits, any sign
  GTextClassStart[2] := GTextDoubleCount;
  for i := 1 to 20000 do
  begin
    d := 1 + Integer(NumNext mod 53);
    m := (NumNext and ((UInt64(1) shl d) - 1)) or (UInt64(1) shl (d - 1));
    e := d - 1;
    bits := (UInt64(1023 + e) shl 52) or ((m shl (52 - e)) and cTextMantissa);
    if NumNext and 1 = 1 then
      bits := bits or cTextSign;
    TextAddDouble(TextDouble(bits));
  end;
  // short: 1 to 6 digits, the value's exponent -8 to 9, a fifth negative
  GTextClassStart[3] := GTextDoubleCount;
  for i := 1 to 20000 do
  begin
    d := 1 + Integer(NumNext mod 6);
    p := 1;
    for k := 2 to d do
      p := p * 10;
    m := p + NumNext mod (9 * p);
    e := -8 + Integer(NumNext mod 18);
    t := IntToStr(Int64(m)) + 'e' + IntToStr(e - d + 1);
    if NumNext mod 5 = 0 then
      t := '-' + t;
    TextAddDouble(TextRead(t));
  end;
  // digits17: 17-digit decimals, exponents -30 to 30
  GTextClassStart[4] := GTextDoubleCount;
  for i := 1 to 20000 do
  begin
    m := UInt64(10000000000000000) + NumNext mod UInt64(90000000000000000);
    e := -30 + Integer(NumNext mod 61);
    TextAddDouble(TextRead(IntToStr(Int64(m)) + 'e' + IntToStr(e)));
  end;
  // pow2: every power of two
  GTextClassStart[5] := GTextDoubleCount;
  for e := -1074 to 1023 do
    if e >= -1022 then
      TextAddDouble(TextDouble(UInt64(e + 1023) shl 52))
    else
      TextAddDouble(TextDouble(UInt64(1) shl (e + 1074)));
  // pow10: 1e-323 to 1e308
  GTextClassStart[6] := GTextDoubleCount;
  for e := -323 to 308 do
    TextAddDouble(TextRead('1e' + IntToStr(e)));
  // edge: each value, its two neighbours, and their negatives; six NaNs
  GTextClassStart[7] := GTextDoubleCount;
  for i := 0 to High(cEdges) do
    for k := -1 to 1 do
    begin
      TextAddDouble(TextDouble(UInt64(Int64(cEdges[i]) + k)));
      TextAddDouble(TextDouble(UInt64(Int64(cEdges[i]) + k) or cTextSign));
    end;
  for i := 0 to High(cNaNs) do
    TextAddDouble(TextDouble(cNaNs[i]));
  GTextClassStart[cTextClasses] := GTextDoubleCount;
end;

{ Adds a text's characters to the digest, one byte each, and a 0 byte; the results are ASCII. }
procedure TextDigestText(var ADigest: UInt64; const S: string);
var
  i: Integer;
  b: Byte;
begin
  for i := 1 to Length(S) do
  begin
    if Ord(S[i]) > 127 then
      raise Exception.Create('a result that is not ASCII: ' + S);
    b := Ord(S[i]);
    NumDigestAdd(ADigest, b, 1);
  end;
  b := 0;
  NumDigestAdd(ADigest, b, 1);
end;

{ Reader AReader on text AIndex: adds its outcome to ADigest and returns it as a line shows it. }
function TextReaderOutcome(AReader, AIndex: Integer; var ADigest: UInt64): string;
var
  d: Double;
  code: Integer;
  ok: Boolean;
  b: Byte;
begin
  d := TextDouble(cTextSentinel);
  if AReader = 0 then
  begin
    code := TyValFloat(GTexts[AIndex], d);
    NumDigestAdd(ADigest, code, SizeOf(code));
    Result := IntToStr(code);
  end
  else
  begin
    case AReader of
      1: ok := TyTextToFloat(GTexts[AIndex], d, '.', ',');
      2: ok := TyTextToFloat(GTexts[AIndex], d, '.', #0);
    else
      ok := TyTextToFloat(GTexts[AIndex], d, ',', '.');
    end;
    b := Ord(ok);
    NumDigestAdd(ADigest, b, 1);
    if ok then
      Result := 'True'
    else
      Result := 'False';
  end;
  NumDigestAdd(ADigest, d, SizeOf(d));
  Result := Result + ' ' + TextHex(d);
end;

function TextWriterOutcome(AWriter: Integer; const X: Double): string;
begin
  case AWriter of
    0: Result := TyStrFloat(X);
    1: Result := TyFloatToStr(X, '.');
    2: Result := TyFloatToStr(X, ',');
    3: Result := TyFloatToStrG(X, 1, 0);
    4: Result := TyFloatToStrG(X, 6, 0);
    5: Result := TyFloatToStrG(X, 15, 0);
    6: Result := TyFloatToStrG(X, 17, 0);
  else
    Result := TyFloatToStrG(X, -1, 3);
  end;
end;

procedure SectionText;
var
  r, c, i, n: Integer;
  digest: UInt64;
  outcome: string;
  first: array[1..3] of string;
begin
  BeginSection('text');
  TextLoadCorpus;
  for r := 0 to cTextReaders - 1 do
    for c := 0 to GTextSectionCount - 1 do
    begin
      digest := cNumDigestStart;
      n := 0;
      for i := 0 to GTextCount - 1 do
        if GTextSection[i] = c then
        begin
          outcome := TextReaderOutcome(r, i, digest);
          Inc(n);
          if n <= 3 then
            first[n] := 'text ' + cTextReaderNames[r] + ' ' + GTextSections[c] + ' ' + IntToStr(n) + ' [' +
              GTextLines[i] + '] = ' + outcome;
        end;
      NextCase;
      Line('text ' + cTextReaderNames[r] + ' ' + GTextSections[c] + ' ' + IntToStr(n) + ' ' + NumHex(digest));
      for i := 1 to 3 do
        if i <= n then
          Line(first[i]);
    end;
  TextBuildDoubles;
  for r := 0 to cTextWriters - 1 do
    for c := 0 to cTextClasses - 1 do
    begin
      digest := cNumDigestStart;
      for i := GTextClassStart[c] to GTextClassStart[c + 1] - 1 do
      begin
        outcome := TextWriterOutcome(r, GTextDoubles[i]);
        TextDigestText(digest, outcome);
        if i - GTextClassStart[c] < 3 then
          first[i - GTextClassStart[c] + 1] := 'text ' + cTextWriterNames[r] + ' ' + cTextClassNames[c] + ' ' +
            IntToStr(i - GTextClassStart[c] + 1) + ' ' + TextHex(GTextDoubles[i]) + ' = [' + outcome + ']';
      end;
      NextCase;
      // g17 and g%: the precision clamp follows the target (the header)
      GInfo := r >= cTextFirstClamped;
      Line('text ' + cTextWriterNames[r] + ' ' + cTextClassNames[c] + ' ' +
        IntToStr(GTextClassStart[c + 1] - GTextClassStart[c]) + ' ' + NumHex(digest));
      for i := 1 to 3 do
        Line(first[i]);
    end;
end;
