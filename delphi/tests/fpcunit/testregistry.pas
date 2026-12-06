{ testregistry for Delphi: Free Pascal 3.2.2's testregistry (packages/fcl-fpcunit/src/testregistry.pp) for
  the Delphi stand-in of fpcunit (delphi/tests/fpcunit/fpcunit.pas says what that is and why).

  Follows testregistry.pp: one root suite, made on first use and freed at the end; RegisterTest(AClass)
  adds a suite made from the class (TTestSuite.Create(AClass): its tests are made there and then, as
  FPC makes them, in the order the units register them); a suite path ('a.b', '\' and '/' as well)
  puts the suite under named suites, made when missing; RegisterTests registers each class that is
  assigned; NumberOfRegisteredTests counts the test cases.
  Not done: RegisterTestDecorator and TTestDecoratorClass (FPC's testdecorator unit). }
unit testregistry;

interface

uses
  fpcunit;

procedure RegisterTest(ATestClass: TTestCaseClass); overload;
procedure RegisterTest(ASuitePath: string; ATestClass: TTestCaseClass); overload;
procedure RegisterTest(ASuitePath: string; ATest: TTest); overload;

procedure RegisterTests(ATests: array of TTestCaseClass); overload;
procedure RegisterTests(ASuitePath: string; ATests: array of TTestCaseClass); overload;

function NumberOfRegisteredTests: Integer;

function GetTestRegistry: TTestSuite;

implementation

var
  FTestRegistry: TTestSuite;

function GetTestRegistry: TTestSuite;
begin
  if not Assigned(FTestRegistry) then
    FTestRegistry := TTestSuite.Create;
  Result := FTestRegistry;
end;

procedure RegisterTestInSuite(ARootSuite: TTestSuite; APath: string; ATest: TTest);
var
  i: Integer;
  lTargetSuite: TTestSuite;
  lCurrentTest: TTest;
  lSuiteName: string;
  lPathRemainder: string;
  lDotPos: Integer;
begin
  if APath = '' then
    ARootSuite.AddTest(ATest)
  else
  begin
    lDotPos := Pos('.', APath);
    if lDotPos <= 0 then
      lDotPos := Pos('\', APath);
    if lDotPos <= 0 then
      lDotPos := Pos('/', APath);
    if lDotPos > 0 then
    begin
      lSuiteName := Copy(APath, 1, lDotPos - 1);
      lPathRemainder := Copy(APath, lDotPos + 1, Length(APath) - lDotPos);
    end
    else
    begin
      lSuiteName := APath;
      lPathRemainder := '';
    end;
    lTargetSuite := nil;
    i := 0;
    while (lTargetSuite = nil) and (i < ARootSuite.ChildTestCount) do
    begin
      lCurrentTest := ARootSuite.Test[i];
      if lCurrentTest is TTestSuite then
        if lCurrentTest.TestName = lSuiteName then
          lTargetSuite := TTestSuite(lCurrentTest);
      Inc(i);
    end;
    if not Assigned(lTargetSuite) then
    begin
      lTargetSuite := TTestSuite.Create(lSuiteName);
      ARootSuite.AddTest(lTargetSuite);
    end;
    RegisterTestInSuite(lTargetSuite, lPathRemainder, ATest);
  end;
end;

procedure RegisterTest(ATestClass: TTestCaseClass);
begin
  GetTestRegistry.AddTestSuiteFromClass(ATestClass);
end;

procedure RegisterTest(ASuitePath: string; ATestClass: TTestCaseClass);
begin
  RegisterTestInSuite(GetTestRegistry, ASuitePath, TTestSuite.Create(ATestClass));
end;

procedure RegisterTest(ASuitePath: string; ATest: TTest);
begin
  RegisterTestInSuite(GetTestRegistry, ASuitePath, ATest);
end;

procedure RegisterTests(ATests: array of TTestCaseClass);
var
  i: Integer;
begin
  for i := Low(ATests) to High(ATests) do
    if Assigned(ATests[i]) then
      RegisterTest(ATests[i]);
end;

procedure RegisterTests(ASuitePath: string; ATests: array of TTestCaseClass);
var
  i: Integer;
begin
  for i := Low(ATests) to High(ATests) do
    if Assigned(ATests[i]) then
      RegisterTest(ASuitePath, ATests[i]);
end;

function NumberOfRegisteredTests: Integer;
begin
  Result := GetTestRegistry.CountTestCases;
end;

initialization
  FTestRegistry := nil;
finalization
  FTestRegistry.Free;
end.
