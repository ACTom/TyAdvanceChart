{ The self-test of the Delphi stand-in of fpcunit (delphi/tests/fpcunit/): one suite whose tests pass, fail,
  raise and are ignored in every way the neutral tests can, so that FPC's own fpcunit and the stand-in can
  be compared on what they report. tyadvchart_fpcunit.dpr runs it: built with FPC it uses FPC's fpcunit and
  consoletestrunner, built with dcc the stand-in; scripts/delphi-probe.py --tests compares the two
  programs' --list and --all --format=plain output line by line. This unit is not in delphi/tests/fpcunit/,
  so that FPC, which compiles it from this folder, never finds the stand-in.

  Every test but TestPasses fails, raises or is ignored on purpose: a failure of each AssertEquals family
  (Integer, Int64, UInt64, Boolean, string, Currency, a Double with a delta, two Doubles without one, which
  take the Currency overload under both compilers), AssertTrue and AssertFalse with and without a message,
  Fail, AssertNotNull, an exception in the test, in SetUp and in TearDown, a failing test whose TearDown
  raises, and Ignore. The values are such that FPC and Delphi print them alike (a UInt64 below 2^63:
  dcc64 passes a UInt64 to the Int64 overload). ASCII only. }
unit test.fpcunit.selftest;

{$I tyControls.AdvanceChart.Compiler.inc}

interface

uses
  SysUtils, fpcunit, testregistry;

type
  TFpcUnitSelfTest = class(TTestCase)
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestPasses;
    procedure TestIntegerFails;
    procedure TestInt64Fails;
    procedure TestUInt64Fails;
    procedure TestBooleanFails;
    procedure TestStringFails;
    procedure TestCurrencyFails;
    procedure TestDoubleFails;
    procedure TestDoublesWithoutADeltaFail;
    procedure TestAssertTrueFails;
    procedure TestAssertTrueWithoutAMessageFails;
    procedure TestAssertFalseFails;
    procedure TestAssertFalseWithoutAMessageFails;
    procedure TestFailFails;
    procedure TestAssertNotNullFails;
    procedure TestRaises;
    procedure TestSetUpRaises;
    procedure TestSetUpFails;
    procedure TestTearDownRaises;
    procedure TestFailsAndTearDownRaises;
    procedure TestIsIgnored;
  end;

implementation

procedure TFpcUnitSelfTest.SetUp;
begin
  if TestName = 'TestSetUpRaises' then
    raise EConvertError.Create('raised in SetUp');
  if TestName = 'TestSetUpFails' then
    Fail('failed in SetUp');
end;

procedure TFpcUnitSelfTest.TearDown;
begin
  if (TestName = 'TestTearDownRaises') or (TestName = 'TestFailsAndTearDownRaises') then
    raise EConvertError.Create('raised in TearDown');
end;

procedure TFpcUnitSelfTest.TestPasses;
var
  i64: Int64;
  u64: UInt64;
  c: Currency;
  d: Double;
  o: TObject;
begin
  i64 := 5000000000;
  u64 := 7;
  c := 1.25;
  d := 0.5;
  o := Self;
  AssertEquals('integers', 3, 3);
  AssertEquals(3, 3);
  AssertEquals('int64', i64, i64);
  AssertEquals(i64, i64);
  AssertEquals('uint64', u64, u64);
  AssertEquals(u64, u64);
  AssertEquals('booleans', True, True);
  AssertEquals('strings', 'abc', 'abc');
  AssertEquals('abc', 'abc');
  AssertEquals('currency', c, c);
  AssertEquals(c, c);
  AssertEquals('doubles', d, d + 1e-12, 1e-9);
  AssertEquals(d, d, 0);
  AssertEquals('doubles without a delta', d, d);
  AssertTrue('true', True);
  AssertTrue(True);
  AssertFalse('false', False);
  AssertFalse(False);
  AssertNotNull('an object', o);
end;

procedure TFpcUnitSelfTest.TestIntegerFails;
begin
  AssertEquals('integers', 1, 2);
end;

procedure TFpcUnitSelfTest.TestInt64Fails;
var
  a, b: Int64;
begin
  a := 5000000000;
  b := -5000000001;
  AssertEquals('int64', a, b);
end;

procedure TFpcUnitSelfTest.TestUInt64Fails;
var
  a, b: UInt64;
begin
  a := 10;
  b := 4000000000;
  AssertEquals('uint64', a, b);
end;

procedure TFpcUnitSelfTest.TestBooleanFails;
begin
  AssertEquals('booleans', True, False);
end;

procedure TFpcUnitSelfTest.TestStringFails;
begin
  AssertEquals('strings', 'abc', 'abd');
end;

procedure TFpcUnitSelfTest.TestCurrencyFails;
var
  a, b: Currency;
begin
  a := 1.25;
  b := -1234.5678;
  AssertEquals('currency', a, b);
end;

procedure TFpcUnitSelfTest.TestDoubleFails;
var
  x, y: Double;
begin
  x := 1;
  y := 3;
  AssertEquals('a third', 0.5, x / y, 1e-9);
end;

procedure TFpcUnitSelfTest.TestDoublesWithoutADeltaFail;
var
  x, y: Double;
begin
  x := 0.25;
  y := 0.75;
  AssertEquals('doubles without a delta', x, y);
end;

procedure TFpcUnitSelfTest.TestAssertTrueFails;
begin
  AssertTrue('true with a message', False);
end;

procedure TFpcUnitSelfTest.TestAssertTrueWithoutAMessageFails;
begin
  AssertTrue(False);
end;

procedure TFpcUnitSelfTest.TestAssertFalseFails;
begin
  AssertFalse('false with a message', True);
end;

procedure TFpcUnitSelfTest.TestAssertFalseWithoutAMessageFails;
begin
  AssertFalse(True);
end;

procedure TFpcUnitSelfTest.TestFailFails;
begin
  Fail('failed on purpose');
end;

procedure TFpcUnitSelfTest.TestAssertNotNullFails;
var
  o: TObject;
begin
  o := nil;
  AssertNotNull('an object', o);
end;

procedure TFpcUnitSelfTest.TestRaises;
begin
  raise EConvertError.Create('raised in the test');
end;

procedure TFpcUnitSelfTest.TestSetUpRaises;
begin
  AssertTrue('never reached', False);
end;

procedure TFpcUnitSelfTest.TestSetUpFails;
begin
  AssertTrue('never reached', False);
end;

procedure TFpcUnitSelfTest.TestTearDownRaises;
begin
  AssertTrue('passes', True);
end;

procedure TFpcUnitSelfTest.TestFailsAndTearDownRaises;
begin
  AssertTrue('fails before TearDown raises', False);
end;

procedure TFpcUnitSelfTest.TestIsIgnored;
begin
  Ignore('ignored on purpose');
end;

initialization
  RegisterTest(TFpcUnitSelfTest);
end.
