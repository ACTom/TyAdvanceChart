{ The console test runner of the Delphi stand-in of fpcunit (delphi/tests/fpcunit/fpcunit.pas says what that
  is and why): the options and the output of the Lazarus test runner (tests/tyadvchart_tests.lpr, FPC's
  consoletestrunner), so that the same scripts read both. A program calls RunTestsMain as its body.

  Follows, of FPC 3.2.2's packages/fcl-fpcunit/src/:
  - consoletestrunner.pas, TTestRunner: the options -l/--list, -a/--all, --suite=NAME, --format=FMT,
    -p/--progress, --skiptiming, --sparse, --no-addresses, --file=NAME, -h/--help; no option prints the
    usage (exit code 1). --suite takes a name or a comma-separated list of names, each a registered suite,
    or a suite and a test as Suite.Test, found as FPC's FindTest finds them; more than one test runs under
    a suite named SuiteList, a single one on its own, none prints 'No tests selected.'. The exit code is
    FPC's: 1 when a test failed, 2 when one raised an error, 3 for both, else 0. The progress writer
    ('.', 'F', 'E' with --progress) and the empty line it writes at the end are FPC's.
  - plaintestreport.pas and fpcunitreport.pas, TPlainResultsWriter and TCustomResultsWriter: the plain report
    (a line per suite with its time and its numbers, a line per test with its time and, for a test that
    did not pass, its failure, error or ignored message, then the numbers of run tests, errors and failures
    and the lists of errors, failures and ignored tests). An error's address is printed as FPC prints it
    for a program without debug information (fpcunit.pas).
  - xmltestreport.pp's GetSuiteAsXML and plaintestreport.pas' GetSuiteAsPlain for --list (XML by default,
    as FPC's; with --format=plain or plainnotiming, FPC's plain list).
  Not done: the XML and LaTeX result reports. --format=xml or latex is refused for a run; without --format a
  run writes the plain report, where FPC's default is XML (the Lazarus runner's scripts always ask for
  plain). --stylesheet and the defaults file (testdefaults.ini, FPCUNITCONFIG) are not read. Where FPC
  keeps only the last --suite option, this runner runs the tests of every --suite option given, in order.
  Its own, for scripts/delphi-probe.py --tests:
  - TY_FP_MASK_FPC=1 unmasks invalid operation, division by zero and overflow before anything runs, as an
    FPC program starts (Delphi starts with all six floating-point exceptions masked), and says so on
    standard error.
  - TY_RUNNER_TRACE=1 prints 'start <suite>.<test>' on standard error before each test starts.
  - Standard output and standard error are UTF-8, as an FPC program writes its strings' bytes. }
unit tyconsolerunner;

interface

{ The body of a test program: reads the options, lists or runs the registered tests, sets ExitCode. }
procedure RunTestsMain;

implementation

uses
  SysUtils, Classes, Math, DateUtils, fpcunit, testregistry, testutils;

