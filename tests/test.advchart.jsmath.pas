unit test.advchart.jsmath;
{$I tyadvchart.tests.inc}
{ JavaScript's Math.sin, cos, atan and atan2, held to V8's own answers.

  tools/advchart-oracle/js-math.js draws arguments from a seeded generator
  over every size from 1e-12 to 823,550 radians, and the ones a quarter turn
  leaves behind -- pi, pi/2, the 6.1e-17 a cosine of pi/2 is -- and records
  what node's Math answers. TyJsSin, TyJsCos, TyJsAtan and TyJsAtan2 must
  give every one of them bit for bit; a NaN matches any NaN.

  AND THE RUN-TIME LIBRARY DOES NOT, which is the reason the unit exists:
  the last test pins that, so the day FPC's Sin and ArcTan2 agree with V8
  this one says so and the port can drop its own. }
interface
uses Classes, SysUtils, Math, fpcunit, testregistry, test.support.rtl, fpjson, jsonparser,
     tyControls.AdvanceChart.JsMath;
type
  TAdvChartJsMathTest = class(TTestCase)
  private
    FRoot: TJSONData;
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestSinAndCosAreV8sToTheBit;
    procedure TestTanIsV8sToTheBit;
    procedure TestAtanIsV8sToTheBit;
    procedure TestAtan2IsV8sToTheBit;
    procedure TestAcosIsV8sToTheBit;
    procedure TestAsinIsV8sToTheBit;
    procedure TestTheRunTimeLibraryIsNot;
    procedure TestFroundIsMathFround;
    procedure TestPowAndLogAreV8sToTheBit;
    procedure TestPowFollowsV8NotTheTextbook;
    procedure TestLog10MatchesV8;
    procedure TestSar32;
    procedure TestFloorCeil64;
  end;

implementation

function FixturePath: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + 'fixtures' + PathDelim
    + 'advchart-js-math.json';
end;

function FromHex(const AHex: string): Double;
var q: UInt64;
begin
  Result := 0;
  q := StrToUInt64('$' + AHex);
  Move(q, Result, SizeOf(Result));
end;

function Hex(A: Double): string;
var q: UInt64;
begin
  Move(A, q, SizeOf(q));
  Result := LowerCase(IntToHex(q, 16));
end;

{ bit for bit, and any NaN for a NaN }
function Same(AGot: Double; const AWant: string): Boolean;
var w: Double;
begin
  w := FromHex(AWant);
  if IsNan(w) then Exit(IsNan(AGot));
  Result := Hex(AGot) = LowerCase(AWant);
end;

procedure TAdvChartJsMathTest.SetUp;
var sl: TStringList;
begin
  inherited SetUp;
  AssertTrue('the fixture is where the suite expects it', FileExists(FixturePath));
  sl := TStringList.Create;
  try
    TyTestLoadLines(sl, FixturePath);
    FRoot := GetJSON(sl.Text);
  finally
    sl.Free;
  end;
end;

procedure TAdvChartJsMathTest.TearDown;
begin
  FreeAndNil(FRoot);
  inherited TearDown;
end;

procedure TAdvChartJsMathTest.TestSinAndCosAreV8sToTheBit;
var
  rows, r: TJSONArray;
  i, bad: Integer;
  x: Double;
  report: string;
begin
  rows := TJSONObject(FRoot).Arrays['unary'];
  bad := 0;
  report := '';
  for i := 0 to rows.Count - 1 do
  begin
    r := rows.Arrays[i];
    x := FromHex(r.Strings[0]);
    if not (Same(TyJsSin(x), r.Strings[1]) and Same(TyJsCos(x), r.Strings[2])) then
    begin
      Inc(bad);
      if bad <= 10 then
        report := report + sLineBreak + Format('  %s: sin %s cos %s, V8 %s %s',
          [r.Strings[4], Hex(TyJsSin(x)), Hex(TyJsCos(x)), r.Strings[1], r.Strings[2]]);
    end;
  end;
  AssertTrue('enough arguments', rows.Count >= 3000);
  AssertEquals(IntToStr(bad) + ' of ' + IntToStr(rows.Count) + ' differ:' + report, 0, bad);
end;

procedure TAdvChartJsMathTest.TestAtanIsV8sToTheBit;
var
  rows, r: TJSONArray;
  i, bad: Integer;
  x: Double;
  report: string;
begin
  bad := 0;
  report := '';
  rows := TJSONObject(FRoot).Arrays['unary'];
  for i := 0 to rows.Count - 1 do
  begin
    r := rows.Arrays[i];
    x := FromHex(r.Strings[0]);
    if not Same(TyJsAtan(x), r.Strings[3]) then
    begin
      Inc(bad);
      if bad <= 10 then
        report := report + sLineBreak + Format('  %s: %s, V8 %s',
          [r.Strings[4], Hex(TyJsAtan(x)), r.Strings[3]]);
    end;
  end;
  rows := TJSONObject(FRoot).Arrays['atanOnly'];
  AssertTrue('and some past the reach of sin', rows.Count >= 2);
  for i := 0 to rows.Count - 1 do
  begin
    r := rows.Arrays[i];
    x := FromHex(r.Strings[0]);
    if not Same(TyJsAtan(x), r.Strings[1]) then
    begin
      Inc(bad);
      report := report + sLineBreak + Format('  %s: %s, V8 %s',
        [r.Strings[2], Hex(TyJsAtan(x)), r.Strings[1]]);
    end;
  end;
  AssertEquals(IntToStr(bad) + ' differ:' + report, 0, bad);
