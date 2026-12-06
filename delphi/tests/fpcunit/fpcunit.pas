{ fpcunit for Delphi: the part of Free Pascal 3.2.2's fpcunit that the chart's neutral tests (the units
  of tests/ and tests/support/ that include tests/tyadvchart.tests.inc) and tyconsolerunner use, with
  FPC's names, overloads, messages and order of events, so that those units compile and run under dcc32
  and dcc64 as they are. This folder is on dcc's paths only (scripts/delphi-probe.py --tests); Lazarus and
  FPC never see it and use FPC's own fpcunit.

  Follows packages/fcl-fpcunit/src/fpcunit.pp of FPC 3.2.2:
  - EAssertionFailedError, EIgnoredTest, TTestStep, TRunMethod, TTest, TAssert, TTestFailure,
    ITestListener, TTestCase, TTestCaseClass, TTestSuite, TTestResult, ComparisonMsg and the message
    texts (FPC's resource strings, as constants here).
  - TAssert's overloads are FPC's: Fail (a message, or a format and its arguments), AssertTrue and
    AssertFalse (with and without a message), AssertEquals for string, Integer, Int64, QWord (written
    UInt64), Currency, Double with a delta, Boolean, Char and TClass, AssertSame and AssertNotSame (TObject,
    Pointer), AssertNotNull and AssertNull (TObject, Pointer; AssertNotNull of a string),
    AssertNotNullIntf, AssertNullIntf and AssertException. FPC's AssertEquals for UnicodeString is left
    out: string is UnicodeString under Delphi, and the string overloads take it. The Currency overload is
    kept on purpose: an AssertEquals of two Doubles without a delta takes it under both compilers.
  - The failure messages are FPC's: '"<message>" expected: <e> but was: <a>' (ComparisonMsg); integers
    through IntToStr (a UInt64 through UIntToStr, as FPC's IntToStr(QWord)); Booleans as BoolToStr(b,
    True); Doubles as FPC's FloatToStr gives them, through tyControls.NumberText's TyFloatToStr (15
    significant digits, FPC's digits, the locale's decimal separator, as FPC's DefaultFormatSettings);
    a Currency through the same, as a Double (FPC's FloatToStr(Currency) writes the Currency itself: the
    two can differ only for a value of more than 15 significant digits); a class as its name or <NIL>;
    a pointer as IntToStr of its address.
  - TTestCase.RunBare runs SetUp, the test (RunTest, the published method of the test's name) and
    TearDown, recording the step; TTestResult.RunProtected sorts what escapes as FPC does (EIgnoredTest:
    ignored, EAssertionFailedError: a failure, any other exception: an error), and TTestFailure's
    ExceptionMessage names the step ('[SETUP] ', '[TEARDOWN] ') as FPC's does.
  - TTestSuite.Create(AClass) makes one instance per published method, in the order testutils'
    GetMethodList finds them (FPC's rule: from the class to its ancestors, a name met again counted once,
    where the ancestor has it); a class that has none gets FPC's warning test.
  Not done: the DUnit compatibility interface (the Check* methods, DUnitCompatibleInterface.inc),
  FailEquals and FailNotEquals (they need it), TTestCase.ExpectException and the expected exception
  RunTest checks with it, SingleInstanceForSuite, CreateResult and CreateResultAndRun, AsString,
  TTestSuite's Create(array of TClass), and TTestResult's skip list (no test is skipped). The lists of
  TTestSuite and TTestResult are TList (FPC: TFPList), its listeners an array of ITestListener, and
  TTestFailure's and TTestResult's properties are public (FPC: published). An error's address is the
  one the exception was raised at: Delphi's ReturnAddress where FPC passes CallerAddr; tyconsolerunner
  prints it in FPC's form for a program without debug information, '  $' and the address in hexadecimal.
  What Delphi itself decides otherwise: an argument of type UInt64 takes the Int64 overload under dcc64
  where FPC takes the QWord one (equal or not alike; a failure message prints a value above High(Int64)
  as a negative number), and Length() is Integer under Delphi where FPC's is SizeInt (Int64 on x86_64),
  so some AssertEquals take the Integer overload instead of the Int64 one (delphi/README.md, Known
  differences). }
unit fpcunit;

interface

uses
  SysUtils, Classes;

type
  EAssertionFailedError = class(Exception)
    constructor Create; overload;
    constructor Create(const msg: string); overload;
  end;

  EIgnoredTest = class(EAssertionFailedError);

  TTestStep = (stSetUp, stRunTest, stTearDown, stNothing);

  TRunMethod = procedure of object;

  TTestResult = class;
  TTestSuite = class;

  {$M+}
  TTest = class(TObject)
  protected
    FLastStep: TTestStep;
    function GetTestName: string; virtual;
    function GetTestSuiteName: string; virtual;
    function GetEnableIgnores: Boolean; virtual;
    procedure SetTestSuiteName(const aName: string); virtual; abstract;
    procedure SetEnableIgnores(Value: Boolean); virtual; abstract;
  public
    function CountTestCases: Integer; virtual;
    function GetChildTestCount: Integer; virtual;
    function GetChildTest(AIndex: Integer): TTest; virtual;
    function FindChildTest(const AName: string): TTest;
    function FindTest(const AName: string): TTest;
    procedure Run(AResult: TTestResult); virtual;
    procedure Ignore(const AMessage: string);
  published
    property TestName: string read GetTestName;
    property TestSuiteName: string read GetTestSuiteName write SetTestSuiteName;
    property LastStep: TTestStep read FLastStep;
    property EnableIgnores: Boolean read GetEnableIgnores write SetEnableIgnores;
  end;
  {$M-}

  TAssert = class(TTest)
  protected
    class var AssertCount: Integer;
  public
    class procedure Fail(const AMessage: string; AErrorAddrs: Pointer = nil); overload;
    class procedure Fail(const AFmt: string; Args: array of const; AErrorAddrs: Pointer = nil); overload;
    class procedure AssertTrue(const AMessage: string; ACondition: Boolean; AErrorAddrs: Pointer = nil); overload;
    class procedure AssertTrue(ACondition: Boolean); overload;
    class procedure AssertFalse(const AMessage: string; ACondition: Boolean; AErrorAddrs: Pointer = nil); overload;
    class procedure AssertFalse(ACondition: Boolean); overload;
    class procedure AssertEquals(const AMessage: string; Expected, Actual: string); overload;
    class procedure AssertEquals(Expected, Actual: string); overload;
    class procedure AssertEquals(const AMessage: string; Expected, Actual: Integer); overload;
    class procedure AssertEquals(Expected, Actual: Integer); overload;
    class procedure AssertEquals(const AMessage: string; Expected, Actual: Int64); overload;
    class procedure AssertEquals(Expected, Actual: Int64); overload;
    class procedure AssertEquals(const AMessage: string; Expected, Actual: UInt64); overload;
    class procedure AssertEquals(Expected, Actual: UInt64); overload;
    class procedure AssertEquals(const AMessage: string; Expected, Actual: Currency); overload;
    class procedure AssertEquals(Expected, Actual: Currency); overload;
    class procedure AssertEquals(const AMessage: string; Expected, Actual, Delta: Double); overload;
    class procedure AssertEquals(Expected, Actual, Delta: Double); overload;
    class procedure AssertEquals(const AMessage: string; Expected, Actual: Boolean); overload;
    class procedure AssertEquals(Expected, Actual: Boolean); overload;
    class procedure AssertEquals(const AMessage: string; Expected, Actual: Char); overload;
    class procedure AssertEquals(Expected, Actual: Char); overload;
    class procedure AssertEquals(const AMessage: string; Expected, Actual: TClass); overload;
    class procedure AssertEquals(Expected, Actual: TClass); overload;
    class procedure AssertSame(const AMessage: string; Expected, Actual: TObject); overload;
    class procedure AssertSame(Expected, Actual: TObject); overload;
    class procedure AssertSame(const AMessage: string; Expected, Actual: Pointer); overload;
    class procedure AssertSame(Expected, Actual: Pointer); overload;
    class procedure AssertNotSame(const AMessage: string; Expected, Actual: TObject); overload;
    class procedure AssertNotSame(Expected, Actual: TObject); overload;
    class procedure AssertNotSame(const AMessage: string; Expected, Actual: Pointer); overload;
    class procedure AssertNotSame(Expected, Actual: Pointer); overload;
    class procedure AssertNotNull(const AMessage: string; AObject: TObject); overload;
    class procedure AssertNotNull(AObject: TObject); overload;
    class procedure AssertNotNullIntf(const AMessage: string; AInterface: IInterface); overload;
    class procedure AssertNotNullIntf(AInterface: IInterface); overload;
    class procedure AssertNotNull(const AMessage: string; APointer: Pointer); overload;
    class procedure AssertNotNull(APointer: Pointer); overload;
    class procedure AssertNull(const AMessage: string; AObject: TObject); overload;
    class procedure AssertNull(AObject: TObject); overload;
    class procedure AssertNullIntf(const AMessage: string; AInterface: IInterface); overload;
    class procedure AssertNullIntf(AInterface: IInterface); overload;
    class procedure AssertNull(const AMessage: string; APointer: Pointer); overload;
    class procedure AssertNull(APointer: Pointer); overload;
    class procedure AssertNotNull(const AMessage, AString: string); overload;
    class procedure AssertNotNull(const AString: string); overload;
    class procedure AssertException(const AMessage: string; AExceptionClass: ExceptClass; AMethod: TRunMethod;
      AExceptionMessage: string = ''; AExceptionContext: Integer = 0; AErrorAddr: Pointer = nil); overload;
    class procedure AssertException(AExceptionClass: ExceptClass; AMethod: TRunMethod;
      AExceptionMessage: string = ''; AExceptionContext: Integer = 0); overload;
  end;

  TTestFailure = class(TObject)
  private
    FTestName: string;
    FTestSuiteName: string;
    FRaisedExceptionClass: TClass;
    FRaisedExceptionMessage: string;
    FThrownExceptionAddress: Pointer;
    FTestLastStep: TTestStep;
    function GetAsString: string;
    function GetExceptionMessage: string;
    function GetIsFailure: Boolean;
    function GetIsIgnoredTest: Boolean;
    function GetExceptionClassName: string;
    function GetLocationInfo: string;
  public
    constructor CreateFailure(ATest: TTest; E: Exception; LastStep: TTestStep; ThrownExceptionAddrs: Pointer = nil);
    property ExceptionClass: TClass read FRaisedExceptionClass;
    property AsString: string read GetAsString;
    property IsFailure: Boolean read GetIsFailure;
    property IsIgnoredTest: Boolean read GetIsIgnoredTest;
    property ExceptionMessage: string read GetExceptionMessage;
    property ExceptionClassName: string read GetExceptionClassName;
    property LocationInfo: string read GetLocationInfo;
    property TestLastStep: TTestStep read FTestLastStep write FTestLastStep;
  end;

  ITestListener = interface
    ['{0CE9D3AE-882A-D811-9401-ADEB5E4C7FC1}']
    procedure AddFailure(ATest: TTest; AFailure: TTestFailure);
    procedure AddError(ATest: TTest; AError: TTestFailure);
    procedure StartTest(ATest: TTest);
    procedure EndTest(ATest: TTest);
    procedure StartTestSuite(ATestSuite: TTestSuite);
    procedure EndTestSuite(ATestSuite: TTestSuite);
  end;

  TTestCase = class(TAssert)
  private
    FName: string;
    FTestSuiteName: string;
    FEnableIgnores: Boolean;
  protected
    procedure SetUp; virtual;
    procedure TearDown; virtual;
    procedure RunTest; virtual;
    function GetTestName: string; override;
    function GetTestSuiteName: string; override;
    function GetEnableIgnores: Boolean; override;
    procedure SetTestSuiteName(const aName: string); override;
    procedure SetTestName(const Value: string); virtual;
    procedure SetEnableIgnores(Value: Boolean); override;
    procedure RunBare; virtual;
  public
    class var CheckAssertCalled: Boolean;
  public
    constructor Create; virtual;
    constructor CreateWith(const ATestName: string; const ATestSuiteName: string); virtual;
    constructor CreateWithName(const AName: string); virtual;
    function CountTestCases: Integer; override;
    procedure Run(AResult: TTestResult); override;
    property TestSuiteName: string read GetTestSuiteName write SetTestSuiteName;
  published
    property TestName: string read GetTestName write SetTestName;
  end;

  TTestCaseClass = class of TTestCase;

  TTestSuite = class(TTest)
  private
    FOwnsTests: Boolean;
    FTests: TList;
    FName: string;
    FTestSuiteName: string;
    FEnableIgnores: Boolean;
  protected
    function DoAddTest(ATest: TTest): Integer;
    function GetTestName: string; override;
    function GetTestSuiteName: string; override;
    function GetEnableIgnores: Boolean; override;
    procedure SetTestSuiteName(const aName: string); override;
    procedure SetTestName(const Value: string); virtual;
    procedure SetEnableIgnores(Value: Boolean); override;
    { whether the suite frees its tests when it is freed (FPC: per test, set from this) }
    property OwnsTests: Boolean read FOwnsTests write FOwnsTests;
  public
    constructor Create(AClass: TClass; AName: string); overload; virtual;
    constructor Create(AClass: TClass); overload; virtual;
    constructor Create(AName: string); overload; virtual;
    constructor Create; overload; virtual;
    destructor Destroy; override;
    function CountTestCases: Integer; override;
    function GetChildTestCount: Integer; override;
    function GetChildTest(AIndex: Integer): TTest; override;
    procedure Run(AResult: TTestResult); override;
    procedure RunTest(ATest: TTest; AResult: TTestResult); virtual;
    procedure AddTest(ATest: TTest); virtual;
    procedure AddTestSuiteFromClass(ATestClass: TClass); virtual;
    class function Warning(const aMessage: string): TTestCase;
    property Test[Index: Integer]: TTest read GetChildTest; default;
    property ChildTestCount: Integer read GetChildTestCount;
    property TestSuiteName: string read GetTestSuiteName write SetTestSuiteName;
    property TestName: string read GetTestName write SetTestName;
  end;

  TProtect = procedure(aTest: TTest; aResult: TTestResult);

  TTestResult = class(TObject)
  protected
    FRunTests: Integer;
    FFailures: TList;
    FIgnoredTests: TList;
    FErrors: TList;
    FListeners: array of ITestListener;
    FStartingTime: TDateTime;
    function GetNumErrors: Integer;
    function GetNumFailures: Integer;
    function GetNumIgnoredTests: Integer;
  public
    constructor Create; virtual;
    destructor Destroy; override;
    procedure StartTest(ATest: TTest);
    procedure AddFailure(ATest: TTest; E: EAssertionFailedError; aFailureList: TList; AThrownExceptionAdrs: Pointer);
    procedure AddError(ATest: TTest; E: Exception; AThrownExceptionAdrs: Pointer);
    procedure EndTest(ATest: TTest);
    procedure AddListener(AListener: ITestListener);
    procedure Run(ATestCase: TTestCase);
    procedure RunProtected(ATestCase: TTest; protect: TProtect);
    function WasSuccessful: Boolean;
    procedure StartTestSuite(ATestSuite: TTestSuite);
    procedure EndTestSuite(ATestSuite: TTestSuite);
    property Failures: TList read FFailures;
    property IgnoredTests: TList read FIgnoredTests;
    property Errors: TList read FErrors;
    property RunTests: Integer read FRunTests;
    property NumberOfErrors: Integer read GetNumErrors;
    property NumberOfFailures: Integer read GetNumFailures;
    property NumberOfIgnoredTests: Integer read GetNumIgnoredTests;
    property StartingTime: TDateTime read FStartingTime;
  end;

function ComparisonMsg(const aExpected: string; const aActual: string; const aCheckEqual: Boolean = True): string; overload;
function ComparisonMsg(const aMsg: string; const aExpected: string; const aActual: string;
  const aCheckEqual: Boolean = True): string; overload;

const
  SCompare = ' expected: <%s> but was: <%s>';
  SCompareNotEqual = ' expected: not equal to <%s> but was: <%s>';
  SExpectedNotSame = 'expected not same';
  SExceptionCompare = 'Exception %s expected but %s was raised';
  SExceptionMessageCompare = 'Exception raised but exception property Message differs: ';
  SExceptionHelpContextCompare = 'Exception raised but exception property HelpContext differs: ';
  SMethodNotFound = 'Method <%s> not found';
  SNoValidInheritance = ' does not inherit from TTestCase';
  SNoValidTests = 'No valid tests found in ';
  SNoException = 'no exception';
  SAssertNotCalled = 'Assert not called during test.';

implementation

uses
  testutils, tyControls.NumberText;

{ FPC's FloatToStr of a Double: ffGeneral, 15 digits, DefaultFormatSettings' decimal separator }
function FpcFloatToStr(AValue: Double): string;
begin
  Result := TyFloatToStr(AValue, FormatSettings.DecimalSeparator);
end;

{ FPC's BackTraceStrFunc for a program without debug information (SysBackTraceStr) }
function PointerToLocationInfo(Addrs: Pointer): string;
begin
  Result := '  $' + IntToHex(NativeUInt(Addrs), SizeOf(Pointer) * 2);
end;

{ the ClassName of C }
function GetN(C: TClass): string;
begin
  if C = nil then
    Result := '<NIL>'
  else
    Result := C.ClassName;
end;

type
  TTestWarning = class(TTestCase)
  private
    FMessage: string;
  protected
    procedure RunTest; override;
  end;

procedure TTestWarning.RunTest;
begin
  Fail(FMessage);
end;

function ComparisonMsg(const aExpected: string; const aActual: string; const aCheckEqual: Boolean): string;
begin
  if aCheckEqual then
    Result := Format(SCompare, [aExpected, aActual])
  else
    Result := Format(SCompareNotEqual, [aExpected, aActual]);
end;

function ComparisonMsg(const aMsg: string; const aExpected: string; const aActual: string;
  const aCheckEqual: Boolean): string;
begin
  Result := '"' + aMsg + '"' + ComparisonMsg(aExpected, aActual, aCheckEqual);
end;

constructor EAssertionFailedError.Create;
begin
  inherited Create('');
end;

constructor EAssertionFailedError.Create(const msg: string);
begin
  inherited Create(msg);
end;

{ TTestFailure }

constructor TTestFailure.CreateFailure(ATest: TTest; E: Exception; LastStep: TTestStep;
  ThrownExceptionAddrs: Pointer);
begin
  inherited Create;
  FTestName := ATest.GetTestName;
  FTestSuiteName := ATest.GetTestSuiteName;
  FRaisedExceptionClass := E.ClassType;
  FRaisedExceptionMessage := E.Message;
  FThrownExceptionAddress := ThrownExceptionAddrs;
  FTestLastStep := LastStep;
end;

function TTestFailure.GetAsString: string;
var
  s: string;
begin
  if FTestSuiteName <> '' then
    s := FTestSuiteName + '.'
  else
    s := '';
  Result := s + FTestName + ': ' + FRaisedExceptionMessage;
end;

function TTestFailure.GetExceptionClassName: string;
begin
  if Assigned(FRaisedExceptionClass) then
    Result := FRaisedExceptionClass.ClassName
  else
    Result := '<NIL>';
end;

function TTestFailure.GetLocationInfo: string;
begin
  Result := PointerToLocationInfo(FThrownExceptionAddress);
end;

function TTestFailure.GetExceptionMessage: string;
begin
  Result := FRaisedExceptionMessage;
  if TestLastStep = stSetUp then
    Result := '[SETUP] ' + Result
  else if TestLastStep = stTearDown then
    Result := '[TEARDOWN] ' + Result;
end;

function TTestFailure.GetIsFailure: Boolean;
begin
  Result := FRaisedExceptionClass.InheritsFrom(EAssertionFailedError);
end;

function TTestFailure.GetIsIgnoredTest: Boolean;
begin
  Result := FRaisedExceptionClass.InheritsFrom(EIgnoredTest);
end;

{ TTest }

function TTest.GetTestName: string;
begin
  Result := 'TTest';
end;

function TTest.GetTestSuiteName: string;
begin
  Result := 'TTest';
end;

function TTest.CountTestCases: Integer;
begin
  Result := 0;
end;

function TTest.GetChildTestCount: Integer;
begin
  Result := 0;
end;

function TTest.GetChildTest(AIndex: Integer): TTest;
begin
  Result := nil;
end;

function TTest.FindChildTest(const AName: string): TTest;
var
  I: Integer;
begin
  Result := nil;
  I := GetChildTestCount - 1;
  while (Result = nil) and (I >= 0) do
  begin
    Result := GetChildTest(I);
    if CompareText(Result.TestName, AName) <> 0 then
      Result := nil;
    Dec(I);
  end;
end;

function TTest.FindTest(const AName: string): TTest;
var
  S: string;
  I, P: Integer;
begin
  Result := nil;
  S := AName;
  if S = '' then
    Exit;
  P := Pos('.', S);
  if P = 0 then
    P := Length(S) + 1;
  Result := FindChildTest(Copy(S, 1, P - 1));
  if Result <> nil then
  begin
    Delete(S, 1, P);
    if S <> '' then
      Result := Result.FindTest(S);
  end
  else
  begin
    P := GetChildTestCount;
    I := 0;
    while (Result = nil) and (I < P) do
    begin
      Result := GetChildTest(I).FindTest(AName);
      Inc(I);
    end;
  end;
end;

function TTest.GetEnableIgnores: Boolean;
begin
  Result := True;
end;

procedure TTest.Run(AResult: TTestResult);
begin
end;

procedure TTest.Ignore(const AMessage: string);
begin
  if EnableIgnores then
    raise EIgnoredTest.Create(AMessage);
end;

{ TAssert }

class procedure TAssert.Fail(const AMessage: string; AErrorAddrs: Pointer);
begin
  Inc(AssertCount);
  if AErrorAddrs = nil then
    raise EAssertionFailedError.Create(AMessage) at ReturnAddress
  else
    raise EAssertionFailedError.Create(AMessage) at AErrorAddrs;
end;

class procedure TAssert.Fail(const AFmt: string; Args: array of const; AErrorAddrs: Pointer);
begin
  Inc(AssertCount);
  if AErrorAddrs = nil then
    raise EAssertionFailedError.CreateFmt(AFmt, Args) at ReturnAddress
  else
    raise EAssertionFailedError.CreateFmt(AFmt, Args) at AErrorAddrs;
end;

class procedure TAssert.AssertTrue(const AMessage: string; ACondition: Boolean; AErrorAddrs: Pointer);
begin
  if AErrorAddrs = nil then
    AErrorAddrs := ReturnAddress;
  if not ACondition then
    Fail(AMessage, AErrorAddrs)
  else
    Inc(AssertCount);
end;

class procedure TAssert.AssertTrue(ACondition: Boolean);
begin
  AssertTrue('', ACondition, ReturnAddress);
end;

class procedure TAssert.AssertFalse(const AMessage: string; ACondition: Boolean; AErrorAddrs: Pointer);
begin
  if AErrorAddrs = nil then
    AErrorAddrs := ReturnAddress;
  AssertTrue(AMessage, not ACondition, AErrorAddrs);
end;

class procedure TAssert.AssertFalse(ACondition: Boolean);
begin
  AssertFalse('', ACondition, ReturnAddress);
end;

class procedure TAssert.AssertEquals(const AMessage: string; Expected, Actual: string);
begin
  AssertTrue(ComparisonMsg(AMessage, Expected, Actual), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertEquals(Expected, Actual: string);
begin
  AssertTrue(ComparisonMsg(Expected, Actual), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertNotNull(const AString: string);
begin
  AssertNotNull('', AString);
end;

class procedure TAssert.AssertEquals(const AMessage: string; Expected, Actual: Integer);
begin
  AssertTrue(ComparisonMsg(AMessage, IntToStr(Expected), IntToStr(Actual)), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertEquals(Expected, Actual: Integer);
begin
  AssertTrue(ComparisonMsg(IntToStr(Expected), IntToStr(Actual)), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertEquals(const AMessage: string; Expected, Actual: Int64);
begin
  AssertTrue(ComparisonMsg(AMessage, IntToStr(Expected), IntToStr(Actual)), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertEquals(Expected, Actual: Int64);
begin
  AssertTrue(ComparisonMsg(IntToStr(Expected), IntToStr(Actual)), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertEquals(const AMessage: string; Expected, Actual: UInt64);
begin
  AssertTrue(ComparisonMsg(AMessage, UIntToStr(Expected), UIntToStr(Actual)), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertEquals(Expected, Actual: UInt64);
begin
  AssertTrue(ComparisonMsg(UIntToStr(Expected), UIntToStr(Actual)), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertEquals(const AMessage: string; Expected, Actual: Currency);
begin
  AssertTrue(ComparisonMsg(AMessage, FpcFloatToStr(Expected), FpcFloatToStr(Actual)), Expected = Actual,
    ReturnAddress);
end;

class procedure TAssert.AssertEquals(Expected, Actual: Currency);
begin
  AssertTrue(ComparisonMsg(FpcFloatToStr(Expected), FpcFloatToStr(Actual)), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertEquals(const AMessage: string; Expected, Actual, Delta: Double);
begin
  AssertTrue(ComparisonMsg(AMessage, FpcFloatToStr(Expected), FpcFloatToStr(Actual)),
    Abs(Expected - Actual) <= Delta, ReturnAddress);
end;

class procedure TAssert.AssertEquals(Expected, Actual, Delta: Double);
begin
  AssertTrue(ComparisonMsg(FpcFloatToStr(Expected), FpcFloatToStr(Actual)),
    Abs(Expected - Actual) <= Delta, ReturnAddress);
end;

class procedure TAssert.AssertNotNull(const AMessage, AString: string);
begin
  AssertTrue(AMessage, AString <> '', ReturnAddress);
end;

class procedure TAssert.AssertEquals(const AMessage: string; Expected, Actual: Boolean);
begin
  AssertTrue(ComparisonMsg(AMessage, BoolToStr(Expected, True), BoolToStr(Actual, True)), Expected = Actual,
    ReturnAddress);
end;

class procedure TAssert.AssertEquals(Expected, Actual: Boolean);
begin
  AssertTrue(ComparisonMsg(BoolToStr(Expected, True), BoolToStr(Actual, True)), Expected = Actual,
    ReturnAddress);
end;

class procedure TAssert.AssertEquals(const AMessage: string; Expected, Actual: Char);
begin
  AssertTrue(ComparisonMsg(AMessage, Expected, Actual), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertEquals(Expected, Actual: Char);
begin
  AssertTrue(ComparisonMsg(Expected, Actual), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertEquals(const AMessage: string; Expected, Actual: TClass);
begin
  AssertTrue(ComparisonMsg(AMessage, GetN(Expected), GetN(Actual)), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertEquals(Expected, Actual: TClass);
begin
  AssertTrue(ComparisonMsg(GetN(Expected), GetN(Actual)), Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertSame(const AMessage: string; Expected, Actual: TObject);
begin
  AssertTrue(ComparisonMsg(AMessage, IntToStr(IntPtr(Expected)), IntToStr(IntPtr(Actual))), Expected = Actual,
    ReturnAddress);
end;

class procedure TAssert.AssertSame(Expected, Actual: TObject);
begin
  AssertTrue(ComparisonMsg(IntToStr(IntPtr(Expected)), IntToStr(IntPtr(Actual))), Expected = Actual,
    ReturnAddress);
end;

class procedure TAssert.AssertSame(const AMessage: string; Expected, Actual: Pointer);
begin
  AssertTrue(ComparisonMsg(AMessage, IntToStr(IntPtr(Expected)), IntToStr(IntPtr(Actual))), Expected = Actual,
    ReturnAddress);
end;

class procedure TAssert.AssertSame(Expected, Actual: Pointer);
begin
  AssertTrue(ComparisonMsg(IntToStr(IntPtr(Expected)), IntToStr(IntPtr(Actual))), Expected = Actual,
    ReturnAddress);
end;

class procedure TAssert.AssertNotSame(const AMessage: string; Expected, Actual: TObject);
begin
  AssertFalse('"' + AMessage + '"' + SExpectedNotSame, Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertNotSame(Expected, Actual: TObject);
begin
  AssertFalse(SExpectedNotSame, Expected = Actual);
end;

class procedure TAssert.AssertNotSame(const AMessage: string; Expected, Actual: Pointer);
begin
  AssertFalse('"' + AMessage + '"' + SExpectedNotSame, Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertNotSame(Expected, Actual: Pointer);
begin
  AssertFalse(SExpectedNotSame, Expected = Actual, ReturnAddress);
end;

class procedure TAssert.AssertNotNull(const AMessage: string; AObject: TObject);
begin
  AssertTrue(AMessage, AObject <> nil, ReturnAddress);
end;

class procedure TAssert.AssertNotNull(AObject: TObject);
begin
  AssertTrue('', AObject <> nil, ReturnAddress);
end;

class procedure TAssert.AssertNotNullIntf(const AMessage: string; AInterface: IInterface);
begin
  AssertTrue(AMessage, AInterface <> nil, ReturnAddress);
end;

class procedure TAssert.AssertNotNullIntf(AInterface: IInterface);
begin
  AssertTrue('', AInterface <> nil, ReturnAddress);
end;

class procedure TAssert.AssertNotNull(const AMessage: string; APointer: Pointer);
begin
  AssertTrue(AMessage, APointer <> nil, ReturnAddress);
end;

class procedure TAssert.AssertNotNull(APointer: Pointer);
begin
  AssertTrue('', APointer <> nil, ReturnAddress);
end;

class procedure TAssert.AssertNull(const AMessage: string; AObject: TObject);
begin
  AssertTrue(AMessage, AObject = nil, ReturnAddress);
end;

class procedure TAssert.AssertNull(AObject: TObject);
begin
  AssertTrue('', AObject = nil, ReturnAddress);
end;

class procedure TAssert.AssertNullIntf(const AMessage: string; AInterface: IInterface);
begin
  AssertTrue(AMessage, AInterface = nil, ReturnAddress);
end;

class procedure TAssert.AssertNullIntf(AInterface: IInterface);
begin
  AssertTrue('', AInterface = nil, ReturnAddress);
end;

class procedure TAssert.AssertNull(const AMessage: string; APointer: Pointer);
begin
  AssertTrue(AMessage, APointer = nil, ReturnAddress);
end;

class procedure TAssert.AssertNull(APointer: Pointer);
begin
  AssertTrue('', APointer = nil, ReturnAddress);
end;

class procedure TAssert.AssertException(const AMessage: string; AExceptionClass: ExceptClass;
  AMethod: TRunMethod; AExceptionMessage: string; AExceptionContext: Integer; AErrorAddr: Pointer);

  function MisMatch(const AClassName: string): string;
  begin
    Result := Format(SExceptionCompare, [AExceptionClass.ClassName, AClassName]);
  end;

var
  FailMsg: string;
begin
  if AErrorAddr = nil then
    AErrorAddr := ReturnAddress;
  FailMsg := '';
  try
    AMethod;
    FailMsg := MisMatch(SNoException);
  except
    on E: Exception do
    begin
      if not E.ClassType.InheritsFrom(AExceptionClass) then
        FailMsg := MisMatch(E.ClassName)
      else if not (AExceptionClass.ClassName = E.ClassName) then
        FailMsg := MisMatch(E.ClassName)
      else if (AExceptionMessage <> '') and (AExceptionMessage <> E.Message) then
        FailMsg := ComparisonMsg(SExceptionMessageCompare, AExceptionMessage, E.Message)
      else if (AExceptionContext <> 0) and (AExceptionContext <> E.HelpContext) then
        FailMsg := ComparisonMsg(SExceptionHelpContextCompare, IntToStr(AExceptionContext),
          IntToStr(E.HelpContext));
    end;
  end;
  AssertTrue(AMessage + ': ' + FailMsg, FailMsg = '', AErrorAddr);
end;

class procedure TAssert.AssertException(AExceptionClass: ExceptClass; AMethod: TRunMethod;
  AExceptionMessage: string; AExceptionContext: Integer);
begin
  AssertException('', AExceptionClass, AMethod, AExceptionMessage, AExceptionContext, ReturnAddress);
end;

{ TTestCase }

constructor TTestCase.Create;
begin
  inherited Create;
  FEnableIgnores := True;
end;

constructor TTestCase.CreateWithName(const AName: string);
begin
  Create;
  FName := AName;
end;

constructor TTestCase.CreateWith(const ATestName: string; const ATestSuiteName: string);
begin
  Create;
  FName := ATestName;
  FTestSuiteName := ATestSuiteName;
end;

function TTestCase.CountTestCases: Integer;
begin
  Result := 1;
end;

function TTestCase.GetTestName: string;
begin
  Result := FName;
end;

function TTestCase.GetEnableIgnores: Boolean;
begin
  Result := FEnableIgnores;
end;

function TTestCase.GetTestSuiteName: string;
begin
  Result := FTestSuiteName;
end;

procedure TTestCase.SetTestSuiteName(const aName: string);
begin
  if FTestSuiteName <> aName then
    FTestSuiteName := aName;
end;

procedure TTestCase.SetTestName(const Value: string);
begin
  FName := Value;
end;

procedure TTestCase.SetEnableIgnores(Value: Boolean);
begin
  FEnableIgnores := Value;
end;

procedure TTestCase.Run(AResult: TTestResult);
begin
  AResult.Run(Self);
end;

procedure TTestCase.RunBare;
begin
  FLastStep := stSetUp;
  SetUp;
  try
    FLastStep := stRunTest;
    RunTest;
    FLastStep := stTearDown;
  finally
    TearDown;
  end;
  FLastStep := stNothing;
end;

procedure TTestCase.RunTest;
var
  m: TMethod;
  RunMethod: TRunMethod;
  pMethod: Pointer;
begin
  AssertNotNull('name of the test not assigned', FName);
  pMethod := Self.MethodAddress(FName);
  if Assigned(pMethod) then
  begin
    m.Code := pMethod;
    m.Data := Self;
    RunMethod := TRunMethod(m);
    AssertCount := 0;
    RunMethod;
    if CheckAssertCalled and (AssertCount = 0) then
      Fail(SAssertNotCalled);
  end
  else
    Fail(Format(SMethodNotFound, [FName]));
end;

procedure TTestCase.SetUp;
begin
end;

procedure TTestCase.TearDown;
begin
end;

{ TTestSuite }

constructor TTestSuite.Create(AClass: TClass; AName: string);
begin
  Create(AClass);
  FName := AName;
end;

constructor TTestSuite.Create(AClass: TClass);
var
  ml: TStringList;
  i: Integer;
  tc: TTestCaseClass;
begin
  TAssert.AssertNotNull(Pointer(AClass));
  Create(AClass.ClassName);
  if AClass.InheritsFrom(TTestCase) then
  begin
    tc := TTestCaseClass(AClass);
    ml := TStringList.Create;
    try
      GetMethodList(AClass, ml);
      for i := 0 to ml.Count - 1 do
        AddTest(tc.CreateWith(ml.Strings[i], tc.ClassName));
    finally
      ml.Free;
    end;
  end
  else
    AddTest(Warning(AClass.ClassName + SNoValidInheritance));
  if FTests.Count = 0 then
    AddTest(Warning(SNoValidTests + AClass.ClassName));
end;

constructor TTestSuite.Create(AName: string);
begin
  Create;
  FName := AName;
end;

constructor TTestSuite.Create;
begin
  inherited Create;
  FTests := TList.Create;
  FOwnsTests := True;
  FEnableIgnores := True;
end;

destructor TTestSuite.Destroy;
begin
  if (FTests <> nil) and FOwnsTests then
    FreeObjects(FTests);
  FTests.Free;
  inherited Destroy;
end;

function TTestSuite.GetChildTest(AIndex: Integer): TTest;
begin
  Result := TTest(FTests[AIndex]);
end;

function TTestSuite.GetChildTestCount: Integer;
begin
  Result := FTests.Count;
end;

function TTestSuite.DoAddTest(ATest: TTest): Integer;
begin
  Result := FTests.Add(ATest);
  if ATest.TestSuiteName = '' then
    ATest.TestSuiteName := Self.TestName;
  ATest.EnableIgnores := Self.EnableIgnores;
end;

function TTestSuite.GetTestName: string;
begin
  Result := FName;
end;

function TTestSuite.GetTestSuiteName: string;
begin
  Result := FTestSuiteName;
end;

function TTestSuite.GetEnableIgnores: Boolean;
begin
  Result := FEnableIgnores;
end;

procedure TTestSuite.SetTestName(const Value: string);
begin
  FName := Value;
end;

procedure TTestSuite.SetTestSuiteName(const aName: string);
begin
  if FTestSuiteName <> aName then
    FTestSuiteName := aName;
end;

procedure TTestSuite.SetEnableIgnores(Value: Boolean);
var
  i: Integer;
begin
  if FEnableIgnores <> Value then
  begin
    FEnableIgnores := Value;
    for i := 0 to FTests.Count - 1 do
      TTest(FTests[i]).EnableIgnores := Value;
  end;
end;

function TTestSuite.CountTestCases: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to FTests.Count - 1 do
    Result := Result + TTest(FTests[i]).CountTestCases;
end;

procedure TTestSuite.Run(AResult: TTestResult);
var
  i: Integer;
begin
  if FTests.Count > 0 then
    AResult.StartTestSuite(Self);
  for i := 0 to FTests.Count - 1 do
    RunTest(TTest(FTests[i]), AResult);
  if FTests.Count > 0 then
    AResult.EndTestSuite(Self);
end;

procedure TTestSuite.RunTest(ATest: TTest; AResult: TTestResult);
begin
  ATest.Run(AResult);
end;

procedure TTestSuite.AddTest(ATest: TTest);
begin
  DoAddTest(ATest);
end;

procedure TTestSuite.AddTestSuiteFromClass(ATestClass: TClass);
begin
  AddTest(TTestSuite.Create(ATestClass));
end;

class function TTestSuite.Warning(const aMessage: string): TTestCase;
var
  w: TTestWarning;
begin
  w := TTestWarning.Create;
  w.FMessage := aMessage;
  Result := w;
end;

{ TTestResult }

constructor TTestResult.Create;
begin
  inherited Create;
  FFailures := TList.Create;
  FIgnoredTests := TList.Create;
  FErrors := TList.Create;
  FStartingTime := Now;
end;

destructor TTestResult.Destroy;
begin
  FreeObjects(FFailures);
  FFailures.Free;
  FreeObjects(FIgnoredTests);
  FIgnoredTests.Free;
  FreeObjects(FErrors);
  FErrors.Free;
  inherited Destroy;
end;

function TTestResult.GetNumErrors: Integer;
begin
  Result := FErrors.Count;
end;

function TTestResult.GetNumFailures: Integer;
begin
  Result := FFailures.Count;
end;

function TTestResult.GetNumIgnoredTests: Integer;
begin
  Result := FIgnoredTests.Count;
end;

procedure TTestResult.AddListener(AListener: ITestListener);
begin
  SetLength(FListeners, Length(FListeners) + 1);
  FListeners[High(FListeners)] := AListener;
end;

procedure TTestResult.AddFailure(ATest: TTest; E: EAssertionFailedError; aFailureList: TList;
  AThrownExceptionAdrs: Pointer);
var
  i: Integer;
  f: TTestFailure;
begin
  f := TTestFailure.CreateFailure(ATest, E, ATest.LastStep, AThrownExceptionAdrs);
  aFailureList.Add(f);
  for i := 0 to High(FListeners) do
    FListeners[i].AddFailure(ATest, f);
end;

procedure TTestResult.AddError(ATest: TTest; E: Exception; AThrownExceptionAdrs: Pointer);
var
  i: Integer;
  f: TTestFailure;
begin
  f := TTestFailure.CreateFailure(ATest, E, ATest.LastStep, AThrownExceptionAdrs);
  FErrors.Add(f);
  for i := 0 to High(FListeners) do
    FListeners[i].AddError(ATest, f);
end;

procedure TTestResult.EndTest(ATest: TTest);
var
  i: Integer;
begin
  for i := 0 to High(FListeners) do
    FListeners[i].EndTest(ATest);
end;

procedure ProtectTest(aTest: TTest; aResult: TTestResult);
begin
  TTestCase(aTest).RunBare;
end;

procedure TTestResult.Run(ATestCase: TTestCase);
begin
  StartTest(ATestCase);
  RunProtected(ATestCase, ProtectTest);
  EndTest(ATestCase);
end;

procedure TTestResult.RunProtected(ATestCase: TTest; protect: TProtect);
begin
  try
    protect(ATestCase, Self);
  except
    on E: EIgnoredTest do
      AddFailure(ATestCase, E, FIgnoredTests, ExceptAddr);
    on E: EAssertionFailedError do
      AddFailure(ATestCase, E, FFailures, ExceptAddr);
    on E: Exception do
      AddError(ATestCase, E, ExceptAddr);
  end;
end;

procedure TTestResult.StartTest(ATest: TTest);
var
  i: Integer;
begin
  FRunTests := FRunTests + ATest.CountTestCases;
  for i := 0 to High(FListeners) do
    FListeners[i].StartTest(ATest);
end;

function TTestResult.WasSuccessful: Boolean;
begin
  Result := (FErrors.Count = 0) and (FFailures.Count = 0);
end;

procedure TTestResult.StartTestSuite(ATestSuite: TTestSuite);
var
  i: Integer;
begin
  for i := 0 to High(FListeners) do
    FListeners[i].StartTestSuite(ATestSuite);
end;

procedure TTestResult.EndTestSuite(ATestSuite: TTestSuite);
var
  i: Integer;
begin
  for i := 0 to High(FListeners) do
    FListeners[i].EndTestSuite(ATestSuite);
end;

initialization
  TTestCase.CheckAssertCalled := False;
end.