type
  TFormat = (fPlain, fLatex, fXML, fPlainNoTiming);
  TRunMode = (rmUnknown, rmList, rmSuite, rmAll);

  TTestResultOption = (ttoSkipAddress, ttoSkipExceptionMessage, ttoErrorsOnly);
  TTestResultOptions = set of TTestResultOption;

  { consoletestrunner.pas }
  TProgressWriter = class(TNoRefCountObject, ITestListener)
  private
    FFailed: Integer;
    FIgnored: Integer;
    FErrors: Integer;
    FQuiet: Boolean;
    FSuccess: Boolean;
    procedure WriteChar(c: Char);
  public
    constructor Create(AQuiet: Boolean);
    destructor Destroy; override;
    function GetExitCode: Integer;
    procedure AddFailure(ATest: TTest; AFailure: TTestFailure);
    procedure AddError(ATest: TTest; AError: TTestFailure);
    procedure StartTest(ATest: TTest);
    procedure EndTest(ATest: TTest);
    procedure StartTestSuite(ATestSuite: TTestSuite);
    procedure EndTestSuite(ATestSuite: TTestSuite);
  end;

  { consoletestrunner.pas: a suite of tests found elsewhere, which it does not free }
  TDecoratorTestSuite = class(TTestSuite)
  public
    destructor Destroy; override;
  end;

  { fpcunitreport.pas }
  TSuiteResults = class(TObject)
  public
    Runs: Integer;
    Failures: Integer;
    Errors: Integer;
    Ignores: Integer;
    StartTime: TDateTime;
  end;

  { fpcunitreport.pas' TCustomResultsWriter with plaintestreport.pas' TPlainResultsWriter }
  TPlainResultsWriter = class(TNoRefCountObject, ITestListener)
  private
    FLevel: Integer;
    FCount: Integer;
    FSkipTiming: Boolean;
    FSparse: Boolean;
    FTestTime: TDateTime;
    FFileName: string;
    FSuiteResults: TList;
    FTestResultOptions: TTestResultOptions;
    FDoc: TStringList;
    FSuiteHeaderIdx: TList;
    FTempFailure: TTestFailure;
    function TimeFormat(ATiming: TDateTime): string;
    function LastResults: TSuiteResults;
    procedure WriteTestFooter(ATest: TTest; ALevel: Integer; ATiming: TDateTime);
    procedure WriteSuiteHeader(ATestSuite: TTestSuite; ALevel: Integer);
    procedure WriteSuiteFooter(ATestSuite: TTestSuite; ALevel: Integer; ATiming: TDateTime;
      ANumRuns, ANumErrors, ANumFailures, ANumIgnores: Integer);
  public
    constructor Create;
    destructor Destroy; override;
    procedure SetSkipAddressInfo(AValue: Boolean);
    procedure SetSparse(AValue: Boolean);
    procedure WriteResult(aResult: TTestResult);
    procedure AddFailure(ATest: TTest; AFailure: TTestFailure);
    procedure AddError(ATest: TTest; AError: TTestFailure);
    procedure StartTest(ATest: TTest);
    procedure EndTest(ATest: TTest);
    procedure StartTestSuite(ATestSuite: TTestSuite);
    procedure EndTestSuite(ATestSuite: TTestSuite);
    property FileName: string read FFileName write FFileName;
    property SkipTiming: Boolean read FSkipTiming write FSkipTiming;
  end;

  { TY_RUNNER_TRACE=1 }
  TTraceWriter = class(TNoRefCountObject, ITestListener)
  public
    procedure AddFailure(ATest: TTest; AFailure: TTestFailure);
    procedure AddError(ATest: TTest; AError: TTestFailure);
    procedure StartTest(ATest: TTest);
    procedure EndTest(ATest: TTest);
    procedure StartTestSuite(ATestSuite: TTestSuite);
    procedure EndTestSuite(ATestSuite: TTestSuite);
  end;

var
  FormatParam: TFormat;
  FormatGiven: Boolean;
  FileNameParam: string;
  ShowProgress: Boolean;
  SkipTimingParam: Boolean;
  SparseParam: Boolean;
  SkipAddressInfo: Boolean;
  SuiteParam: string;
  RunMode: TRunMode;

{ ---- TProgressWriter ---- }

procedure TProgressWriter.WriteChar(c: Char);
begin
  Write(c);
  Flush(Output);
end;

constructor TProgressWriter.Create(AQuiet: Boolean);
begin
  inherited Create;
  FQuiet := AQuiet;
end;

destructor TProgressWriter.Destroy;
begin
  WriteLn;
  inherited Destroy;
end;

function TProgressWriter.GetExitCode: Integer;
begin
  Result := Ord(FFailed <> 0);
  if FErrors <> 0 then
    Result := Result or 2;
end;

procedure TProgressWriter.AddFailure(ATest: TTest; AFailure: TTestFailure);
begin
  FSuccess := False;
  if AFailure.IsIgnoredTest then
    Inc(FIgnored)
  else
    Inc(FFailed);
  if not FQuiet then
    WriteChar('F');
end;

procedure TProgressWriter.AddError(ATest: TTest; AError: TTestFailure);
begin
  FSuccess := False;
  Inc(FErrors);
  if not FQuiet then
    WriteChar('E');
end;

procedure TProgressWriter.StartTest(ATest: TTest);
begin
  FSuccess := True;
end;

procedure TProgressWriter.EndTest(ATest: TTest);
begin
  if FSuccess and not FQuiet then
    WriteChar('.');
end;

procedure TProgressWriter.StartTestSuite(ATestSuite: TTestSuite);
begin
end;

procedure TProgressWriter.EndTestSuite(ATestSuite: TTestSuite);
begin
end;

{ ---- TDecoratorTestSuite ---- }