end;

procedure TAdvChartJsMathTest.TestAtan2IsV8sToTheBit;
var
  rows, r: TJSONArray;
  i, bad: Integer;
  y, x: Double;
  report: string;
begin
  rows := TJSONObject(FRoot).Arrays['atan2'];
  bad := 0;
  report := '';
  for i := 0 to rows.Count - 1 do
  begin
    r := rows.Arrays[i];
    y := FromHex(r.Strings[0]);
    x := FromHex(r.Strings[1]);
    if not Same(TyJsAtan2(y, x), r.Strings[2]) then
    begin
      Inc(bad);
      if bad <= 10 then
        report := report + sLineBreak + Format('  (%s): %s, V8 %s',
          [r.Strings[3], Hex(TyJsAtan2(y, x)), r.Strings[2]]);
    end;
  end;
  AssertTrue('enough pairs', rows.Count >= 3000);
  AssertEquals(IntToStr(bad) + ' of ' + IntToStr(rows.Count) + ' differ:' + report, 0, bad);
end;

{ Math.acos: fdlibm's e_acos.c. FPC's ArcCos parts from it on about a
  quarter of the arguments in [-1, 1], by an ulp. }
{ Math.asin: fdlibm's e_asin.c -- the pin symbol's shoulder angle.
  [Batch 65] }
procedure TAdvChartJsMathTest.TestAsinIsV8sToTheBit;
var
  rows, r: TJSONArray;
  i, bad: Integer;
  x: Double;
  report: string;
begin
  rows := TJSONObject(FRoot).Arrays['asin'];
  bad := 0;
  report := '';
  for i := 0 to rows.Count - 1 do
  begin
    r := rows.Arrays[i];
    x := FromHex(r.Strings[0]);
    if not Same(TyJsAsin(x), r.Strings[1]) then
    begin
      Inc(bad);
      if bad <= 10 then
        report := report + sLineBreak + Format('  %s: %s, V8 %s',
          [r.Strings[2], Hex(TyJsAsin(x)), r.Strings[1]]);
    end;
  end;
  AssertTrue('enough arguments', rows.Count >= 3000);
  AssertEquals(IntToStr(bad) + ' of ' + IntToStr(rows.Count) + ' differ:' + report, 0, bad);
end;

procedure TAdvChartJsMathTest.TestAcosIsV8sToTheBit;
var
  rows, r: TJSONArray;
  i, bad, rtl: Integer;
  x: Double;
  report: string;
