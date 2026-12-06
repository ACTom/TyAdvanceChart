unit test.advchart.numbertext;
{$I tyadvchart.tests.inc}
{ Tests for tyControls.NumberText, the port of FPC 3.2.2's own conversions between numbers and text.
  The reference answer is FPC's own run-time library (the plan's decision 15): each test calls the RTL
  routine and the unit's on the same input and wants the same text, or the same code, result, bits or
  value, or an exception of the same class with the same message.

  The texts are tests/fixtures/numtext-corpus.txt (scripts/numtext-corpus.py writes it; its docstring
  has the format). The doubles are built from integer bits by the generator of the number transcript
  (delphi/tests/tyadvchart_num.dpr's NumNext, xorshift64* from the same seed) in the classes of
  delphi/tests/tyadvchart_num.text.inc, which builds the same ones in the same order.

  THE COMPARISONS WITH THE RUN-TIME LIBRARY RUN ON ONE TARGET: FPC for x86_64 where Extended is Double,
  which is Win64, the target whose code the unit copies. On the others FPC's library is not the port's
  twin (on i386 and on x86_64 Linux and macOS it reads and writes through the 80-bit Extended, and a
  32-bit CPU reads integers in 32 bits), and the port gives Win64's results there, which differ from it
  as delphi/README.md lists; those tests report themselves ignored there. The generator's test and the
  precision clamp's run everywhere. }
interface
uses
  Classes, SysUtils, StrUtils, fpcunit, testregistry, test.support.rtl, tyControls.NumberText;

type
  TAdvChartNumberTextTest = class(TTestCase)
  private
    function RunsOnTheRtlsTwin: Boolean;
  published
    procedure TestGeneratorIsTheTranscripts;
    procedure TestStrFloatIsFpcStr;
    procedure TestValFloatIsFpcVal;
    procedure TestTextToFloatIsFpcTryStrToFloat;
    procedure TestThousandSeparatorOnlyChangesWhatACommaLeaves;
    procedure TestFloatToStrIsFpcFloatToStr;
    procedure TestFloatToStrGIsFpcFloatToStrF;
    procedure TestFormatGIsFloatToStrG;
    procedure TestFloatToStrF17SitesKeepTheirText;
    procedure TestPrecisionClampFollowsExtended;
    procedure TestValIntsAreFpcVal;
    procedure TestTextToIntsAreFpcTryStrTo;
    procedure TestStrToIntsRaiseAsFpc;
    procedure TestStrToIntDefIsFpc;
    procedure TestTextToBoolIsFpcTryStrToBool;
  end;

implementation

{ the generator and the bit patterns compute modulo 2^64 }
{$Q-}{$R-}

const
  { delphi/tests/tyadvchart_num.dpr's cNumSeed }
  cNumSeed = UInt64($9E3779B97F4A7C15);
  { a corpus that loads with fewer texts would let the tests pass on next to nothing }
  cMinCorpusTexts = 40000;
  cMinDoubles = 200000;
  { what an out variable holds before a call, where a refusal may leave it as it was }
  cSentinel = UInt64($4091A2B3C4D5E6F7);
  { what the integer out variables hold before a call }
  cIntSentinel = 1588572353;   // $5EAFB0C1
  cCardinalSentinel = Cardinal($DEAFB0C1);
  cInt64Sentinel = Int64($5A6B7C8D9EAFB0C1);
  cUInt64Sentinel = UInt64($DA6B7C8D9EAFB0C1);
  { the byte a Boolean out variable holds before a call: neither False nor True }
  cBoolSentinel = $5A;
  { how many differences a failure message lists }
  cShown = 5;
  { the target the unit copies, where its routines give the run-time library's results: FPC for x86_64
    where Extended is Double (Win64) }
  {$IF DEFINED(FPC) AND DEFINED(CPUX64) AND NOT DEFINED(FPC_HAS_TYPE_EXTENDED)}
  cRtlTwin = True;
  {$ELSE}
  cRtlTwin = False;
  {$ENDIF}

var
  GNumState: UInt64;

{ tyadvchart_num.dpr's NumNext: xorshift64* (shifts 12, 25 and 27, multiplier $2545F4914F6CDD1D) }
function NumNext: UInt64;
begin
  GNumState := GNumState xor (GNumState shr 12);
  GNumState := GNumState xor (GNumState shl 25);
  GNumState := GNumState xor (GNumState shr 27);
  Result := GNumState * UInt64($2545F4914F6CDD1D);
end;

function BitsOf(const AValue: Double): UInt64;
begin
  Move(AValue, Result, SizeOf(Result));
end;

function DoubleOf(ABits: UInt64): Double;
begin
  Move(ABits, Result, SizeOf(Result));
end;

function HexOf(const AValue: Double): string;
begin
  Result := IntToHex(Int64(BitsOf(AValue)), 16);
end;

{ ---- the doubles ---- }

type
  TDoubleArray = array of Double;

var
  GDoubles: TDoubleArray;
  GDoubleCount: Integer;

procedure AddDouble(const AValue: Double);
begin
  if GDoubleCount = Length(GDoubles) then
    SetLength(GDoubles, GDoubleCount * 2 + 1024);
  GDoubles[GDoubleCount] := AValue;
  Inc(GDoubleCount);
end;

{ The double FPC's Val reads from AText. The test fails when the unit reads another one: the classes
  built this way are the transcript's, which reads them with TyValFloat. }
function ReadDouble(const AText: string): Double;
var
  code: Integer;
  own: Double;
begin
  Val(AText, Result, code);
  if (code <> 0) or (TyValFloat(AText, own) <> 0) or (BitsOf(own) <> BitsOf(Result)) then
    raise Exception.Create('the doubles: ' + AText + ' does not read the same with Val and TyValFloat');
end;

{ The classes of tyadvchart_num.text.inc, in its order, from the seed: random bits (finite, 120,000),
  subnormals (20,000), integers below 2^53 (20,000), short decimals (1 to 6 digits, value exponents -8
  to 9, 20,000), 17-digit decimals (exponents -30 to 30, 20,000), every power of two (2,098), the powers
  of ten 1e-323 to 1e308 (632), and edges (26 values, each with its two neighbours, and their negatives;
  six NaNs). }
procedure BuildDoubles;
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
  cSign = UInt64($8000000000000000);
var
  i, d, e, k: Integer;
  bits, m, p: UInt64;
  t: string;
begin
  if GDoubleCount > 0 then
    Exit;
  GNumState := cNumSeed;
  // random bits, finite
  for i := 1 to 120000 do
  begin
    repeat
      bits := NumNext;
    until (bits shr 52) and $7FF <> $7FF;
    AddDouble(DoubleOf(bits));
  end;
  // subnormals, any sign
  for i := 1 to 20000 do
  begin
    bits := NumNext and UInt64($800FFFFFFFFFFFFF);
    if bits and UInt64($000FFFFFFFFFFFFF) = 0 then
      bits := bits or 1;
    AddDouble(DoubleOf(bits));
  end;
  // integers of 1 to 53 bits, any sign
  for i := 1 to 20000 do
  begin
    d := 1 + Integer(NumNext mod 53);
    m := (NumNext and ((UInt64(1) shl d) - 1)) or (UInt64(1) shl (d - 1));
    e := d - 1;
    bits := (UInt64(1023 + e) shl 52) or ((m shl (52 - e)) and UInt64($000FFFFFFFFFFFFF));
    if NumNext and 1 = 1 then
      bits := bits or cSign;
    AddDouble(DoubleOf(bits));
  end;
  // short decimals: 1 to 6 digits, the value's exponent -8 to 9, a fifth negative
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
    AddDouble(ReadDouble(t));
  end;
  // 17-digit decimals, exponents -30 to 30
  for i := 1 to 20000 do
  begin
    m := UInt64(10000000000000000) + NumNext mod UInt64(90000000000000000);
    e := -30 + Integer(NumNext mod 61);
    AddDouble(ReadDouble(IntToStr(Int64(m)) + 'e' + IntToStr(e)));
  end;
  // every power of two
  for e := -1074 to 1023 do
    if e >= -1022 then
      AddDouble(DoubleOf(UInt64(e + 1023) shl 52))
    else
      AddDouble(DoubleOf(UInt64(1) shl (e + 1074)));
  // powers of ten
  for e := -323 to 308 do
    AddDouble(ReadDouble('1e' + IntToStr(e)));
  // edges
  for i := 0 to High(cEdges) do
    for k := -1 to 1 do
    begin
      AddDouble(DoubleOf(UInt64(Int64(cEdges[i]) + k)));
      AddDouble(DoubleOf(UInt64(Int64(cEdges[i]) + k) or cSign));
    end;
  for i := 0 to High(cNaNs) do
    AddDouble(DoubleOf(cNaNs[i]));
  if GDoubleCount < cMinDoubles then
    raise Exception.CreateFmt('the doubles: %d, expected at least %d', [GDoubleCount, cMinDoubles]);
end;

{ ---- the corpus ---- }

var
  GTexts: TStringList = nil;   // the texts; Objects[i] is the section's index in GSections
  GSections: TStringList = nil;

function HexDigit(C: Char): Integer;
begin
  case C of
    '0'..'9': Result := Ord(C) - Ord('0');
    'A'..'F': Result := Ord(C) - Ord('A') + 10;
  else
    Result := -1;
  end;
end;

{ A corpus line as the text it stands for: every \xHH the character of that code. }
function DecodeLine(const ALine: string): string;
var
  i, n, hi, lo: Integer;
begin
  Result := '';
  i := 1;
  n := Length(ALine);
  while i <= n do
  begin
    if ALine[i] = '\' then
    begin
      if (i + 3 > n) or (ALine[i + 1] <> 'x') then
        raise Exception.Create('corpus: a backslash that does not start \xHH: ' + ALine);
      hi := HexDigit(ALine[i + 2]);
      lo := HexDigit(ALine[i + 3]);
      if (hi < 0) or (lo < 0) then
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
end;

procedure LoadCorpus;
var
  lines, texts, sections: TStringList;
  i, section: Integer;
begin
  if GTexts <> nil then
    Exit;
  lines := TStringList.Create;
  texts := TStringList.Create;
  sections := TStringList.Create;
  try
    TyTestLoadLines(lines, ExtractFilePath(ParamStr(0)) + 'fixtures' + PathDelim + 'numtext-corpus.txt');
    section := -1;
    for i := 0 to lines.Count - 1 do
      if (lines[i] <> '') and (lines[i][1] = '#') then
        section := sections.Add(Copy(lines[i], 2, MaxInt))
      else
      begin
        if section < 0 then
          raise Exception.Create('corpus: a text before the first section name');
        texts.AddObject(DecodeLine(lines[i]), TObject(IntPtr(section)));
      end;
    if texts.Count < cMinCorpusTexts then
      raise Exception.CreateFmt('corpus: %d texts, expected at least %d', [texts.Count, cMinCorpusTexts]);
  except
    lines.Free;
    texts.Free;
    sections.Free;
    raise;
  end;
  lines.Free;
  GTexts := texts;
  GSections := sections;
end;

{ A text for a failure message: its characters outside printable ASCII as #n, cut after 60. }
function Shown(const AText: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(AText) do
    if (AText[i] < ' ') or (AText[i] > '~') then
      Result := Result + '#' + IntToStr(Ord(AText[i]))
    else
      Result := Result + AText[i];
  if Length(Result) > 60 then
    Result := Copy(Result, 1, 60) + '...(' + IntToStr(Length(AText)) + ' characters)';
  Result := '[' + Result + ']';
end;

function SectionOf(AIndex: Integer): string;
begin
  Result := GSections[IntPtr(GTexts.Objects[AIndex])];
end;

{ ---- counting the differences ---- }

type
  TDiffs = class
    Count, Compared: Integer;
    First: string;
    procedure Add(const AWhat: string);
    procedure Check(ATest: TTestCase; const AWhat: string);
  end;

procedure TDiffs.Add(const AWhat: string);
begin
  Inc(Count);
  if Count <= cShown then
    First := First + sLineBreak + '  ' + AWhat;
end;

procedure TDiffs.Check(ATest: TTestCase; const AWhat: string);
begin
  ATest.AssertTrue(AWhat + ': nothing compared', Compared > 0);
  if Count > 0 then
    ATest.Fail(Format('%s: %d of %d differ; the first:%s', [AWhat, Count, Compared, First]));
end;

function FormatWith(ADecimal, AThousand: Char): TFormatSettings;
begin
  Result := FormatSettings;
  Result.DecimalSeparator := ADecimal;
  Result.ThousandSeparator := AThousand;
end;

{ ---- the tests ---- }

{ True on the target the unit copies; elsewhere it marks the running test ignored, saying why. Every
  test that compares the unit with the run-time library starts with it. }
function TAdvChartNumberTextTest.RunsOnTheRtlsTwin: Boolean;
begin
  Result := cRtlTwin;
  if not Result then
    Ignore('compares NumberText with FPC''s run-time library, whose twin it is only on FPC for x86_64 ' +
      'where Extended is Double (Win64); on this target the library differs (delphi/README.md)');
end;

{ The first three numbers from the seed are the transcript's (expected/num.txt, section selftest). }
procedure TAdvChartNumberTextTest.TestGeneratorIsTheTranscripts;
begin
  GNumState := cNumSeed;
  AssertEquals('next 1', '0D83B3E29A21487A', IntToHex(Int64(NumNext), 16));
  AssertEquals('next 2', '54C44C79F1FE9D67', IntToHex(Int64(NumNext), 16));
  AssertEquals('next 3', 'A845F342007A0E78', IntToHex(Int64(NumNext), 16));
end;

{ TyStrFloat(x) is Str(x, s): 24 characters, 17 digits and FPC's errors in the 17th. }
procedure TAdvChartNumberTextTest.TestStrFloatIsFpcStr;
var
  diffs: TDiffs;
  i: Integer;
  s, t: string;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  BuildDoubles;
  diffs := TDiffs.Create;
  try
    for i := 0 to GDoubleCount - 1 do
    begin
      Str(GDoubles[i], s);
      t := TyStrFloat(GDoubles[i]);
      Inc(diffs.Compared);
      if t <> s then
        diffs.Add(HexOf(GDoubles[i]) + ': Str [' + s + '], TyStrFloat [' + t + ']');
    end;
    diffs.Check(Self, 'TyStrFloat against Str');
  finally
    diffs.Free;
  end;
end;

{ TyValFloat is Val: the same code (0, the position of the first character it could not read, or 256
  for a text over 255 characters) and the same bits, also where Val fails (it leaves +0 then). }
procedure TAdvChartNumberTextTest.TestValFloatIsFpcVal;
var
  diffs: TDiffs;
  i, c1, c2: Integer;
  d1, d2: Double;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  LoadCorpus;
  diffs := TDiffs.Create;
  try
    for i := 0 to GTexts.Count - 1 do
    begin
      d1 := DoubleOf(cSentinel);
      d2 := DoubleOf(cSentinel);
      Val(GTexts[i], d1, c1);
      c2 := TyValFloat(GTexts[i], d2);
      Inc(diffs.Compared);
      if (c1 <> c2) or (BitsOf(d1) <> BitsOf(d2)) then
        diffs.Add(SectionOf(i) + ' ' + Shown(GTexts[i]) + ': Val ' + IntToStr(c1) + ' ' + HexOf(d1) +
          ', TyValFloat ' + IntToStr(c2) + ' ' + HexOf(d2));
    end;
    diffs.Check(Self, 'TyValFloat against Val');
  finally
    diffs.Free;
  end;
end;

{ TyTextToFloat is TryStrToFloat with the same two separators: the same result and the same bits in
  the out variable, which starts as the same value before both calls (a refusal for a thousand
  separator or a point leaves it as it was, as FPC's TextToFloat does). Three pairs of separators:
  the chart's ('.' with ','), the one four of the chart's reads use ('.' with #0), and a comma
  locale's (',' with '.'). }
procedure TAdvChartNumberTextTest.TestTextToFloatIsFpcTryStrToFloat;
const
  cDecimal: array[0..2] of Char = ('.', '.', ',');
  cThousand: array[0..2] of Char = (',', #0, '.');
var
  diffs: TDiffs;
  i, k: Integer;
  fs: TFormatSettings;
  r1, r2: Boolean;
  d1, d2: Double;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  LoadCorpus;
  diffs := TDiffs.Create;
  try
    for k := 0 to High(cDecimal) do
    begin
      fs := FormatWith(cDecimal[k], cThousand[k]);
      for i := 0 to GTexts.Count - 1 do
      begin
        d1 := DoubleOf(cSentinel);
        d2 := DoubleOf(cSentinel);
        r1 := TryStrToFloat(GTexts[i], d1, fs);
        r2 := TyTextToFloat(GTexts[i], d2, cDecimal[k], cThousand[k]);
        Inc(diffs.Compared);
        if (r1 <> r2) or (BitsOf(d1) <> BitsOf(d2)) then
          diffs.Add(Format('#%d #%d %s %s: TryStrToFloat %s %s, TyTextToFloat %s %s',
            [Ord(cDecimal[k]), Ord(cThousand[k]), SectionOf(i), Shown(GTexts[i]), BoolToStr(r1, True),
            HexOf(d1), BoolToStr(r2, True), HexOf(d2)]));
      end;
    end;
    diffs.Check(Self, 'TyTextToFloat against TryStrToFloat');
  finally
    diffs.Free;
  end;
end;

{ With '.' for the decimal separator, ',' and #0 for the thousand separator read every text alike
  but for one known difference, in FPC's own TryStrToFloat and in TyTextToFloat: a text that has a
  ',' (before any #0) is refused either way, but with ',' it is refused before Val, so the out
  variable keeps what it held, while with #0 Val refuses it and writes +0. Every other text gives
  the same result and the same bits; the variable holds the same sentinel before both calls. The
  test fails on any other difference, and when a text with a ',' shows anything but exactly that
  one (refused twice, the sentinel kept with ',', +0 written with #0). Task 6 rests on this: it
  keeps #0 where a read of the chart had it, and the equality covers every other read. }
procedure TAdvChartNumberTextTest.TestThousandSeparatorOnlyChangesWhatACommaLeaves;
var
  diffs: TDiffs;
  i, k, p, commas: Integer;
  comma, nul: TFormatSettings;
  r1, r2, hasComma, ok: Boolean;
  d1, d2: Double;
  t, what: string;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  LoadCorpus;
  comma := FormatWith('.', ',');
  nul := FormatWith('.', #0);
  commas := 0;
  diffs := TDiffs.Create;
  try
    for k := 0 to 1 do
      for i := 0 to GTexts.Count - 1 do
      begin
        t := GTexts[i];
        d1 := DoubleOf(cSentinel);
        d2 := DoubleOf(cSentinel);
        if k = 0 then
        begin
          what := 'TryStrToFloat';
          r1 := TryStrToFloat(t, d1, comma);
          r2 := TryStrToFloat(t, d2, nul);
        end
        else
        begin
          what := 'TyTextToFloat';
          r1 := TyTextToFloat(t, d1, '.', ',');
          r2 := TyTextToFloat(t, d2, '.', #0);
        end;
        // TextToFloat looks at the text up to its first #0 (StrPas)
        p := Pos(#0, t);
        if p > 0 then
          t := Copy(t, 1, p - 1);
        hasComma := Pos(',', t) > 0;
        if hasComma then
        begin
          if k = 0 then
            Inc(commas);
          ok := not r1 and not r2 and (BitsOf(d1) = cSentinel) and (BitsOf(d2) = 0);
        end
        else
          ok := (r1 = r2) and (BitsOf(d1) = BitsOf(d2));
        Inc(diffs.Compared);
        if not ok then
          diffs.Add(Format('%s %s %s%s: with '','' %s %s, with #0 %s %s', [what, SectionOf(i),
            Shown(GTexts[i]), IfThen(hasComma, ' (has a comma)', ''), BoolToStr(r1, True), HexOf(d1),
            BoolToStr(r2, True), HexOf(d2)]));
      end;
    AssertTrue('no text of the corpus has a comma, so the known difference is not checked', commas > 0);
    diffs.Check(Self, 'the thousand separator '','' against #0');
  finally
    diffs.Free;
  end;
end;

{ TyFloatToStr is FloatToStr (FloatToStrF ffGeneral with 15 digits, from Str's 17 rounded half up),
  with '.' and with ',' for the decimal separator. }
procedure TAdvChartNumberTextTest.TestFloatToStrIsFpcFloatToStr;
const
  cDecimal: array[0..1] of Char = ('.', ',');
  cThousand: array[0..1] of Char = (',', '.');
var
  diffs: TDiffs;
  i, k: Integer;
  fs: TFormatSettings;
  s, t: string;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  BuildDoubles;
  diffs := TDiffs.Create;
  try
    for k := 0 to High(cDecimal) do
    begin
      fs := FormatWith(cDecimal[k], cThousand[k]);
      for i := 0 to GDoubleCount - 1 do
      begin
        s := FloatToStr(GDoubles[i], fs);
        t := TyFloatToStr(GDoubles[i], cDecimal[k]);
        Inc(diffs.Compared);
        if t <> s then
          diffs.Add(HexOf(GDoubles[i]) + ' with ' + cDecimal[k] + ': FloatToStr [' + s + '], TyFloatToStr [' +
            t + ']');
      end;
    end;
    diffs.Check(Self, 'TyFloatToStr against FloatToStr');
  finally
    diffs.Free;
  end;
end;

{ TyFloatToStrG is FloatToStrF(x, ffGeneral, precision, digits): precisions 1, 6, 15 and 17 with
  digits 0, 2 and 3 on every double; then on every tenth double, with ',' for the decimal separator,
  the precisions FPC clamps or widens (-5, -1, 0, 2, 16, 18 and 100; digits 0), and four whose width,
  precision + 7, FPC's Str cuts to 16 bits (str_real's min_width is an integer of FPC's system unit,
  where integer is SmallInt): -65530 makes it 13 (6 digits), -70000, -98299 and Low(Integer) make it
  negative or below 8 (2 digits), where a 32-bit width would give no minimum (17 digits). }
procedure TAdvChartNumberTextTest.TestFloatToStrGIsFpcFloatToStrF;
const
  cPrecisions: array[0..3] of Integer = (1, 6, 15, 17);
  cDigits: array[0..2] of Integer = (0, 2, 3);
  cOddPrecisions: array[0..10] of Integer = (-5, -1, 0, 2, 16, 18, 100, -65530, -70000, -98299,
    Low(Integer));
var
  diffs: TDiffs;
  i, p, d: Integer;
  fs: TFormatSettings;
  s, t: string;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  BuildDoubles;
  diffs := TDiffs.Create;
  try
    fs := FormatWith('.', ',');
    for p := 0 to High(cPrecisions) do
      for d := 0 to High(cDigits) do
        for i := 0 to GDoubleCount - 1 do
        begin
          s := FloatToStrF(GDoubles[i], ffGeneral, cPrecisions[p], cDigits[d], fs);
          t := TyFloatToStrG(GDoubles[i], cPrecisions[p], cDigits[d]);
          Inc(diffs.Compared);
          if t <> s then
            diffs.Add(Format('%s precision %d digits %d: FloatToStrF [%s], TyFloatToStrG [%s]',
              [HexOf(GDoubles[i]), cPrecisions[p], cDigits[d], s, t]));
        end;
    fs := FormatWith(',', '.');
    for p := 0 to High(cOddPrecisions) do
    begin
      i := 0;
      while i < GDoubleCount do
      begin
        s := FloatToStrF(GDoubles[i], ffGeneral, cOddPrecisions[p], 0, fs);
        t := TyFloatToStrG(GDoubles[i], cOddPrecisions[p], 0, ',');
        Inc(diffs.Compared);
        if t <> s then
          diffs.Add(Format('%s precision %d with '','': FloatToStrF [%s], TyFloatToStrG [%s]',
            [HexOf(GDoubles[i]), cOddPrecisions[p], s, t]));
        Inc(i, 10);
      end;
    end;
    diffs.Check(Self, 'TyFloatToStrG against FloatToStrF');
  finally
    diffs.Free;
  end;
end;

{ Format('%g', [x]) is TyFloatToStrG(x, -1, 3). FPC 3.2.2's rtl/objpas/sysutils/sysformt.inc:
  ReadFormat starts every specifier with Prec := -1 (line 183) and ReadPrec changes it only after a
  '.' (lines 156-166); the 'G' branch calls FloatToStrF(Args[doarg].VExtended^, ffGeneral, Prec, 3,
  FormatSettings) (lines 304-308). So P = -1, which FloatToStrFIntl clamps to maxdigits (sysstr.inc
  line 1442; 15 where Extended is Double, as on Win64), and D = 3, which ffGeneral does not use. With a
  precision, '%.6g' is TyFloatToStrG(x, 6, 3). }
procedure TAdvChartNumberTextTest.TestFormatGIsFloatToStrG;
var
  diffs: TDiffs;
  i: Integer;
  fs: TFormatSettings;
  s, t: string;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  BuildDoubles;
  fs := FormatWith('.', ',');
  diffs := TDiffs.Create;
  try
    for i := 0 to GDoubleCount - 1 do
    begin
      s := Format('%g', [GDoubles[i]], fs);
      t := TyFloatToStrG(GDoubles[i], -1, 3);
      Inc(diffs.Compared);
      if t <> s then
        diffs.Add(HexOf(GDoubles[i]) + ': Format %g [' + s + '], TyFloatToStrG(-1, 3) [' + t + ']');
      s := Format('%.6g', [GDoubles[i]], fs);
      t := TyFloatToStrG(GDoubles[i], 6, 3);
      Inc(diffs.Compared);
      if t <> s then
        diffs.Add(HexOf(GDoubles[i]) + ': Format %.6g [' + s + '], TyFloatToStrG(6, 3) [' + t + ']');
    end;
    diffs.Check(Self, 'Format %g against TyFloatToStrG');
  finally
    diffs.Free;
  end;
end;

{ The chart's four sites that called FloatToStrF(x, ffGeneral, 17, 0) (the dash lengths in States, a
  box's percentage in Layout, the tooltip's key) call TyFloatToStrG(x, 17, 0): on the target the tests
  run on, it gives FloatToStrF's text for every double, so the sites write what they wrote with the
  run-time library (15 significant digits where Extended is Double, as on Win64). The fifth, the data
  zoom's Format('%g'), is TestFormatGIsFloatToStrG's. }
procedure TAdvChartNumberTextTest.TestFloatToStrF17SitesKeepTheirText;
var
  diffs: TDiffs;
  i: Integer;
  fs: TFormatSettings;
  s, t: string;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  BuildDoubles;
  fs := FormatWith('.', ',');
  diffs := TDiffs.Create;
  try
    for i := 0 to GDoubleCount - 1 do
    begin
      s := FloatToStrF(GDoubles[i], ffGeneral, 17, 0, fs);
      t := TyFloatToStrG(GDoubles[i], 17, 0);
      Inc(diffs.Compared);
      if t <> s then
        diffs.Add(HexOf(GDoubles[i]) + ': FloatToStrF 17 [' + s + '], TyFloatToStrG 17 [' + t + ']');
    end;
    diffs.Check(Self, 'TyFloatToStrG(x, 17, 0) against FloatToStrF(x, ffGeneral, 17, 0)');
  finally
    diffs.Free;
  end;
end;

{ The clamp itself, on any target: FPC's FloatToStrFIntl clamps a precision of -1 or above maxdigits to
  maxdigits, 17 where Extended is wider than Double (FPC_HAS_TYPE_EXTENDED: i386, x86_64 but Win64) and
  15 where Extended is Double (Win64), and TyFloatToStrG follows the target it runs on. 1/3 shows the
  digit count: 0.333333333333333 has 15, 0.33333333333333331 17. FloatToStr asks for 15 everywhere. }
procedure TAdvChartNumberTextTest.TestPrecisionClampFollowsExtended;
var
  third: Double;
  wider: Boolean;
  clamped, sixteen: string;
begin
  third := DoubleOf(UInt64($3FD5555555555555));
  // a variable, so that the compiler does not call the other branch unreachable
  wider := SizeOf(Extended) > SizeOf(Double);
  if wider then
  begin
    clamped := '0.33333333333333331';
    sixteen := '0.3333333333333333';
  end
  else
  begin
    clamped := '0.333333333333333';
    sixteen := clamped;
  end;
  AssertEquals('precision 17', clamped, TyFloatToStrG(third, 17, 0));
  AssertEquals('precision -1 (Format''s %g)', clamped, TyFloatToStrG(third, -1, 3));
  AssertEquals('precision 100', clamped, TyFloatToStrG(third, 100, 0));
  AssertEquals('precision 16', sixteen, TyFloatToStrG(third, 16, 0));
  AssertEquals('precision 15', '0.333333333333333', TyFloatToStrG(third, 15, 0));
  AssertEquals('FloatToStr', '0.333333333333333', TyFloatToStr(third));
end;

{ ---- the integer half ---- }

{ What a call raised, as the integer tests compare it: the class and the message. }
function Raised(E: Exception): string;
begin
  Result := 'raises ' + E.ClassName + ' [' + E.Message + ']';
end;

{ A text FPC's Val of an integer reads past the end of: spaces and tabs only, at most 255 characters
  (a longer one is refused before it is read). InitVal looks for a sign one character past its end, in
  the ShortString buffer of fpc_Val_SInt_AnsiStr and fpc_Val_UInt_AnsiStr, which holds whatever an
  earlier call left there, and FPC's code is one higher when that byte is a '+' or a '-'. The port
  reads nothing there (the unit's header): code the length plus one, value 0, FPC's outcome for any
  other byte. }
function ValReadsPastTheEnd(const AText: string): Boolean;
var
  i: Integer;
begin
  Result := (AText <> '') and (Length(AText) <= 255);
  for i := 1 to Length(AText) do
    if (AText[i] <> ' ') and (AText[i] <> #9) then
      Exit(False);
end;

{ TyValInt, TyValInt64 and TyValUInt64 are Val into an Integer, an Int64 and a UInt64: the same code
  (0, the position of the first character Val could not read, or 256 for a text over 255 characters)
  and the same value, also where Val fails (it writes 0 then). FPC's Val reads a value that fits 64
  bits into a 32-bit variable wrapped around ('4294967295' is -1), and the port must do the same. Both
  variables hold the same sentinel before the calls. A text of spaces and tabs only is compared with
  the port's documented outcome instead (ValReadsPastTheEnd), so that the test does not depend on what
  the texts before it left in FPC's buffer. }
procedure TAdvChartNumberTextTest.TestValIntsAreFpcVal;
var
  diffs: TDiffs;
  i, c1, c2, i1, i2, blanks: Integer;
  l1, l2: Int64;
  q1, q2: UInt64;
  t: string;
  blank: Boolean;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  LoadCorpus;
  blanks := 0;
  diffs := TDiffs.Create;
  try
    for i := 0 to GTexts.Count - 1 do
    begin
      t := GTexts[i];
      blank := ValReadsPastTheEnd(t);
      if blank then
        Inc(blanks);
      i1 := cIntSentinel;
      i2 := cIntSentinel;
      if blank then
      begin
        c1 := Length(t) + 1;
        i1 := 0;
      end
      else
        Val(t, i1, c1);
      c2 := TyValInt(t, i2);
      Inc(diffs.Compared);
      if (c1 <> c2) or (i1 <> i2) then
        diffs.Add(Format('Integer %s %s: Val %d %d, TyValInt %d %d', [SectionOf(i), Shown(t), c1, i1, c2, i2]));
      l1 := cInt64Sentinel;
      l2 := cInt64Sentinel;
      if blank then
      begin
        c1 := Length(t) + 1;
        l1 := 0;
      end
      else
        Val(t, l1, c1);
      c2 := TyValInt64(t, l2);
      Inc(diffs.Compared);
      if (c1 <> c2) or (l1 <> l2) then
        diffs.Add(Format('Int64 %s %s: Val %d %d, TyValInt64 %d %d', [SectionOf(i), Shown(t), c1, l1, c2, l2]));
      q1 := cUInt64Sentinel;
      q2 := cUInt64Sentinel;
      if blank then
      begin
        c1 := Length(t) + 1;
        q1 := 0;
      end
      else
        Val(t, q1, c1);
      c2 := TyValUInt64(t, q2);
      Inc(diffs.Compared);
      if (c1 <> c2) or (q1 <> q2) then
        diffs.Add(Format('UInt64 %s %s: Val %d %s, TyValUInt64 %d %s', [SectionOf(i), Shown(t), c1, UIntToStr(q1),
          c2, UIntToStr(q2)]));
    end;
    AssertTrue('no text of spaces and tabs only, so the port''s documented outcome is not checked',
      blanks > 0);
    diffs.Check(Self, 'TyValInt, TyValInt64 and TyValUInt64 against Val');
  finally
    diffs.Free;
  end;
end;

{ TyTextToInt, TyTextToInt64, TyTextToUInt and TyTextToUInt64 are TryStrToInt, TryStrToInt64,
  TryStrToUInt and TryStrToUInt64, and TyTextToUInt64 is TryStrToQWord too (TryStrToUInt64 calls it):
  the same result and the same value in the out variable, which holds the same sentinel before both
  calls (FPC's write Val's 0 when they refuse). }
procedure TAdvChartNumberTextTest.TestTextToIntsAreFpcTryStrTo;
var
  diffs: TDiffs;
  i, i1, i2: Integer;
  l1, l2: Int64;
  c1, c2: Cardinal;
  q1, q2: UInt64;
  r1, r2: Boolean;
  t: string;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  LoadCorpus;
  diffs := TDiffs.Create;
  try
    for i := 0 to GTexts.Count - 1 do
    begin
      t := GTexts[i];
      i1 := cIntSentinel;
      i2 := cIntSentinel;
      r1 := TryStrToInt(t, i1);
      r2 := TyTextToInt(t, i2);
      Inc(diffs.Compared);
      if (r1 <> r2) or (i1 <> i2) then
        diffs.Add(Format('%s %s: TryStrToInt %s %d, TyTextToInt %s %d', [SectionOf(i), Shown(t),
          BoolToStr(r1, True), i1, BoolToStr(r2, True), i2]));
      l1 := cInt64Sentinel;
      l2 := cInt64Sentinel;
      r1 := TryStrToInt64(t, l1);
      r2 := TyTextToInt64(t, l2);
      Inc(diffs.Compared);
      if (r1 <> r2) or (l1 <> l2) then
        diffs.Add(Format('%s %s: TryStrToInt64 %s %d, TyTextToInt64 %s %d', [SectionOf(i), Shown(t),
          BoolToStr(r1, True), l1, BoolToStr(r2, True), l2]));
      c1 := cCardinalSentinel;
      c2 := cCardinalSentinel;
      r1 := TryStrToUInt(t, c1);
      r2 := TyTextToUInt(t, c2);
      Inc(diffs.Compared);
      if (r1 <> r2) or (c1 <> c2) then
        diffs.Add(Format('%s %s: TryStrToUInt %s %s, TyTextToUInt %s %s', [SectionOf(i), Shown(t),
          BoolToStr(r1, True), UIntToStr(c1), BoolToStr(r2, True), UIntToStr(c2)]));
      q2 := cUInt64Sentinel;
      r2 := TyTextToUInt64(t, q2);
      q1 := cUInt64Sentinel;
      r1 := TryStrToUInt64(t, q1);
      Inc(diffs.Compared);
      if (r1 <> r2) or (q1 <> q2) then
        diffs.Add(Format('%s %s: TryStrToUInt64 %s %s, TyTextToUInt64 %s %s', [SectionOf(i), Shown(t),
          BoolToStr(r1, True), UIntToStr(q1), BoolToStr(r2, True), UIntToStr(q2)]));
      q1 := cUInt64Sentinel;
      r1 := TryStrToUInt64(t, q1);
      Inc(diffs.Compared);
      if (r1 <> r2) or (q1 <> q2) then
        diffs.Add(Format('%s %s: TryStrToQWord %s %s, TyTextToUInt64 %s %s', [SectionOf(i), Shown(t),
          BoolToStr(r1, True), UIntToStr(q1), BoolToStr(r2, True), UIntToStr(q2)]));
    end;
    diffs.Check(Self, 'TyTextToInt, TyTextToInt64, TyTextToUInt and TyTextToUInt64 against TryStrTo*');
  finally
    diffs.Free;
  end;
end;

{ Routine AWhich of StrToIntOutcome: even numbers FPC's, odd ones the port's. }
function StrToIntOutcome(AWhich: Integer; const AText: string): string;
begin
  try
    case AWhich of
      0: Result := IntToStr(StrToInt(AText));
      1: Result := IntToStr(TyStrToInt(AText));
      2: Result := IntToStr(StrToInt64(AText));
      3: Result := IntToStr(TyStrToInt64(AText));
      4: Result := UIntToStr(StrToUInt64(AText));
    else
      Result := UIntToStr(TyStrToUInt64(AText));
    end;
  except
    on E: Exception do
      Result := Raised(E);
  end;
end;

{ TyStrToInt, TyStrToInt64 and TyStrToUInt64 are StrToInt, StrToInt64 and StrToUInt64 (which is
  StrToQWord): the same value, or an exception of the same class with the same message, FPC 3.2.2's
  SInvalidInteger with the text ('"12px" is an invalid integer'). The test also wants both outcomes. }
procedure TAdvChartNumberTextTest.TestStrToIntsRaiseAsFpc;
const
  cNames: array[0..2] of string = ('StrToInt', 'StrToInt64', 'StrToUInt64');
var
  diffs: TDiffs;
  i, k, raises: Integer;
  s1, s2: string;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  LoadCorpus;
  raises := 0;
  diffs := TDiffs.Create;
  try
    for k := 0 to High(cNames) do
      for i := 0 to GTexts.Count - 1 do
      begin
        s1 := StrToIntOutcome(2 * k, GTexts[i]);
        s2 := StrToIntOutcome(2 * k + 1, GTexts[i]);
        Inc(diffs.Compared);
        if Copy(s1, 1, 7) = 'raises ' then
          Inc(raises);
        if s1 <> s2 then
          diffs.Add(Format('%s %s %s: FPC %s, port %s', [cNames[k], SectionOf(i), Shown(GTexts[i]), Shown(s1),
            Shown(s2)]));
      end;
    AssertTrue('no call raised, so no exception is compared', raises > 0);
    AssertTrue('every call raised, so no value is compared', raises < diffs.Compared);
    diffs.Check(Self, 'TyStrToInt, TyStrToInt64 and TyStrToUInt64 against FPC''s');
  finally
    diffs.Free;
  end;
end;

{ TyStrToIntDef is StrToIntDef, with three defaults. }
procedure TAdvChartNumberTextTest.TestStrToIntDefIsFpc;
const
  cDefaults: array[0..2] of Integer = (-999, 0, Low(Integer));
var
  diffs: TDiffs;
  i, k, v1, v2: Integer;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  LoadCorpus;
  diffs := TDiffs.Create;
  try
    for k := 0 to High(cDefaults) do
      for i := 0 to GTexts.Count - 1 do
      begin
        v1 := StrToIntDef(GTexts[i], cDefaults[k]);
        v2 := TyStrToIntDef(GTexts[i], cDefaults[k]);
        Inc(diffs.Compared);
        if v1 <> v2 then
          diffs.Add(Format('default %d %s %s: StrToIntDef %d, TyStrToIntDef %d', [cDefaults[k], SectionOf(i),
            Shown(GTexts[i]), v1, v2]));
      end;
    diffs.Check(Self, 'TyStrToIntDef against StrToIntDef');
  finally
    diffs.Free;
  end;
end;

{ FPC's TryStrToBool (AFpc) or TyTextToBool on AText: the result and the byte left in the out
  variable, which holds cBoolSentinel before the call; or what the call raised and that byte. }
function TextToBoolOutcome(AFpc: Boolean; const AText: string; const AFs: TFormatSettings; ADecimal,
  AThousand: Char): string;
var
  v, ok: Boolean;
begin
  PByte(@v)^ := cBoolSentinel;
  try
    if AFpc then
      ok := {$IFDEF FPC}TryStrToBool(AText, v, AFs){$ELSE}TryStrToBool(AText, v){$ENDIF}
    else
      ok := TyTextToBool(AText, v, ADecimal, AThousand);
    Result := BoolToStr(ok, True) + ' ' + IntToStr(PByte(@v)^);
  except
    on E: Exception do
      Result := Raised(E) + ' ' + IntToStr(PByte(@v)^);
  end;
end;

{ TyTextToBool is TryStrToBool with the same two separators: the same result and the same byte in the
  out variable, which holds a byte that is neither False nor True before both calls (a refusal leaves
  it as it was); or, where the call raises, an exception of the same class with the same message. A
  text that reads as a NaN compares that way: FPC's TryStrToBool compares the NaN with 0, which raises
  EInvalidOp where invalid operations are not masked (FPC's default), and the port makes the same
  comparison, so both raise; with the exception masked both give True. Three pairs of separators, as
  for TyTextToFloat: ('.', ','), ('.', #0) and (',', '.'). }
procedure TAdvChartNumberTextTest.TestTextToBoolIsFpcTryStrToBool;
const
  cDecimal: array[0..2] of Char = ('.', '.', ',');
  cThousand: array[0..2] of Char = (',', #0, '.');
var
  diffs: TDiffs;
  i, k: Integer;
  fs: TFormatSettings;
  s1, s2: string;
begin
  if not RunsOnTheRtlsTwin then
    Exit;
  LoadCorpus;
  diffs := TDiffs.Create;
  try
    for k := 0 to High(cDecimal) do
    begin
      fs := FormatWith(cDecimal[k], cThousand[k]);
      for i := 0 to GTexts.Count - 1 do
      begin
        s1 := TextToBoolOutcome(True, GTexts[i], fs, cDecimal[k], cThousand[k]);
        s2 := TextToBoolOutcome(False, GTexts[i], fs, cDecimal[k], cThousand[k]);
        Inc(diffs.Compared);
        if s1 <> s2 then
          diffs.Add(Format('#%d #%d %s %s: TryStrToBool %s, TyTextToBool %s', [Ord(cDecimal[k]),
            Ord(cThousand[k]), SectionOf(i), Shown(GTexts[i]), s1, s2]));
      end;
    end;
    diffs.Check(Self, 'TyTextToBool against TryStrToBool');
  finally
    diffs.Free;
  end;
end;

initialization
  RegisterTest(TAdvChartNumberTextTest);
finalization
  FreeAndNil(GTexts);
  FreeAndNil(GSections);
end.