destructor TDecoratorTestSuite.Destroy;
begin
  OwnsTests := False;
  inherited Destroy;
end;

{ ---- TTraceWriter ---- }

procedure TTraceWriter.AddFailure(ATest: TTest; AFailure: TTestFailure);
begin
end;

procedure TTraceWriter.AddError(ATest: TTest; AError: TTestFailure);
begin
end;

procedure TTraceWriter.StartTest(ATest: TTest);
begin
  WriteLn(ErrOutput, 'start ', ATest.TestSuiteName, '.', ATest.TestName);
  Flush(ErrOutput);
end;

procedure TTraceWriter.EndTest(ATest: TTest);
begin
end;

procedure TTraceWriter.StartTestSuite(ATestSuite: TTestSuite);
begin
end;

procedure TTraceWriter.EndTestSuite(ATestSuite: TTestSuite);
begin
end;

{ ---- TPlainResultsWriter ---- }

constructor TPlainResultsWriter.Create;
begin
  inherited Create;
  FLevel := -1;
  FCount := 1;
  FSuiteResults := TList.Create;
  FDoc := TStringList.Create;
  FSuiteHeaderIdx := TList.Create;
  FTempFailure := nil;
end;

destructor TPlainResultsWriter.Destroy;
begin
  FreeObjects(FSuiteResults);
  FSuiteResults.Free;
  FDoc.Free;
  FSuiteHeaderIdx.Free;
  inherited Destroy;
end;

procedure TPlainResultsWriter.SetSkipAddressInfo(AValue: Boolean);
begin
  if AValue then
    Include(FTestResultOptions, ttoSkipAddress)
  else
    Exclude(FTestResultOptions, ttoSkipAddress);
end;

procedure TPlainResultsWriter.SetSparse(AValue: Boolean);
begin
  FSparse := AValue;
  if AValue then
    FTestResultOptions := FTestResultOptions + [ttoSkipExceptionMessage, ttoErrorsOnly]
  else
    FTestResultOptions := FTestResultOptions - [ttoSkipExceptionMessage, ttoErrorsOnly];
end;

function TPlainResultsWriter.LastResults: TSuiteResults;
begin
  Result := TSuiteResults(FSuiteResults[FSuiteResults.Count - 1]);
end;

function TPlainResultsWriter.TimeFormat(ATiming: TDateTime): string;
var
  M: Int64;
begin
  Result := 'ss.zzz';
  M := MinutesBetween(ATiming, 0);
  if M > 60 then
    Result := 'hh:mm:' + Result
  else if M > 1 then
    Result := 'mm:' + Result;
end;

procedure TPlainResultsWriter.StartTest(ATest: TTest);
begin
  FTestTime := Now;
end;

procedure TPlainResultsWriter.EndTest(ATest: TTest);
var
  i: Integer;
begin
  Inc(FCount);
  FTestTime := Now - FTestTime;
  for i := 0 to FSuiteResults.Count - 1 do
    Inc(TSuiteResults(FSuiteResults[i]).Runs);
  WriteTestFooter(ATest, FLevel, FTestTime);
end;

procedure TPlainResultsWriter.StartTestSuite(ATestSuite: TTestSuite);
var
  r: TSuiteResults;
begin
  Inc(FLevel);
  WriteSuiteHeader(ATestSuite, FLevel);
  r := TSuiteResults.Create;
  FSuiteResults.Add(r);
  r.StartTime := Now;
end;

procedure TPlainResultsWriter.EndTestSuite(ATestSuite: TTestSuite);
var
  r: TSuiteResults;
begin
  r := LastResults;
  WriteSuiteFooter(ATestSuite, FLevel, Now - r.StartTime, r.Runs, r.Errors, r.Failures, r.Ignores);
  r.Free;
  FSuiteResults.Delete(FSuiteResults.Count - 1);
  Dec(FLevel);
end;

procedure TPlainResultsWriter.AddFailure(ATest: TTest; AFailure: TTestFailure);
var
  i: Integer;
begin
  for i := 0 to FSuiteResults.Count - 1 do
    if AFailure.IsIgnoredTest then
      Inc(TSuiteResults(FSuiteResults[i]).Ignores)
    else
      Inc(TSuiteResults(FSuiteResults[i]).Failures);
  FTempFailure := AFailure;
end;

procedure TPlainResultsWriter.AddError(ATest: TTest; AError: TTestFailure);
var
  i: Integer;