begin
  rows := TJSONObject(FRoot).Arrays['acos'];
  bad := 0;
  rtl := 0;
  report := '';
  for i := 0 to rows.Count - 1 do
  begin
    r := rows.Arrays[i];
    x := FromHex(r.Strings[0]);
    if not Same(TyJsAcos(x), r.Strings[1]) then
    begin
      Inc(bad);
      if bad <= 10 then
        report := report + sLineBreak + Format('  %s: %s, V8 %s',
          [r.Strings[2], Hex(TyJsAcos(x)), r.Strings[1]]);
    end;
    { past a subnormal, where FPC's ArcCos overflows outright }
    if (not IsNan(x)) and (Abs(x) <= 1) and (Abs(x) > 1e-300)
      and not Same(ArcCos(x), r.Strings[1]) then Inc(rtl);
  end;
  AssertTrue('enough arguments', rows.Count >= 3000);
  AssertEquals(IntToStr(bad) + ' of ' + IntToStr(rows.Count) + ' differ:' + report, 0, bad);
  { and the run-time library does not, which is why this exists }
  AssertTrue(Format('ArcCos parts from V8 somewhere (%d)', [rtl]), rtl > 100);
end;

procedure TAdvChartJsMathTest.TestTanIsV8sToTheBit;
var
  rows, r: TJSONArray;
  i, bad: Integer;
  x: Double;
  report: string;
begin
  rows := TJSONObject(FRoot).Arrays['tan'];
  bad := 0;
  report := '';
  for i := 0 to rows.Count - 1 do
  begin
    r := rows.Arrays[i];
    x := FromHex(r.Strings[0]);
    if not Same(TyJsTan(x), r.Strings[1]) then
    begin
      Inc(bad);
      if bad <= 10 then
        report := report + sLineBreak + Format('  %s: tan %s, V8 %s',
          [r.Strings[2], Hex(TyJsTan(x)), r.Strings[1]]);
    end;
  end;
  AssertTrue('enough arguments', rows.Count >= 3000);
  AssertEquals(IntToStr(bad) + ' of ' + IntToStr(rows.Count) + ' differ:' + report, 0, bad);
end;

procedure TAdvChartJsMathTest.TestTheRunTimeLibraryIsNot;
var y, x, a: Double;
begin
  {$IFNDEF FPC}
  Ignore('pins what FPC''s own run-time library gives (its ArcTan2, Sin and Tan miss V8''s bits ' +
    'here); Delphi''s library is another one. TyJs* itself is checked to the bit under both ' +
    'compilers by the tests above');
  {$ENDIF}
  { THE REASON FOR THE UNIT. A y axis' move direction is (-1, -6.1e-17):
    V8 turns that into minus pi, the run-time library into plus pi. And the
    sine of 2 is one unit in the last place apart. If this goes red the
    library has caught up -- and the port's own copies can go. }
  y := -6.123233995736766e-17;
  x := -1;
  AssertTrue('V8: minus pi', Hex(TyJsAtan2(y, x)) = 'c00921fb54442d18');
  AssertTrue('the run-time library: not', Hex(ArcTan2(y, x)) <> 'c00921fb54442d18');
  a := 2;
  AssertTrue('V8: sin 2', Hex(TyJsSin(a)) = '3fed18f6ead1b446');
  AssertTrue('the run-time library: not', Hex(Sin(a)) <> '3fed18f6ead1b446');
  { tan 2 pi: the skew a label turned past a quarter is recomposed with }
  a := FromHex('401921fb54442d18');
  AssertTrue('V8: tan 2 pi', Hex(TyJsTan(a)) = 'bcb1a62633145c07');
  AssertTrue('the run-time library: not', Hex(Tan(a)) <> 'bcb1a62633145c07');
end;

function PowLogPath: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + 'fixtures' + PathDelim
    + 'advchart-js-powlog.json';
end;

procedure TAdvChartJsMathTest.TestPowAndLogAreV8sToTheBit;
var
  root: TJSONData;
  rows, r: TJSONArray;
  sl: TStringList;
  i, bad: Integer;
  got: Double;
  report: string;
begin
  { tools/advchart-oracle/js-pow-log.js: node's Math.pow and Math.log over
    the shapes a log axis asks for -- 10 and 2 to fractional powers, the
    decades, the ends of a mapping extent -- random arguments over the whole
    range, the specials, and every row where fdlibm as printed and V8 part }
  AssertTrue('the fixture is where the suite expects it', FileExists(PowLogPath));
  sl := TStringList.Create;
  try
    TyTestLoadLines(sl, PowLogPath);
    root := GetJSON(sl.Text);
  finally
    sl.Free;
  end;
  try
    bad := 0;
    report := '';
    rows := TJSONObject(root).Arrays['pow'];
    for i := 0 to rows.Count - 1 do
    begin
      r := rows.Arrays[i];
      got := TyJsPow(FromHex(r.Strings[0]), FromHex(r.Strings[1]));
      if not Same(got, r.Strings[2]) then
      begin
        Inc(bad);
        if bad <= 10 then
          report := report + sLineBreak + Format('  pow %s: %s, V8 %s',
            [r.Strings[3], Hex(got), r.Strings[2]]);
      end;
    end;
    AssertTrue('enough powers', rows.Count >= 3000);
    rows := TJSONObject(root).Arrays['log'];
    for i := 0 to rows.Count - 1 do
    begin
      r := rows.Arrays[i];
      got := TyJsLog(FromHex(r.Strings[0]));
      if not Same(got, r.Strings[1]) then
      begin
        Inc(bad);
        if bad <= 10 then
          report := report + sLineBreak + Format('  log %s: %s, V8 %s',
            [r.Strings[2], Hex(got), r.Strings[1]]);
      end;
    end;
    AssertTrue('enough logarithms', rows.Count >= 2500);
    AssertEquals(IntToStr(bad) + ' differ:' + report, 0, bad);
  finally
    root.Free;
  end;
end;

procedure TAdvChartJsMathTest.TestPowFollowsV8NotTheTextbook;
begin
  { V8'S ONE CHANGED LINE, ieee754.cc:2894, the correction inside the
    divisor: these three are where it and fdlibm as printed part. 10^2.5
    and 2^27.5 are not -- they tell V8 from FPC's Power, not from fdlibm. }
  AssertEquals('10^-4', '3f1a36e2eb1c432c', Hex(TyJsPow(10, -4)));
  AssertEquals('10^-307', '0031fa182c40c60e', Hex(TyJsPow(10, -307)));
  AssertEquals('1.5^1025', '656806d222b7eba6', Hex(TyJsPow(1.5, 1025)));
  AssertTrue('and FPC''s Power is not it', Hex(Power(10, -4)) <> '3f1a36e2eb1c432c');
end;

{ Math.log10's answers, as (input bits, result bits): the rows that
  node tools/advchart-oracle/js-log10.js prints (node v22.22.2, V8
  12.4.254.21): 10^k for k = -20..22 and the doubles on either side, the
  special values, subnormals, the ends of the normal range, powers of two,
  and seeded bit patterns and values in (0, 1000). A NaN is written
  7FF8000000000000 and matches any NaN. }
const
  cLog10Rows: array[0..241, 0..1] of string = (
    ('3BC79CA10C924222', 'C034000000000000'),  { 9.999999999999998e-21 }
    ('3BC79CA10C924223', 'C034000000000000'),  { 1e-20 }
    ('3BC79CA10C924224', 'C034000000000000'),  { 1.0000000000000001e-20 }
    ('3BFD83C94FB6D2AB', 'C033000000000000'),  { 9.999999999999999e-20 }
    ('3BFD83C94FB6D2AC', 'C033000000000000'),  { 1e-19 }
    ('3BFD83C94FB6D2AD', 'C033000000000000'),  { 1.0000000000000001e-19 }
    ('3C32725DD1D243AB', 'C032000000000000'),  { 9.999999999999999e-19 }
    ('3C32725DD1D243AC', 'C032000000000000'),  { 1e-18 }
    ('3C32725DD1D243AD', 'C032000000000000'),  { 1.0000000000000003e-18 }
    ('3C670EF54646D496', 'C031000000000000'),  { 9.999999999999999e-18 }
    ('3C670EF54646D497', 'C031000000000000'),  { 1e-17 }
    ('3C670EF54646D498', 'C031000000000000'),  { 1.0000000000000002e-17 }
    ('3C9CD2B297D889BB', 'C030000000000000'),  { 9.999999999999999e-17 }
    ('3C9CD2B297D889BC', 'C030000000000000'),  { 1e-16 }
    ('3C9CD2B297D889BD', 'C030000000000000'),  { 1.0000000000000001e-16 }
    ('3CD203AF9EE75615', 'C02E000000000000'),  { 9.999999999999999e-16 }
    ('3CD203AF9EE75616', 'C02E000000000000'),  { 1e-15 }
    ('3CD203AF9EE75617', 'C02E000000000000'),  { 1.0000000000000003e-15 }
    ('3D06849B86A12B9A', 'C02C000000000000'),  { 9.999999999999998e-15 }
    ('3D06849B86A12B9B', 'C02C000000000000'),  { 1e-14 }
    ('3D06849B86A12B9C', 'C02C000000000000'),  { 1.0000000000000002e-14 }
    ('3D3C25C268497681', 'C02A000000000000'),  { 9.999999999999999e-14 }
    ('3D3C25C268497682', 'C02A000000000000'),  { 1e-13 }
    ('3D3C25C268497683', 'C02A000000000000'),  { 1.0000000000000002e-13 }
    ('3D719799812DEA10', 'C028000000000000'),  { 9.999999999999998e-13 }
    ('3D719799812DEA11', 'C028000000000000'),  { 1e-12 }
    ('3D719799812DEA12', 'C028000000000000'),  { 1.0000000000000002e-12 }
    ('3DA5FD7FE1796494', 'C026000000000000'),  { 9.999999999999998e-12 }
    ('3DA5FD7FE1796495', 'C026000000000000'),  { 1e-11 }
    ('3DA5FD7FE1796496', 'C026000000000000'),  { 1.0000000000000001e-11 }
    ('3DDB7CDFD9D7BDBA', 'C024000000000000'),  { 9.999999999999999e-11 }
    ('3DDB7CDFD9D7BDBB', 'C024000000000000'),  { 1e-10 }
    ('3DDB7CDFD9D7BDBC', 'C024000000000000'),  { 1.0000000000000002e-10 }
    ('3E112E0BE826D694', 'C022000000000000'),  { 9.999999999999999e-10 }
    ('3E112E0BE826D695', 'C022000000000000'),  { 1e-9 }
    ('3E112E0BE826D696', 'C022000000000000'),  { 1.0000000000000003e-9 }
    ('3E45798EE2308C39', 'C020000000000000'),  { 9.999999999999999e-9 }
    ('3E45798EE2308C3A', 'C020000000000000'),  { 1e-8 }
    ('3E45798EE2308C3B', 'C020000000000000'),  { 1.0000000000000002e-8 }
    ('3E7AD7F29ABCAF47', 'C01C000000000000'),  { 9.999999999999998e-8 }
    ('3E7AD7F29ABCAF48', 'C01C000000000000'),  { 1e-7 }
    ('3E7AD7F29ABCAF49', 'C01C000000000000'),  { 1.0000000000000001e-7 }
    ('3EB0C6F7A0B5ED8C', 'C018000000000000'),  { 9.999999999999997e-7 }
    ('3EB0C6F7A0B5ED8D', 'C018000000000000'),  { 0.000001 }
    ('3EB0C6F7A0B5ED8E', 'C018000000000000'),  { 0.0000010000000000000002 }
    ('3EE4F8B588E368F0', 'C014000000000000'),  { 0.000009999999999999999 }
    ('3EE4F8B588E368F1', 'C014000000000000'),  { 0.00001 }
    ('3EE4F8B588E368F2', 'C014000000000000'),  { 0.000010000000000000003 }
    ('3F1A36E2EB1C432C', 'C010000000000000'),  { 0.00009999999999999999 }
    ('3F1A36E2EB1C432D', 'C010000000000000'),  { 0.0001 }
    ('3F1A36E2EB1C432E', 'C010000000000000'),  { 0.00010000000000000002 }
    ('3F50624DD2F1A9FB', 'C008000000000000'),  { 0.0009999999999999998 }
    ('3F50624DD2F1A9FC', 'C008000000000000'),  { 0.001 }
    ('3F50624DD2F1A9FD', 'C008000000000000'),  { 0.0010000000000000002 }
    ('3F847AE147AE147A', 'C000000000000000'),  { 0.009999999999999998 }
    ('3F847AE147AE147B', 'C000000000000000'),  { 0.01 }
    ('3F847AE147AE147C', 'C000000000000000'),  { 0.010000000000000002 }
    ('3FB9999999999999', 'BFF0000000000000'),  { 0.09999999999999999 }
    ('3FB999999999999A', 'BFF0000000000000'),  { 0.1 }
    ('3FB999999999999B', 'BFEFFFFFFFFFFFFF'),  { 0.10000000000000002 }
    ('3FEFFFFFFFFFFFFF', 'BC8BCB7B1526E50E'),  { 0.9999999999999999 }
    ('3FF0000000000000', '0000000000000000'),  { 1 }
    ('3FF0000000000001', '3C9BCB7B1526E50D'),  { 1.0000000000000002 }
    ('4023FFFFFFFFFFFF', '3FEFFFFFFFFFFFFF'),  { 9.999999999999998 }
    ('4024000000000000', '3FF0000000000000'),  { 10 }
    ('4024000000000001', '3FF0000000000000'),  { 10.000000000000002 }
    ('4058FFFFFFFFFFFF', '4000000000000000'),  { 99.99999999999999 }
    ('4059000000000000', '4000000000000000'),  { 100 }
    ('4059000000000001', '4000000000000000'),  { 100.00000000000001 }
    ('408F3FFFFFFFFFFF', '4008000000000000'),  { 999.9999999999999 }
    ('408F400000000000', '4008000000000000'),  { 1000 }
    ('408F400000000001', '4008000000000000'),  { 1000.0000000000001 }
    ('40C387FFFFFFFFFF', '4010000000000000'),  { 9999.999999999998 }
    ('40C3880000000000', '4010000000000000'),  { 10000 }
    ('40C3880000000001', '4010000000000000'),  { 10000.000000000002 }
    ('40F869FFFFFFFFFF', '4014000000000000'),  { 99999.99999999999 }
    ('40F86A0000000000', '4014000000000000'),  { 100000 }
    ('40F86A0000000001', '4014000000000000'),  { 100000.00000000001 }
    ('412E847FFFFFFFFF', '4018000000000000'),  { 999999.9999999999 }
    ('412E848000000000', '4018000000000000'),  { 1000000 }
    ('412E848000000001', '4018000000000000'),  { 1000000.0000000001 }
    ('416312CFFFFFFFFF', '401C000000000000'),  { 9999999.999999998 }
    ('416312D000000000', '401C000000000000'),  { 10000000 }
    ('416312D000000001', '401C000000000000'),  { 10000000.000000002 }
    ('4197D783FFFFFFFF', '4020000000000000'),  { 99999999.99999999 }
    ('4197D78400000000', '4020000000000000'),  { 100000000 }
    ('4197D78400000001', '4020000000000000'),  { 100000000.00000001 }
    ('41CDCD64FFFFFFFF', '4022000000000000'),  { 999999999.9999999 }
    ('41CDCD6500000000', '4022000000000000'),  { 1000000000 }
    ('41CDCD6500000001', '4022000000000000'),  { 1000000000.0000001 }
    ('4202A05F1FFFFFFF', '4024000000000000'),  { 9999999999.999998 }
    ('4202A05F20000000', '4024000000000000'),  { 10000000000 }
    ('4202A05F20000001', '4024000000000000'),  { 10000000000.000002 }
    ('42374876E7FFFFFF', '4026000000000000'),  { 99999999999.99998 }
    ('42374876E8000000', '4026000000000000'),  { 100000000000 }
    ('42374876E8000001', '4026000000000000'),  { 100000000000.00002 }
    ('426D1A94A1FFFFFF', '4028000000000000'),  { 999999999999.9999 }
    ('426D1A94A2000000', '4028000000000000'),  { 1000000000000 }
    ('426D1A94A2000001', '4028000000000000'),  { 1000000000000.0001 }
    ('42A2309CE53FFFFF', '402A000000000000'),  { 9999999999999.998 }
    ('42A2309CE5400000', '402A000000000000'),  { 10000000000000 }
    ('42A2309CE5400001', '402A000000000000'),  { 10000000000000.002 }
    ('42D6BCC41E8FFFFF', '402C000000000000'),  { 99999999999999.98 }
    ('42D6BCC41E900000', '402C000000000000'),  { 100000000000000 }
    ('42D6BCC41E900001', '402C000000000000'),  { 100000000000000.02 }
    ('430C6BF52633FFFF', '402E000000000000'),  { 999999999999999.9 }
    ('430C6BF526340000', '402E000000000000'),  { 1000000000000000 }
    ('430C6BF526340001', '402E000000000000'),  { 1000000000000000.1 }
    ('4341C37937E07FFF', '4030000000000000'),  { 9999999999999998 }
    ('4341C37937E08000', '4030000000000000'),  { 10000000000000000 }
    ('4341C37937E08001', '4030000000000000'),  { 10000000000000002 }
    ('4376345785D89FFF', '4031000000000000'),  { 99999999999999980 }
    ('4376345785D8A000', '4031000000000000'),  { 100000000000000000 }
    ('4376345785D8A001', '4031000000000000'),  { 100000000000000020 }
    ('43ABC16D674EC7FF', '4032000000000000'),  { 999999999999999900 }
    ('43ABC16D674EC800', '4032000000000000'),  { 1000000000000000000 }
    ('43ABC16D674EC801', '4032000000000000'),  { 1000000000000000100 }
    ('43E158E460913CFF', '4033000000000000'),  { 9999999999999998000 }
    ('43E158E460913D00', '4033000000000000'),  { 10000000000000000000 }
    ('43E158E460913D01', '4033000000000000'),  { 10000000000000002000 }
    ('4415AF1D78B58C3F', '4034000000000000'),  { 99999999999999980000 }
    ('4415AF1D78B58C40', '4034000000000000'),  { 100000000000000000000 }
    ('4415AF1D78B58C41', '4034000000000000'),  { 100000000000000020000 }
    ('444B1AE4D6E2EF4F', '4035000000000000'),  { 999999999999999900000 }
    ('444B1AE4D6E2EF50', '4035000000000000'),  { 1e+21 }
    ('444B1AE4D6E2EF51', '4035000000000000'),  { 1.0000000000000001e+21 }
    ('4480F0CF064DD591', '4036000000000000'),  { 9.999999999999998e+21 }
    ('4480F0CF064DD592', '4036000000000000'),  { 1e+22 }
    ('4480F0CF064DD593', '4036000000000000'),  { 1.0000000000000002e+22 }
    ('0000000000000000', 'FFF0000000000000'),  { 0 }
    ('8000000000000000', 'FFF0000000000000'),  { -0 }
    ('7FF8000000000000', '7FF8000000000000'),  { NaN }
    ('7FF0000000000000', '7FF0000000000000'),  { Infinity }
    ('FFF0000000000000', '7FF8000000000000'),  { -Infinity }
    ('BFF0000000000000', '7FF8000000000000'),  { -1 }
    ('C024000000000000', '7FF8000000000000'),  { -10 }
    ('81A56E1FC2F8F359', '7FF8000000000000'),  { -1e-300 }
    ('FFEFFFFFFFFFFFFF', '7FF8000000000000'),  { -1.7976931348623157e+308 }
    ('8000000000000001', '7FF8000000000000'),  { -5e-324 }
    ('0000000000000001', 'C07434E6420F4374'),  { 5e-324 }
    ('0000000000000002', 'C07430153D3B1B95'),  { 1e-323 }
    ('0000000000000003', 'C0742D43F829AF7E'),  { 1.5e-323 }
    ('00000000FFFFFFFF', 'C0739AC5A78A4E97'),  { 2.1219957905e-314 }
    ('0000000100000000', 'C0739AC5A78A47A4'),  { 2.121995791e-314 }
    ('0004000000000001', 'C0734413509F79FF'),  { 5.56268464626801e-309 }
    ('0008000000000000', 'C0733F424BCB5220'),  { 1.1125369292536007e-308 }
    ('000FFFFFFFFFFFFF', 'C0733A7146F72A42'),  { 2.225073858507201e-308 }
    ('000C4619E02E553E', 'C0733C48E3CAEA09'),  { 1.7068864665958094e-308 }
    ('00098F3A0183A8B5', 'C0733E057E7DC1A0'),  { 1.329409155633878e-308 }
    ('00036D1FF989D237', 'C0734526B95128A1'),  { 4.764813693257066e-309 }
    ('000529D0FCFBEDBF', 'C073424D2FC769C8'),  { 7.180515207268204e-309 }
    ('0005EE39B55A53B8', 'C0734156C00F7D1F'),  { 8.247469973375607e-309 }
    ('0008A9EEF918A8B4', 'C0733EB47F98C25D'),  { 1.2048500549230763e-308 }
    ('000588D3472F513C', 'C07341D1B643BB3B'),  { 7.69663317408003e-309 }
    ('000870B843E1465F', 'C0733EE2FD01DABD'),  { 1.1737698024579755e-308 }
    ('0010000000000000', 'C0733A7146F72A42'),  { 2.2250738585072014e-308 }
    ('0010000000000001', 'C0733A7146F72A42'),  { 2.225073858507202e-308 }
    ('7FEFFFFFFFFFFFFF', '40734413509F79FF'),  { 1.7976931348623157e+308 }
    ('0170000000000000', 'C072D07ADCBBBD23'),  { 9.332636185032189e-302 }
    ('39B0000000000000', 'C03E1A5E2DF92E9E'),  { 7.888609052210118e-31 }
    ('3C90000000000000', 'C03041704C068EEF'),  { 5.551115123125783e-17 }
    ('3FE0000000000000', 'BFD34413509F79FF'),  { 0.5 }
    ('4000000000000000', '3FD34413509F79FF'),  { 2 }
    ('4010000000000000', '3FE34413509F79FF'),  { 4 }
    ('4330000000000000', '402F4E9F6303263E'),  { 4503599627370496 }
    ('4340000000000000', '402FE8BFFD88220E'),  { 9007199254740992 }
    ('4630000000000000', '403E1A5E2DF92E9E'),  { 1.2676506002282294e+30 }
    ('7E70000000000000', '4072D07ADCBBBD23'),  { 1.0715086071862673e+301 }
    ('7FE0000000000000', '40733F424BCB5220'),  { 8.98846567431158e+307 }
    ('4008000000000000', '3FDE8927964FD5FD'),  { 3 }
    ('000730D67819E8D2', 'C073400000000000'),  { 1e-308 }
    ('7FE1CCF385EBC8A0', '4073400000000000'),  { 1e+308 }
    ('0E78EA8A761DC0DE', 'C06DC7260DA18564'),  { 5.978673382662165e-239 }
    ('0ECA9C7DF5E7493F', 'C06D9611B2F4B14A'),  { 2.0433345194475814e-237 }
    ('04D44CBFA536E9DE', 'C071CABC6ED587BF'),  { 2.133024593622813e-285 }
    ('79AFAED802E9F4A2', '4071625BB7CE2E15'),  { 1.4040807569850838e+278 }
    ('33C8F91C318EC249', 'C04D40F5A8B1B541'),  { 3.1081579702689624e-59 }
    ('513543EA504FD68E', '4054CD4D1718EE1B'),  { 1.6137275515496142e+83 }
    ('79563BE1FB6A9A74', '407147D09E1701CC'),  { 3.0791582973542164e+276 }
    ('2CAD82A683D0D79A', 'C05730278E07A6EF'),  { 1.768421418717136e-93 }
    ('3D58BA6BE8A46341', 'C028E88B37663105'),  { 3.514089862759103e-13 }
    ('7D4255C748A7297A', '407275E9D582BF1F'),  { 2.342008059804632e+295 }
    ('1C8FC87E558F2D7E', 'C0654C598A4EBAE8'),  { 4.1121579901672105e-171 }
    ('343618AE935F84DF', 'C04C3A0A3C5FA05D'),  { 3.520161811119385e-57 }
    ('1B4EF29D66BB3273', 'C0660D6110DBD064'),  { 3.8185733815385126e-177 }
    ('1E5F13297B73EBB4', 'C064354EA1B107BD'),  { 2.158496829585006e-162 }
    ('46A87E76E5BD8265', '40403294408F1416'),  { 2.483986879672708e+32 }
    ('6BD01B3DFE4E23A6', '406A6A6E110525BB'),  { 2.1180482544160036e+211 }
    ('7D6529DBD39A9B74', '4072808B12C9896B'),  { 1.0813180779973087e+296 }
    ('1E7F3ACE5DFE0DFD', 'C06421F8DED28C03'),  { 8.677014285873169e-162 }
    ('147D987D493F1344', 'C06A27FE1B5E9BA4'),  { 5.626406288428015e-210 }
    ('41AF1B0F7B13A768', '4020D54369D7556E'),  { 260933565.53838658 }
    ('702AB2776AE429E5', '406D0A208879A8A8'),  { 2.0723892291641687e+232 }
    ('14C73F29976EB1B8', 'C069FB2EFB789469'),  { 1.414213096940436e-208 }
    ('6A6BB3949F3E8E98', '4069946872FFCA92'),  { 4.342603203308113e+204 }
    ('1358942EBA7F8CC0', 'C06AD7F79B8CD122'),  { 1.782479159165501e-215 }
    ('37128F53B9E359CF', 'C04557455DE5CDEE'),  { 2.0806335331014635e-43 }
    ('0980C4E2B28541EC', 'C07062D3EA08460A'),  { 6.656763650282086e-263 }
    ('4DA15AB0B81A50AB', '40507D7EA691CE51'),  { 9.138083938164764e+65 }
    ('33E67C2CF01B81BD', 'C04CF9BADCB8932D'),  { 1.1193990099901575e-58 }
    ('05A054CB681719B7', 'C0718DA2260EA8D3'),  { 1.4057656416700457e-281 }
    ('6F1638C729D754C0', '406C63D11B6A08AE'),  { 1.3160602361619154e+227 }
    ('2AA99987AABF9C2B', 'C0599C9D809A6A91'),  { 3.571797418730903e-103 }
    ('7E60C676B3689101', '4072CBFE0313E8B5'),  { 5.617132313319277e+300 }
    ('0854D5054C7BF39F', 'C070BCD554CB71DF'),  { 1.5773104490009117e-268 }
    ('730959FB5EF4A9E0', '406EC48644503FF7'),  { 1.3848093790745985e+246 }
    ('32D14C84F371A5A4', 'C04F9758E6398215'),  { 6.570516469241484e-64 }
    ('3F6D8E86591C32D8', 'C0038AB7D5AAFB32'),  { 0.003608000181776521 }
    ('37ACF21B94171B6C', 'C043E3C778636E18'),  { 1.6614036128524347e-40 }
    ('182EBAF1A1671469', 'C067EF200A3E51D9'),  { 3.367742406314064e-192 }
    ('3EA8A61C670D5609', 'C018892AF05F7F9E'),  { 7.345935967110756e-7 }
    ('744E0D0F081948F8', '406F878C0BCC90A3'),  { 1.721256011286923e+252 }
    ('401C287112808E2E', '3FEB1F0F361A077C'),  { 7.039493836494826 }
    ('4082ACE60679DF31', '4006361B729E6F85'),  { 597.6123170396078 }
    ('4052DB24D1A0363B', '3FFE0A48340ED04E'),  { 75.42412224431693 }
    ('4063BBB6A4A42ADE', '4001961866C6B9E0'),  { 157.86604530395465 }
    ('40622937850FBAF3', '40014C3F26CD7395'),  { 145.28802731582945 }
    ('405DE07C91C57EC2', '40009E818D041670'),  { 119.50760311400066 }
    ('408867C547B0CDF5', '4007241DDDB29832'),  { 780.9713281452993 }
    ('4089053D12E78C53', '40073A418AA4B9F0'),  { 800.6548212136935 }
    ('405ACC2D614B3AAC', '40003DC218703951'),  { 107.19026977869606 }
    ('4084C4FDE209909D', '400694A2B989ED7E'),  { 664.623966288305 }
    ('4085B64B287FD931', '4006BC1CA303712E'),  { 694.7866983402402 }
    ('408C7106B7665DF8', '4007AC3DFD18465A'),  { 910.1282794949939 }
    ('40822B864B315100', '40061DB4F8EEC833'),  { 581.4405731060833 }
    ('408825D9FA6F95A1', '40071AAEBA5DA4C4'),  { 772.7314346997774 }
    ('408C5FB33D27BB73', '4007AA1F83A278CF'),  { 907.9625189880447 }
    ('408A17084A218B06', '40075F7C2C90A411'),  { 834.8790476437141 }
    ('406D5F46082909E3', '4002F7DC6E4614F2'),  { 234.97729881301265 }
    ('408E4048733D37A8', '4007E31AF0BF9E1A'),  { 968.035376051198 }
    ('407E23643EFECB4F', '400577457AC2ADB3'),  { 482.2119741394899 }
    ('40754A11B206DBB9', '4004421D146C3FEB'),  { 340.62932017020245 }
    ('4067C549DFDC6D5C', '40023BA9236A2D17'),  { 190.1652678780764 }
    ('408C550C6AFEC5B9', '4007A8D15F2D8A86'),  { 906.631063452157 }
    ('408E139573E609DC', '4007DDF4E6040B51'),  { 962.4479749652633 }
    ('407032957ADCD3BF', '40034EFE0988AA2E'),  { 259.1614941240368 }
    ('40807D4FD12A71AF', '4005C76356D6B460'),  { 527.6639731708473 }
    ('40617F51EFF5FBA7', '40012B229D906141'),  { 139.97875211757238 }
    ('4085411EEFD60D76', '4006A929578774E2'),  { 680.1401058886393 }
    ('4088A05D0401D1EE', '40072C230F8EA962'),  { 788.0454177992049 }
    ('4073B4251124C5D5', '4003FD456B2FA4CE'),  { 315.25904955257766 }
    ('4080735CC68A8CD4', '4005C54A0A920DB6')   { 526.4203005623081 }
  );

procedure TAdvChartJsMathTest.TestLog10MatchesV8;
var
  i, bad: Integer;
  got: Double;
  report: string;
begin
  { the chart takes a decimal exponent with it: TyJsNumberToString's first
    guess, the time scale's nice step }
  bad := 0;
  report := '';
  for i := 0 to High(cLog10Rows) do
  begin
    got := TyJsLog10(FromHex(cLog10Rows[i, 0]));
    if not Same(got, cLog10Rows[i, 1]) then
    begin
      Inc(bad);
      if bad <= 10 then
        report := report + sLineBreak + Format('  log10 %s: %s, V8 %s',
          [cLog10Rows[i, 0], Hex(got), cLog10Rows[i, 1]]);
    end;
  end;
  AssertTrue('enough arguments', Length(cLog10Rows) >= 200);
  AssertEquals(IntToStr(bad) + ' of ' + IntToStr(Length(cLog10Rows)) + ' differ:' + report, 0, bad);
end;

procedure TAdvChartJsMathTest.TestFroundIsMathFround;
const
  { Math.fround in node, argument and answer as bit patterns: a vertex, the
    largest single, the tie just past it that goes to the infinity, below
    half the smallest subnormal, and -0 }
  Cases: array[0..11, 0..1] of string = (
    ('3ff199999999999a', '3ff19999a0000000'),
    ('406faaaaaaaaaaab', '406faaaaa0000000'),
    ('c05f276276276800', 'c05f276280000000'),
    ('47efffffe0000000', '47efffffe0000000'),
    ('47efffffefffffff', '47efffffe0000000'),
    ('47effffff0000000', '7ff0000000000000'),
    ('c7effffff0000000', 'fff0000000000000'),
    ('48078287f49c4a1d', '7ff0000000000000'),
    ('36a0000000000000', '36a0000000000000'),
    ('368ff868bf4d956a', '0000000000000000'),
    ('3fe0000000000000', '3fe0000000000000'),
    ('8000000000000000', '8000000000000000'));
var
  i: Integer;
  x, want, got: Double;
  q: UInt64;
begin
  for i := 0 to High(Cases) do
  begin
    q := StrToUInt64('$' + Cases[i, 0]);
    Move(q, x, 8);
    q := StrToUInt64('$' + Cases[i, 1]);
    Move(q, want, 8);
    got := TyJsFround(x);
    Move(got, q, 8);
    AssertEquals('fround of ' + Cases[i, 0], LowerCase(Cases[i, 1]),
      LowerCase(IntToHex(q, 16)));
  end;
  AssertTrue('and a gap stays one', IsNan(TyJsFround(NaN)));
end;

procedure TAdvChartJsMathTest.TestSar32;
begin
  AssertEquals(1, TySar32(5, 2));
  AssertEquals(-2, TySar32(-5, 2));
  AssertEquals(-1, TySar32(-1, 31));
  AssertEquals(-1073741824, TySar32(Low(Integer), 1));
  AssertEquals(0, TySar32(High(Integer), 31));
  AssertEquals(-7, TySar32(-7, 0));
end;

procedure TAdvChartJsMathTest.TestFloorCeil64;
begin
  AssertTrue(TyFloor64(2.5) = 2);
  AssertTrue(TyFloor64(-2.5) = -3);
  AssertTrue(TyFloor64(-2.0) = -2);
  AssertTrue(TyFloor64(4294967296.5) = 4294967296);
  AssertTrue(TyCeil64(2.5) = 3);
  AssertTrue(TyCeil64(-2.5) = -2);
  AssertTrue(TyCeil64(2.0) = 2);
  AssertTrue(TyCeil64(-4294967296.5) = -4294967296);
end;

initialization
  RegisterTest(TAdvChartJsMathTest);
end.