begin
  for i := 0 to FSuiteResults.Count - 1 do
    Inc(TSuiteResults(FSuiteResults[i]).Errors);
  FTempFailure := AError;
end;

procedure TPlainResultsWriter.WriteTestFooter(ATest: TTest; ALevel: Integer; ATiming: TDateTime);
var
  S: string;
begin
  S := '  ' + StringOfChar(' ', ALevel * 2);
  if not SkipTiming then
    S := S + FormatDateTime(TimeFormat(ATiming), ATiming) + '  ';
  S := S + ATest.TestName;
  if Assigned(FTempFailure) or not FSparse then
    FDoc.Add(S);
  if Assigned(FTempFailure) then
  begin
    if not FTempFailure.IsFailure then
    begin
      FDoc[FDoc.Count - 1] := FDoc[FDoc.Count - 1] + '  Error: ' + FTempFailure.ExceptionClassName;
      FDoc.Add(StringOfChar(' ', ALevel * 2) + '    Exception:   ' + FTempFailure.ExceptionMessage);
      FDoc.Add(StringOfChar(' ', ALevel * 2) + '    at ' + FTempFailure.LocationInfo);
    end
    else if FTempFailure.IsIgnoredTest then
      FDoc[FDoc.Count - 1] := FDoc[FDoc.Count - 1] + '  Ignored test: ' + FTempFailure.ExceptionMessage
    else
    begin
      FDoc[FDoc.Count - 1] := FDoc[FDoc.Count - 1] + '  Failed: ' + FTempFailure.ExceptionMessage;
      FDoc.Add(StringOfChar(' ', ALevel * 2) + '    Exception:   ' + FTempFailure.ExceptionMessage);
      FDoc.Add(StringOfChar(' ', ALevel * 2) + '    at ' + FTempFailure.LocationInfo);
    end;
  end;
  FTempFailure := nil;
end;

procedure TPlainResultsWriter.WriteSuiteHeader(ATestSuite: TTestSuite; ALevel: Integer);
begin
  FDoc.Add(StringOfChar(' ', ALevel * 2) + ATestSuite.TestName);
  FSuiteHeaderIdx.Add(Pointer(FDoc.Count - 1));
end;

procedure TPlainResultsWriter.WriteSuiteFooter(ATestSuite: TTestSuite; ALevel: Integer; ATiming: TDateTime;
  ANumRuns, ANumErrors, ANumFailures, ANumIgnores: Integer);
var
  idx: Integer;
  S: string;
begin
  idx := Integer(IntPtr(FSuiteHeaderIdx[FSuiteHeaderIdx.Count - 1]));
  S := '';
  if not SkipTiming then
    S := ' Time:' + FormatDateTime(TimeFormat(ATiming), ATiming);
  S := S + ' N:' + IntToStr(ANumRuns) + ' E:' + IntToStr(ANumErrors) + ' F:' + IntToStr(ANumFailures) +
    ' I:' + IntToStr(ANumIgnores);
  FDoc[idx] := FDoc[idx] + S;
  FSuiteHeaderIdx.Delete(FSuiteHeaderIdx.Count - 1);
end;

{ plaintestreport.pas' TestResultAsPlain }
function TestResultAsPlain(aTestResult: TTestResult; Options: TTestResultOptions): string;
var
  R: string;

  procedure WriteFailure(F: TTestFailure; SkipAddress: Boolean = False);
  begin
    R := R + '    Message:           ' + F.AsString + sLineBreak;
    R := R + '    Exception class:   ' + F.ExceptionClassName + sLineBreak;
    if not (ttoSkipExceptionMessage in Options) then
      R := R + '    Exception message: ' + F.ExceptionMessage + sLineBreak;
    if not (SkipAddress or (ttoSkipAddress in Options)) then
      R := R + '        at ' + F.LocationInfo + sLineBreak;
  end;

var
  i: Integer;
begin
  R := 'Number of run tests: ' + IntToStr(aTestResult.RunTests) + sLineBreak;
  R := R + 'Number of errors:    ' + IntToStr(aTestResult.NumberOfErrors) + sLineBreak;
  R := R + 'Number of failures:  ' + IntToStr(aTestResult.NumberOfFailures);
  if aTestResult.NumberOfErrors <> 0 then
  begin
    R := R + sLineBreak;
    R := R + sLineBreak;
    R := R + 'List of errors:';
    for i := 0 to aTestResult.Errors.Count - 1 do
    begin
      R := R + sLineBreak;
      R := R + '  Error: ' + sLineBreak;
      WriteFailure(TTestFailure(aTestResult.Errors.Items[i]));
    end;
  end;
  if aTestResult.NumberOfFailures <> 0 then
  begin
    R := R + sLineBreak;
    R := R + sLineBreak;
    R := R + 'List of failures:' + sLineBreak;
    for i := 0 to aTestResult.Failures.Count - 1 do
    begin
      R := R + '  Failure: ' + sLineBreak;
      WriteFailure(TTestFailure(aTestResult.Failures.Items[i]));
    end;
  end;
  if aTestResult.NumberOfIgnoredTests <> 0 then
  begin
    R := R + sLineBreak;
    R := R + sLineBreak;
    R := R + 'List of ignored tests:' + sLineBreak;
    for i := 0 to aTestResult.IgnoredTests.Count - 1 do
    begin
      R := R + '  Ignored test: ' + sLineBreak;
      WriteFailure(TTestFailure(aTestResult.IgnoredTests.Items[i]), True);
    end;
  end;
  Result := R + sLineBreak;
end;

procedure TPlainResultsWriter.WriteResult(aResult: TTestResult);
var
  f: TextFile;
begin
  FDoc.Add('');
  FDoc.Add(TestResultAsPlain(aResult, FTestResultOptions));
  if FFileName = '' then
    WriteLn(FDoc.Text)
  else
  begin
    AssignFile(f, FFileName);
    Rewrite(f);
    SetTextCodePage(f, 65001);
    WriteLn(f, FDoc.Text);
    CloseFile(f);
  end;
end;

{ ---- the lists of tests ---- }

{ FPC's XML writer's escapes in an attribute value }
function XmlAttr(const S: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(S) do
    case S[i] of
      '<': Result := Result + '&lt;';
      '>': Result := Result + '&gt;';
      '"': Result := Result + '&quot;';
      '&': Result := Result + '&amp;';
      #9: Result := Result + '&#x9;';
      #10: Result := Result + '&#xA;';
      #13: Result := Result + '&#xD;';
    else
      Result := Result + S[i];
    end;
end;

{ xmltestreport.pp's TestSuiteAsXML, written as FPC's XML writer writes the document: a suite with tests
  is a Suite element (the root suite, which has no name, adds its children to the parent instead), a test
  an empty Test element; two blanks of indentation per level. Every Suite element has children. }
procedure AddSuiteAsXml(ALines: TStrings; ATest: TTest; const AIndent: string);
var
  i: Integer;
begin
  if ATest.GetChildTestCount > 0 then
  begin
    if ATest.TestName = '' then
      for i := 0 to ATest.GetChildTestCount - 1 do
        AddSuiteAsXml(ALines, ATest.GetChildTest(i), AIndent)
    else
    begin
      ALines.Add(AIndent + '<Suite Name="' + XmlAttr(ATest.TestName) + '">');
      for i := 0 to ATest.GetChildTestCount - 1 do
        AddSuiteAsXml(ALines, ATest.GetChildTest(i), AIndent + '  ');
      ALines.Add(AIndent + '</Suite>');
    end;
  end
  else
    ALines.Add(AIndent + '<Test name="' + XmlAttr(ATest.TestName) + '"/>');
end;

function GetSuiteAsXml(ASuite: TTestSuite): string;
var
  lines: TStringList;
begin
  lines := TStringList.Create;
  try
    lines.Add('<?xml version="1.0" encoding="utf-8"?>');
    lines.Add('<TestSuites>');
    AddSuiteAsXml(lines, ASuite, '  ');
    lines.Add('</TestSuites>');
    Result := lines.Text;
  finally
    lines.Free;
  end;
end;

{ plaintestreport.pas' DoTestSuiteAsPlain and GetSuiteAsPlain }
function DoTestSuiteAsPlain(ASuite: TTest; Prefix: string): string;
var
  i: Integer;
begin
  Result := '';
  if ASuite.TestSuiteName <> '' then
  begin
    Prefix := '  ' + Prefix;
    Prefix := Prefix + ASuite.TestSuiteName + '.';
  end;
  if ASuite.TestName <> '' then
    Result := Prefix + ASuite.TestName + sLineBreak;
  for i := 0 to ASuite.GetChildTestCount - 1 do
    Result := Result + DoTestSuiteAsPlain(ASuite.GetChildTest(i), Prefix);
end;

function GetSuiteAsPlain(ASuite: TTestSuite): string;
begin
  Result := '';
  if ASuite <> nil then
    Result := 'TestSuites: ' + sLineBreak + DoTestSuiteAsPlain(ASuite, '');
end;

{ ---- the runner ---- }

procedure Usage;
begin
  WriteLn(ExtractFileName(ParamStr(0)));
  WriteLn('0.3');
  WriteLn;
  WriteLn('Usage: ');
  WriteLn('  --format=FMT        Select output format. FMT is one of:');
  WriteLn('    plain            output as plain ASCII source');
  WriteLn('    plainnotiming    output as plain ASCII source, skip timings');
  WriteLn('    xml              the list of tests as XML (the default for --list; results: plain)');
  WriteLn('  --skiptiming              Do not output timings (useful for diffs of testruns)');
  WriteLn('  --sparse                  Produce Less output (errors/failures only)');
  WriteLn('  --no-addresses            Do not display address info');
  WriteLn('  --file=<filename>         output results to file');
  WriteLn;
  WriteLn('  -l or --list              show a list of registered tests');
  WriteLn('  -a or --all               run all tests');
  WriteLn('  -p or --progress          show progress');
  WriteLn('  --suite=MyTestSuiteName   run single test suite class');
  WriteLn;
  WriteLn('Environment: TY_FP_MASK_FPC=1 unmasks the floating-point exceptions FPC unmasks;');
  WriteLn('TY_RUNNER_TRACE=1 names each test on standard error before it runs.');
end;

function StrToFormat(const S: string): TFormat;
begin
  if LowerCase(S) = 'latex' then
    Result := fLatex
  else if LowerCase(S) = 'plain' then
    Result := fPlain
  else if LowerCase(S) = 'plainnotiming' then
    Result := fPlainNoTiming
  else if LowerCase(S) = 'xml' then
    Result := fXML
  else
    raise EConvertError.CreateFmt('Not a valid output format : "%s"', [S]);
end;

{ consoletestrunner.pas' CheckOptions and ParseOptions in one: an empty result when every option is known }
function ParseOptions(out AShowUsage: Boolean): string;
var
  i, p: Integer;
  a, name, value: string;
  hasValue, help, hasAll, hasList, hasSuite: Boolean;
begin
  Result := '';
  AShowUsage := False;
  help := False;
  hasAll := False;
  hasList := False;
  hasSuite := False;
  SuiteParam := '';
  for i := 1 to ParamCount do
  begin
    a := ParamStr(i);
    if Copy(a, 1, 2) = '--' then
    begin
      p := Pos('=', a);
      hasValue := p > 0;
      if hasValue then
      begin
        name := LowerCase(Copy(a, 3, p - 3));
        value := Copy(a, p + 1, MaxInt);
      end
      else
      begin
        name := LowerCase(Copy(a, 3, MaxInt));
        value := '';
      end;
      if name = 'all' then
        hasAll := True
      else if name = 'list' then
        hasList := True
      else if name = 'progress' then
        ShowProgress := True
      else if name = 'help' then
        help := True
      else if name = 'skiptiming' then
        SkipTimingParam := True
      else if name = 'sparse' then
        SparseParam := True
      else if name = 'no-addresses' then
        SkipAddressInfo := True
      else if name = 'suite' then
      begin
        if SuiteParam <> '' then
          SuiteParam := SuiteParam + ',';
        SuiteParam := SuiteParam + value;
        hasSuite := True;
      end
      else if name = 'format' then
      begin
        FormatParam := StrToFormat(value);
        FormatGiven := True;
      end
      else if name = 'file' then
        FileNameParam := value
      else
        Exit(Format('Invalid option at position %d: "%s"', [i, a]));
      if hasValue and not ((name = 'suite') or (name = 'format') or (name = 'file')) then
        Exit(Format('Option at position %d does not allow an argument: %s', [i, a]));
    end
    else if (Length(a) = 2) and (a[1] = '-') then
    begin
      case a[2] of
        'a': hasAll := True;
        'l': hasList := True;
        'h': help := True;
        'p': ShowProgress := True;
      else
        Exit(Format('Invalid option at position %d: "%s"', [i, a]));
      end;
    end
    else
      Exit(Format('Invalid option at position %d: "%s"', [i, a]));
  end;
  { FPC: --suite wins over --all, --all over --list }
  if hasSuite then
    RunMode := rmSuite
  else if hasAll then
    RunMode := rmAll
  else if hasList then
    RunMode := rmList
  else
    RunMode := rmUnknown;
  AShowUsage := help or (ParamCount = 0);
  if not help and (ParamCount = 0) then
    ExitCode := 1;
end;

procedure DoTestRun(ATest: TTest);
var
  resultsWriter: TPlainResultsWriter;
  progressWriter: TProgressWriter;
  traceWriter: TTraceWriter;
  testResult: TTestResult;
begin
  if FormatGiven and not (FormatParam in [fPlain, fPlainNoTiming]) then
    raise EConvertError.Create('this runner writes its results as plain text only (--format=plain)');
  progressWriter := nil;
  resultsWriter := nil;
  traceWriter := nil;
  testResult := TTestResult.Create;
  try
    if GetEnvironmentVariable('TY_RUNNER_TRACE') = '1' then
    begin
      traceWriter := TTraceWriter.Create;
      testResult.AddListener(traceWriter);
    end;
    progressWriter := TProgressWriter.Create(not ShowProgress);
    testResult.AddListener(progressWriter);
    resultsWriter := TPlainResultsWriter.Create;
    resultsWriter.SkipTiming := SkipTimingParam or (FormatParam = fPlainNoTiming);
    resultsWriter.SetSparse(SparseParam);
    resultsWriter.SetSkipAddressInfo(SkipAddressInfo);
    resultsWriter.FileName := FileNameParam;
    testResult.AddListener(resultsWriter);
    ATest.Run(testResult);
    resultsWriter.WriteResult(testResult);
  finally
    if Assigned(progressWriter) then
      ExitCode := progressWriter.GetExitCode;
    testResult.Free;
    resultsWriter.Free;
    progressWriter.Free;
    traceWriter.Free;
  end;
end;

procedure RunSuite;
var
  I, P: Integer;
  S, TN: string;
  TS: TDecoratorTestSuite;
  T: TTest;
begin
  S := SuiteParam;
  if S = '' then
    for I := 0 to GetTestRegistry.ChildTestCount - 1 do
      WriteLn(GetTestRegistry[I].TestName)
  else
  begin
    TS := TDecoratorTestSuite.Create('SuiteList');
    try
      while S <> '' do
      begin
        P := Pos(',', S);
        if P = 0 then
          P := Length(S) + 1;
        TN := Copy(S, 1, P - 1);
        Delete(S, 1, P);
        if TN <> '' then
        begin
          T := GetTestRegistry.FindTest(TN);
          if Assigned(T) then
            TS.AddTest(T);
        end;
      end;
      if TS.CountTestCases > 1 then
        DoTestRun(TS)
      else if TS.CountTestCases = 1 then
        DoTestRun(TS[0])
      else
        WriteLn('No tests selected.');
    finally
      TS.Free;
    end;
  end;
end;

procedure ShowTestList;
begin
  if FormatParam in [fPlain, fPlainNoTiming] then
    Write(GetSuiteAsPlain(GetTestRegistry))
  else if FormatParam = fLatex then
    raise EConvertError.Create('this runner lists the tests as XML or plain text only')
  else
    Write(GetSuiteAsXml(GetTestRegistry));
end;

procedure RunTestsMain;
var
  err: string;
  showUsage: Boolean;
begin
  SetTextCodePage(Output, 65001);
  SetTextCodePage(ErrOutput, 65001);
  if GetEnvironmentVariable('TY_FP_MASK_FPC') = '1' then
  begin
    SetExceptionMask([exDenormalized, exUnderflow, exPrecision]);
    WriteLn(ErrOutput, 'TY_FP_MASK_FPC=1: invalid operation, division by zero and overflow unmasked, as an ' +
      'FPC program starts');
  end;
  FormatParam := fXML;
  try
    err := ParseOptions(showUsage);
    if err <> '' then
    begin
      WriteLn(err);
      Exit;
    end;
    if showUsage then
    begin
      Usage;
      Exit;
    end;
    case RunMode of
      rmList: ShowTestList;
      rmSuite: RunSuite;
      rmAll: DoTestRun(GetTestRegistry);
    else
      Usage;
    end;
  except
    on E: Exception do
    begin
      WriteLn(E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end;

end.
