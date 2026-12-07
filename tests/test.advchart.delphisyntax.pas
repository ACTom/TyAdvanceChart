unit test.advchart.delphisyntax;
{ Counts, in the chart's sources, the constructs Delphi's parser rejects, and pins today's
  counts. Each phase-1a rewrite task changes the one constant of its construct to 0 first (the
  test goes red), rewrites the sources (green), and commits. "In code" means in the result of
  TyPasCodeOnly: nothing inside a comment, a directive or a string counts. Names match whole
  words, ignoring case. A failure lists the first five places as file:line.
  The rules of the syntax read the neutral test set as well (NeutralTestSet: the units of tests/
  and tests/support/ that include tyadvchart.tests.inc, which run under Delphi too); the rules of
  the run-time library's math and number text do not, as those tests call the library on purpose. }
{$I tyadvchart.tests.inc}
interface
uses
  Classes, SysUtils, fpcunit, testregistry, test.support.rtl, test.pascalscan;

const
  // The expected counts. Edit these, nothing else, to ratchet.
  ExpNestedBraceComments = 0;
  ExpObjFpcMode = 0;
  ExpFpcTypeNames = 0;
  ExpStringCaseLabels = 0;
  ExpCompoundAssignments = 0;
  ExpFpcOnlyKeywords = 0;
  ExpBarePushPop = 0;
  ExpConditionalSymbols = 0;
  ExpFpcOnlyNames = 0;
  ExpFloatCastsOfNonLiterals = 0;
  ExpFinalizationWithoutInitialization = 0;
  ExpLoneHighByteEscapes = 0;
  ExpRtlMathCalls = 0;
  ExpRtlNumberText = 0;
  ExpNeutralTestLoadCalls = 0;
  ExpUntypedFloatConstants = 0;
  // Load fails when it finds fewer units than this under source/ (114 when the census was written,
  // 115 since tyControls.AdvanceChart.NativeStr was added, 116 since tyControls.AdvanceChart.HashList,
  // 117 since tyControls.NumberText).
  MinSourceUnits = 117;
  // TestTheNeutralTestSetIsComplete fails when the neutral test set holds fewer units than this
  // (the 53 test units that compile under Delphi, and test.support.rtl, when the set was made).
  MinNeutralTestUnits = 54;
  // CopyAndDelphiUnits fails when delphi/core/units/ holds fewer units than this (the 20 units of the
  // core copy when TestUntypedFloatConstants started to read them).
  MinCopyUnits = 20;
  // ... and when delphi/painter/ and delphi/chart/ hold fewer than these (the 7 units of the Delphi painter
  // and the 2 Delphi sides of the chart's own units when the rule started to read them).
  MinPainterUnits = 7;
  MinChartUnits = 2;

type
  TPascalScanTest = class(TTestCase)
  published
    procedure TestSplitsCodeStringComment;
    procedure TestBraceCommentNests;
    procedure TestDirectiveIsNotComment;
    procedure TestParenCommentKeepsBraces;
    procedure TestDoubledQuote;
    procedure TestCodeOnlyKeepsLength;
  end;

  TAdvChartDelphiSyntaxTest = class(TTestCase)
  published
    procedure TestNestedBraceComments;
    procedure TestObjFpcMode;
    procedure TestFpcTypeNames;
    procedure TestStringCaseLabels;
    procedure TestCompoundAssignments;
    procedure TestFpcOnlyKeywords;
    procedure TestBarePushPop;
    procedure TestConditionalSymbols;
    procedure TestFpcOnlyNames;
    procedure TestFloatCastOperands;
    procedure TestUntypedFloatConstants;
    procedure TestFinalizationHasInitialization;
    procedure TestOptionLinksLazUtf8;
    procedure TestHighByteEscapesComeInRuns;
    procedure TestFloatPrecisionSwitches;
    procedure TestRtlMathFunctions;
    procedure TestRtlNumberText;
    procedure TestNeutralTestsReadFilesAsUtf8;
    procedure TestTheNeutralTestSetIsComplete;
    procedure TestTheDelphiRunnerListsTheSet;
  end;

implementation

procedure TPascalScanTest.TestSplitsCodeStringComment;
var
  s: TTyPasSegs;
begin
  s := TyPasScan('a := ''x{y}''; // {z' + #10 + 'b');
  AssertEquals('segments', 5, Length(s));
  AssertTrue(s[0].Kind = pskCode);
  AssertTrue(s[1].Kind = pskString);
  AssertTrue(s[2].Kind = pskCode);
  AssertTrue(s[3].Kind = pskLineComment);
  AssertTrue(s[4].Kind = pskCode);
  AssertEquals('string length', 6, s[1].Len);
  AssertEquals('string start', 6, s[1].Start);
  AssertEquals('line of the code segment that starts at the line end', 1, s[4].Line);
  AssertEquals('line of a comment on line 2', 2, TyPasScan('a' + #10 + '{x}')[1].Line);
end;

procedure TPascalScanTest.TestBraceCommentNests;
var
  s: TTyPasSegs;
begin
  s := TyPasScan('{ a { b } c } x');
  AssertEquals('segments', 2, Length(s));
  AssertTrue(s[0].Kind = pskBraceComment);
  AssertEquals(13, s[0].Len);
  AssertTrue(s[0].Nested);
  AssertTrue(s[1].Kind = pskCode);
end;

procedure TPascalScanTest.TestDirectiveIsNotComment;
var
  s: TTyPasSegs;
begin
  s := TyPasScan('{$IFDEF FPC}x{$ENDIF}');
  AssertEquals('segments', 3, Length(s));
  AssertTrue(s[0].Kind = pskDirective);
  AssertTrue(s[1].Kind = pskCode);
  AssertTrue(s[2].Kind = pskDirective);
end;

procedure TPascalScanTest.TestParenCommentKeepsBraces;
var
  s: TTyPasSegs;
begin
  s := TyPasScan('(* a { b *) x');
  AssertEquals('segments', 2, Length(s));
  AssertTrue(s[0].Kind = pskParenComment);
  AssertFalse(s[0].Nested);
  AssertEquals(11, s[0].Len);
  AssertTrue(s[1].Kind = pskCode);
end;

procedure TPascalScanTest.TestDoubledQuote;
var
  s: TTyPasSegs;
begin
  // 'it''s' and '''' with a space between (without it they would read as one string)
  s := TyPasScan('''it''''s'' ' + '''''''''');
  AssertEquals('segments', 3, Length(s));
  AssertTrue(s[0].Kind = pskString);
  AssertTrue(s[1].Kind = pskCode);
  AssertTrue(s[2].Kind = pskString);
  AssertEquals(7, s[0].Len);
  AssertEquals(4, s[2].Len);
end;

procedure TPascalScanTest.TestCodeOnlyKeepsLength;
const
  Src = 'x{c}y''ab''//z';
begin
  AssertEquals('x   y''SS''   ', TyPasCodeOnly(Src));
  AssertEquals(Length(Src), Length(TyPasCodeOnly(Src)));
end;

{ ---- the sources, scanned once for the life of the process ---- }

type
  TSourceFile = class
    Name: string;
    Text: string;
    Code: string;
    Segs: TTyPasSegs;
    LineStarts: array of Integer;   // offset of the first character of each line
    Where: string;                  // the folder a failure names before Name: '' for source/
    InTestSet: Boolean;             // one of the neutral test set (AddNeutralTests)
    Header: string;                 // the directive a unit starts with, as DirectiveText gives it
  end;

var
  Files: TList = nil;
  TestSet: TList = nil;             // NeutralTestSet's
  AllFiles: TList = nil;            // SourceAndTests'
  CopyUnits: TList = nil;           // CopyAndDelphiUnits'

function ReadWhole(const AFileName: string): string;
begin
  Result := TyTestReadText(AFileName);
end;

function Lower(const S: string): string;
var
  i: Integer;
begin
  Result := S;
  for i := 1 to Length(Result) do
    if Result[i] in ['A'..'Z'] then
      Inc(Result[i], 32);
end;

function NoSpaces(const S: string): string;
var
  i, k: Integer;
begin
  SetLength(Result, Length(S));
  k := 0;
  for i := 1 to Length(S) do
    if not (S[i] in [' ', #9]) then
    begin
      Inc(k);
      Result[k] := S[i];
    end;
  SetLength(Result, k);
end;

{ Fills AFile's Segs, Code and LineStarts from its Text. }
procedure Prepare(AFile: TSourceFile);
var
  p, n: Integer;
begin
  AFile.Segs := TyPasScan(AFile.Text);
  AFile.Code := TyPasCodeOnly(AFile.Text);
  n := 1;
  for p := 1 to Length(AFile.Text) do
    if AFile.Text[p] = #10 then
      Inc(n);
  SetLength(AFile.LineStarts, n);
  AFile.LineStarts[0] := 1;
  n := 0;
  for p := 1 to Length(AFile.Text) do
    if AFile.Text[p] = #10 then
    begin
      Inc(n);
      AFile.LineStarts[n] := p + 1;
    end;
end;

{ Reads every .pas and .inc file under source/ into Files. The list is built aside and becomes
  Files only when it is complete and holds at least MinSourceUnits units: with every expected
  count at 0, an empty or partial list would let the tests pass on nothing. }
procedure Load;
const
  pat: array[0..1] of string = ('*.pas', '*.inc');
var
  list: TList;
  names: TStringList;
  sr: TSearchRec;
  dir: string;
  i, k, units: Integer;
  f: TSourceFile;
begin
  if Files <> nil then
    Exit;
  dir := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'source') + PathDelim;
  units := 0;
  list := TList.Create;
  names := TStringList.Create;
  try
    for k := 0 to 1 do
      if FindFirst(dir + pat[k], faAnyFile, sr) = 0 then
      begin
        repeat
          names.Add(sr.Name);
        until FindNext(sr) <> 0;
        FindClose(sr);
      end;
    names.Sort;
    for i := 0 to names.Count - 1 do
    begin
      f := TSourceFile.Create;
      f.Name := names[i];
      f.Header := '{$itycontrols.advancechart.compiler.inc}';
      f.Text := ReadWhole(dir + names[i]);
      Prepare(f);
      list.Add(f);
    end;
    for i := 0 to names.Count - 1 do
      if Lower(ExtractFileExt(names[i])) = '.pas' then
        Inc(units);
  except
    for i := 0 to list.Count - 1 do
      TSourceFile(list[i]).Free;
    list.Free;
    names.Free;
    raise;
  end;
  names.Free;
  if units < MinSourceUnits then
  begin
    for i := 0 to list.Count - 1 do
      TSourceFile(list[i]).Free;
    list.Free;
    TTestCase.Fail(Format('found %d units in %s, expected at least %d', [units, dir, MinSourceUnits]));
  end;
  Files := list;
end;

function FileAt(AIndex: Integer): TSourceFile;
begin
  Result := TSourceFile(Files[AIndex]);
end;

{ The files under source/ (Load). }
function SourceFiles: TList;
begin
  Load;
  Result := Files;
end;

function LineOf(AFile: TSourceFile; APos: Integer): Integer;
var
  lo, hi, mid: Integer;
begin
  lo := 0;
  hi := High(AFile.LineStarts);
  while lo < hi do
  begin
    mid := (lo + hi + 1) div 2;
    if AFile.LineStarts[mid] <= APos then
      lo := mid
    else
      hi := mid - 1;
  end;
  Result := lo + 1;
end;

function LineText(AFile: TSourceFile; ALine: Integer): string;
var
  a, b: Integer;
begin
  a := AFile.LineStarts[ALine - 1];
  b := a;
  while (b <= Length(AFile.Text)) and (AFile.Text[b] <> #10) do
    Inc(b);
  Result := Copy(AFile.Text, a, b - a);
end;

function LineHasIfdefFpc(AFile: TSourceFile; ALine: Integer): Boolean;
begin
  Result := Pos('{$ifdeffpc}', NoSpaces(Lower(LineText(AFile, ALine)))) > 0;
end;

function DirectiveText(AFile: TSourceFile; const ASeg: TTyPasSeg): string;
begin
  Result := NoSpaces(Lower(Copy(AFile.Text, ASeg.Start, ASeg.Len)));
end;

function IsIdentChar(C: Char): Boolean;
begin
  Result := C in ['A'..'Z', 'a'..'z', '0'..'9', '_'];
end;

{ True when ADirective, as DirectiveText gives it, includes tyadvchart.tests.inc from any folder. }
function IncludesTestsInc(const ADirective: string): Boolean;
const
  cName = 'tyadvchart.tests.inc}';
var
  arg, tail: string;
begin
  if Copy(ADirective, 1, 9) = '{$include' then
    arg := Copy(ADirective, 10, MaxInt)
  else if Copy(ADirective, 1, 3) = '{$i' then
    arg := Copy(ADirective, 4, MaxInt)
  else
    arg := '';
  tail := Copy(arg, Length(arg) - Length(cName), MaxInt);
  Result := (arg = cName) or (tail = '/' + cName) or (tail = '\' + cName);
end;

{ Adds to AList every .pas file of ADir that includes tyadvchart.tests.inc, sorted by name. AWhere
  is the folder a failure names before the file's name, AHeader the directive such a unit starts
  with. }
procedure AddNeutralTests(AList: TList; const ADir, AWhere, AHeader: string);
var
  names: TStringList;
  sr: TSearchRec;
  f: TSourceFile;
  i, k: Integer;
  member: Boolean;
begin
  names := TStringList.Create;
  try
    if FindFirst(ADir + '*.pas', faAnyFile, sr) = 0 then
    begin
      repeat
        names.Add(sr.Name);
      until FindNext(sr) <> 0;
      FindClose(sr);
    end;
    names.Sort;
    for i := 0 to names.Count - 1 do
    begin
      f := TSourceFile.Create;
      try
        f.Name := names[i];
        f.Where := AWhere;
        f.InTestSet := True;
        f.Header := AHeader;
        f.Text := ReadWhole(ADir + names[i]);
        member := False;
        // only a unit whose text names the include is scanned
        if Pos('tyadvchart.tests.inc', Lower(f.Text)) > 0 then
        begin
          Prepare(f);
          for k := 0 to High(f.Segs) do
            if (f.Segs[k].Kind = pskDirective) and IncludesTestsInc(DirectiveText(f, f.Segs[k])) then
              member := True;
        end;
      except
        f.Free;
        raise;
      end;
      if member then
        AList.Add(f)
      else
        f.Free;
    end;
  finally
    names.Free;
  end;
end;

{ The neutral test set: the units of tests/ and tests/support/ that include tyadvchart.tests.inc
  (they keep source/'s rules, may branch on FPC, and run under Delphi too), tests/ first, each
  folder sorted by name. Read once for the life of the process. A short set does not fail here, so
  that the rules still read source/: TestTheNeutralTestSetIsComplete checks its size. }
function NeutralTestSet: TList;
var
  list: TList;
  dir: string;
  i: Integer;
begin
  if TestSet = nil then
  begin
    dir := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'tests') + PathDelim;
    list := TList.Create;
    try
      AddNeutralTests(list, dir, 'tests/', '{$ityadvchart.tests.inc}');
      AddNeutralTests(list, dir + 'support' + PathDelim, 'tests/support/', '{$i../tyadvchart.tests.inc}');
    except
      for i := 0 to list.Count - 1 do
        TSourceFile(list[i]).Free;
      list.Free;
      raise;
    end;
    TestSet := list;
  end;
  Result := TestSet;
end;

{ The files the rules of the syntax read: those under source/ (Load), then the neutral test set. }
function SourceAndTests: TList;
var
  list: TList;
  i: Integer;
begin
  if AllFiles = nil then
  begin
    list := TList.Create;
    for i := 0 to SourceFiles.Count - 1 do
      list.Add(SourceFiles[i]);
    for i := 0 to NeutralTestSet.Count - 1 do
      list.Add(NeutralTestSet[i]);
    AllFiles := list;
  end;
  Result := AllFiles;
end;

{ Adds to AList every .pas file of ADir, sorted by name, whatever it includes; AWhere is the folder a
  failure names before the file's name. Returns how many it added. }
function AddUnitsOf(AList: TList; const ADir, AWhere: string): Integer;
var
  names: TStringList;
  sr: TSearchRec;
  f: TSourceFile;
  i: Integer;
begin
  Result := 0;
  names := TStringList.Create;
  try
    if FindFirst(ADir + '*.pas', faAnyFile, sr) = 0 then
    begin
      repeat
        names.Add(sr.Name);
      until FindNext(sr) <> 0;
      FindClose(sr);
    end;
    names.Sort;
    for i := 0 to names.Count - 1 do
    begin
      f := TSourceFile.Create;
      try
        f.Name := names[i];
        f.Where := AWhere;
        f.Text := ReadWhole(ADir + names[i]);
        Prepare(f);
      except
        f.Free;
        raise;
      end;
      AList.Add(f);
      Inc(Result);
    end;
  finally
    names.Free;
  end;
end;

{ The units dcc compiles with the chart that are neither under source/ nor tests: the core copy,
  delphi/core/units/, then the Delphi painter, delphi/painter/, and the Delphi sides of the chart's
  units that exist twice, delphi/chart/, each folder sorted by name. Read once for the life of the
  process. Only TestUntypedFloatConstants reads them; otherwise they keep TyControls' own rules (and
  the Delphi-only units name what only Delphi has). A folder with fewer units than MinCopyUnits,
  MinPainterUnits or MinChartUnits fails here, so that the rule does not pass on nothing. }
function CopyAndDelphiUnits: TList;
var
  list: TList;
  root, why: string;
  i, copied, painter, chart: Integer;
begin
  if CopyUnits = nil then
  begin
    root := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..') + PathDelim;
    list := TList.Create;
    try
      copied := AddUnitsOf(list, root + 'delphi' + PathDelim + 'core' + PathDelim + 'units' + PathDelim,
        'delphi/core/units/');
      painter := AddUnitsOf(list, root + 'delphi' + PathDelim + 'painter' + PathDelim, 'delphi/painter/');
      chart := AddUnitsOf(list, root + 'delphi' + PathDelim + 'chart' + PathDelim, 'delphi/chart/');
    except
      for i := 0 to list.Count - 1 do
        TSourceFile(list[i]).Free;
      list.Free;
      raise;
    end;
    why := '';
    if copied < MinCopyUnits then
      why := Format('found %d units in delphi/core/units/, expected at least %d', [copied, MinCopyUnits])
    else if painter < MinPainterUnits then
      why := Format('found %d units in delphi/painter/, expected at least %d', [painter, MinPainterUnits])
    else if chart < MinChartUnits then
      why := Format('found %d units in delphi/chart/, expected at least %d', [chart, MinChartUnits]);
    if why <> '' then
    begin
      for i := 0 to list.Count - 1 do
        TSourceFile(list[i]).Free;
      list.Free;
      TTestCase.Fail(why);
    end;
    CopyUnits := list;
  end;
  Result := CopyUnits;
end;

type
  { The places a construct was found. }
  TFinds = class
    Count: Integer;
    First: TStringList;
    // how many places First keeps (5 unless a test says otherwise)
    Limit: Integer;
    constructor Create;
    destructor Destroy; override;
    // AWhy, if given, follows the place in the failure message, for a test that checks several rules
    procedure Add(AFile: TSourceFile; ALine: Integer; const AWhy: string = '');
    procedure Check(const AWhat: string; AExpected: Integer);
  end;

constructor TFinds.Create;
begin
  inherited Create;
  First := TStringList.Create;
  Limit := 5;
end;

destructor TFinds.Destroy;
begin
  First.Free;
  inherited Destroy;
end;

procedure TFinds.Add(AFile: TSourceFile; ALine: Integer; const AWhy: string);
begin
  Inc(Count);
  if First.Count < Limit then
    if AWhy = '' then
      First.Add(AFile.Where + AFile.Name + ':' + IntToStr(ALine))
    else
      First.Add(AFile.Where + AFile.Name + ':' + IntToStr(ALine) + ' (' + AWhy + ')');
end;

procedure TFinds.Check(const AWhat: string; AExpected: Integer);
var
  s: string;
  i: Integer;
begin
  s := '';
  for i := 0 to First.Count - 1 do
  begin
    if s <> '' then
      s := s + ', ';
    s := s + First[i];
  end;
  if Count <> AExpected then
    TTestCase.Fail(Format('%s: expected %d, found %d; first places: %s',
      [AWhat, AExpected, Count, s]));
end;

type
  { Walks the identifiers of the code-only text of every file of a list (SourceFiles, SourceAndTests
    or NeutralTestSet); a descendant says what it counts. }
  TWordWalker = class
    Finds: TFinds;
    constructor Create;
    destructor Destroy; override;
    procedure OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer); virtual; abstract;
    procedure Walk(AFiles: TList);
  end;

  TNameCounter = class(TWordWalker)
    Wanted: array of string;
    SkipFpcLines: Boolean;
    // a qualified name (lower case, 'qualifier.name') whose name is not counted where it is
    // written so, the qualifier directly before the '.'; '' for none
    SkipQualified: string;
    constructor Create(const AWanted: array of string; ASkipFpcLines: Boolean);
    procedure OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer); override;
  end;

  TKeywordCounter = class(TWordWalker)
    procedure OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer); override;
  end;

constructor TWordWalker.Create;
begin
  inherited Create;
  Finds := TFinds.Create;
end;

destructor TWordWalker.Destroy;
begin
  Finds.Free;
  inherited Destroy;
end;

procedure TWordWalker.Walk(AFiles: TList);
var
  f: TSourceFile;
  c: string;
  k, i, j, n: Integer;
begin
  for k := 0 to AFiles.Count - 1 do
  begin
    f := TSourceFile(AFiles[k]);
    c := f.Code;
    n := Length(c);
    i := 1;
    while i <= n do
      if IsIdentChar(c[i]) then
      begin
        j := i;
        while (j <= n) and IsIdentChar(c[j]) do
          Inc(j);
        OnWord(f, Lower(Copy(c, i, j - i)), i, j);
        i := j;
      end
      else
        Inc(i);
  end;
end;

constructor TNameCounter.Create(const AWanted: array of string; ASkipFpcLines: Boolean);
var
  i: Integer;
begin
  inherited Create;
  SetLength(Wanted, Length(AWanted));
  for i := 0 to High(AWanted) do
    Wanted[i] := Lower(AWanted[i]);
  SkipFpcLines := ASkipFpcLines;
end;

procedure TNameCounter.OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer);
var
  i, ln, q: Integer;
begin
  for i := 0 to High(Wanted) do
    if Wanted[i] = AWord then
    begin
      if (SkipQualified <> '') and (AStart > 1) and (AFile.Code[AStart - 1] = '.') then
      begin
        q := AStart - 1;
        while (q > 1) and IsIdentChar(AFile.Code[q - 1]) do
          Dec(q);
        if Lower(Copy(AFile.Code, q, AEnd - q)) = SkipQualified then
          Exit;
      end;
      ln := LineOf(AFile, AStart);
      if not (SkipFpcLines and LineHasIfdefFpc(AFile, ln)) then
        Finds.Add(AFile, ln);
      Exit;
    end;
end;

procedure TKeywordCounter.OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer);
var
  j: Integer;
begin
  if (AWord = 'specialize') or (AWord = 'generic') then
    Finds.Add(AFile, LineOf(AFile, AStart))
  else if AWord = 'is' then
  begin
    j := AEnd;
    while (j <= Length(AFile.Code)) and (AFile.Code[j] in [' ', #9, #10, #13]) do
      Inc(j);
    // is + white space + the whole word nested
    if (j > AEnd) and (Lower(Copy(AFile.Code, j, 6)) = 'nested') and
       ((j + 6 > Length(AFile.Code)) or not IsIdentChar(AFile.Code[j + 6])) then
      Finds.Add(AFile, LineOf(AFile, AStart));
  end;
end;

procedure CountNames(AFiles: TList; const AWhat: string; const AWanted: array of string;
  ASkipFpcLines: Boolean; AExpected: Integer; const ASkipQualified: string = '');
var
  w: TNameCounter;
begin
  w := TNameCounter.Create(AWanted, ASkipFpcLines);
  try
    w.SkipQualified := Lower(ASkipQualified);
    w.Walk(AFiles);
    w.Finds.Check(AWhat, AExpected);
  finally
    w.Free;
  end;
end;

{ ---- the tests ---- }

procedure TAdvChartDelphiSyntaxTest.TestNestedBraceComments;
var
  finds: TFinds;
  scanned: TList;
  f: TSourceFile;
  i, k: Integer;
begin
  scanned := SourceAndTests;
  finds := TFinds.Create;
  try
    for i := 0 to scanned.Count - 1 do
    begin
      f := TSourceFile(scanned[i]);
      for k := 0 to High(f.Segs) do
        if (f.Segs[k].Kind = pskBraceComment) and f.Segs[k].Nested then
          finds.Add(f, f.Segs[k].Line);
    end;
    finds.Check('brace comments with a { inside', ExpNestedBraceComments);
  finally
    finds.Free;
  end;
end;

procedure TAdvChartDelphiSyntaxTest.TestObjFpcMode;
var
  finds: TFinds;
  scanned: TList;
  i, k: Integer;
  f: TSourceFile;
  first, isShared: Boolean;
begin
  scanned := SourceAndTests;
  finds := TFinds.Create;
  try
    for i := 0 to scanned.Count - 1 do
    begin
      f := TSourceFile(scanned[i]);
      first := True;
      isShared := Lower(f.Name) = 'tycontrols.advancechart.compiler.inc';
      for k := 0 to High(f.Segs) do
        if f.Segs[k].Kind = pskDirective then
        begin
          // {$mode ...} or {$modeswitch ...}: the mode is set in the shared include only
          if not isShared and (Copy(DirectiveText(f, f.Segs[k]), 1, 6) = '{$mode') then
            finds.Add(f, f.Segs[k].Line);
          // a unit whose first directive is not its header (the shared include, or in the
          // neutral tests tyadvchart.tests.inc) counts as well
          if first and (Lower(ExtractFileExt(f.Name)) = '.pas') and
             (DirectiveText(f, f.Segs[k]) <> f.Header) then
            finds.Add(f, f.Segs[k].Line);
          first := False;
        end;
      if first and (Lower(ExtractFileExt(f.Name)) = '.pas') then
        finds.Add(f, 1);
    end;
    finds.Check('{$mode} or {$modeswitch} outside tyControls.AdvanceChart.Compiler.inc, and units ' +
      'whose first directive is not {$I tyControls.AdvanceChart.Compiler.inc} (in the neutral tests ' +
      '{$I tyadvchart.tests.inc}, in tests/support/ {$I ../tyadvchart.tests.inc})', ExpObjFpcMode);
  finally
    finds.Free;
  end;
end;

procedure TAdvChartDelphiSyntaxTest.TestFpcTypeNames;
begin
  CountNames(SourceAndTests, 'FPC type names', ['QWord', 'PQWord', 'PtrInt', 'PtrUInt', 'SizeInt',
    'LongWord', 'LongInt'], False, ExpFpcTypeNames);
end;

{ The unescaped length of a string literal, given the text between its outer quotes. }
function UnescapedLength(const AInner: string): Integer;
var
  i: Integer;
begin
  Result := 0;
  i := 1;
  while i <= Length(AInner) do
  begin
    if (AInner[i] = '''') and (i < Length(AInner)) and (AInner[i + 1] = '''') then
      Inc(i);
    Inc(i);
    Inc(Result);
  end;
end;

procedure TAdvChartDelphiSyntaxTest.TestStringCaseLabels;
{ A line that starts with 'x'[, 'y']: (not :=) in code, with a literal that is not one character
  long. The line is found in the code-only text, where a literal is two quotes around S
  characters; the length is taken from the original text at the same place. }
var
  finds: TFinds;
  scanned: TList;
  i, ln, p, q, lineEnd: Integer;
  f: TSourceFile;
  code: string;
  ok, odd: Boolean;
begin
  scanned := SourceAndTests;
  finds := TFinds.Create;
  try
    for i := 0 to scanned.Count - 1 do
    begin
      f := TSourceFile(scanned[i]);
      code := f.Code;
      for ln := 1 to Length(f.LineStarts) do
      begin
        p := f.LineStarts[ln - 1];
        lineEnd := p;
        while (lineEnd <= Length(code)) and (code[lineEnd] <> #10) do
          Inc(lineEnd);
        while (p < lineEnd) and (code[p] in [' ', #9]) do
          Inc(p);
        odd := False;
        ok := False;
        while (p < lineEnd) and (code[p] = '''') do
        begin
          q := p + 1;
          while (q < lineEnd) and (code[q] = 'S') do
            Inc(q);
          if (q >= lineEnd) or (code[q] <> '''') then
            Break;
          if UnescapedLength(Copy(f.Text, p + 1, q - p - 1)) <> 1 then
            odd := True;
          p := q + 1;
          while (p < lineEnd) and (code[p] in [' ', #9]) do
            Inc(p);
          if (p < lineEnd) and (code[p] = ',') then
          begin
            Inc(p);
            while (p < lineEnd) and (code[p] in [' ', #9]) do
              Inc(p);
            Continue;
          end;
          ok := (p < lineEnd) and (code[p] = ':') and
            not ((p + 1 < lineEnd) and (code[p + 1] = '='));
          Break;
        end;
        if ok and odd then
          finds.Add(f, ln);
      end;
    end;
    finds.Check('case labels that are strings of other than one character', ExpStringCaseLabels);
  finally
    finds.Free;
  end;
end;

procedure TAdvChartDelphiSyntaxTest.TestCompoundAssignments;
var
  finds: TFinds;
  scanned: TList;
  i, p: Integer;
  f: TSourceFile;
begin
  scanned := SourceAndTests;
  finds := TFinds.Create;
  try
    for i := 0 to scanned.Count - 1 do
    begin
      f := TSourceFile(scanned[i]);
      for p := 1 to Length(f.Code) - 1 do
        if (f.Code[p] in ['+', '-', '*', '/']) and (f.Code[p + 1] = '=') then
          finds.Add(f, LineOf(f, p));
    end;
    finds.Check('+= -= *= /=', ExpCompoundAssignments);
  finally
    finds.Free;
  end;
end;

procedure TAdvChartDelphiSyntaxTest.TestFpcOnlyKeywords;
var
  w: TKeywordCounter;
begin
  w := TKeywordCounter.Create;
  try
    w.Walk(SourceAndTests);
    w.Finds.Check('specialize, generic, is nested', ExpFpcOnlyKeywords);
  finally
    w.Free;
  end;
end;

procedure TAdvChartDelphiSyntaxTest.TestBarePushPop;
{ Besides a bare push or pop: ChecksOff and ChecksBack must alternate in each file, starting with
  ChecksOff and ending with ChecksBack. A nested pair would switch the checks back on inside the
  outer region. }
const
  IncOff = 'tycontrols.advancechart.checksoff.inc}';
  IncBack = 'tycontrols.advancechart.checksback.inc}';
var
  finds: TFinds;
  scanned: TList;
  i, k, openLine: Integer;
  f: TSourceFile;
  d: string;

  function Includes(const AName: string): Boolean;
  begin
    Result := (d = '{$i' + AName) or (d = '{$include' + AName);
  end;

begin
  scanned := SourceAndTests;
  finds := TFinds.Create;
  try
    for i := 0 to scanned.Count - 1 do
    begin
      f := TSourceFile(scanned[i]);
      openLine := 0;   // the line of the ChecksOff not yet closed, 0 for none
      for k := 0 to High(f.Segs) do
        if f.Segs[k].Kind = pskDirective then
        begin
          d := DirectiveText(f, f.Segs[k]);
          if ((d = '{$push}') or (d = '{$pop}')) and not LineHasIfdefFpc(f, f.Segs[k].Line) then
            finds.Add(f, f.Segs[k].Line, 'bare push/pop')
          else if Includes(IncOff) then
          begin
            if openLine <> 0 then
              finds.Add(f, f.Segs[k].Line, 'ChecksOff while the one on line ' + IntToStr(openLine) +
                ' is open');
            openLine := f.Segs[k].Line;
          end
          else if Includes(IncBack) then
          begin
            if openLine = 0 then
              finds.Add(f, f.Segs[k].Line, 'ChecksBack without an open ChecksOff');
            openLine := 0;
          end;
        end;
      if openLine <> 0 then
        finds.Add(f, openLine, 'ChecksOff not closed by a ChecksBack');
    end;
    finds.Check('{$push} / {$pop} outside {$IFDEF FPC}, and ChecksOff.inc / ChecksBack.inc ' +
      'that do not alternate (each ChecksOff closed by a ChecksBack before the next)', ExpBarePushPop);
  finally
    finds.Free;
  end;
end;

{ True when the directive AText (with its braces) is IF, IFDEF, IFNDEF or ELSEIF and names, as a
  whole word anywhere after the keyword, WINDOWS or CPUX86_64. }
function NamesFpcOnlySymbol(const AText: string): Boolean;
var
  t, w: string;
  i, j, n: Integer;
  kw: Boolean;
begin
  Result := False;
  t := Lower(AText);
  n := Length(t);
  i := 3;   // after '{$'
  kw := True;
  while i <= n do
    if IsIdentChar(t[i]) then
    begin
      j := i;
      while (j <= n) and IsIdentChar(t[j]) do
        Inc(j);
      w := Copy(t, i, j - i);
      if kw then
      begin
        if (w <> 'if') and (w <> 'ifdef') and (w <> 'ifndef') and (w <> 'elseif') then
          Exit;
        kw := False;
      end
      else if (w = 'windows') or (w = 'cpux86_64') then
        Exit(True);
      i := j;
    end
    else if kw then
      Exit
    else
      Inc(i);
end;

procedure TAdvChartDelphiSyntaxTest.TestConditionalSymbols;
var
  finds: TFinds;
  scanned: TList;
  i, k: Integer;
  f: TSourceFile;
begin
  scanned := SourceAndTests;
  finds := TFinds.Create;
  try
    for i := 0 to scanned.Count - 1 do
    begin
      f := TSourceFile(scanned[i]);
      for k := 0 to High(f.Segs) do
        if (f.Segs[k].Kind = pskDirective) and
           NamesFpcOnlySymbol(Copy(f.Text, f.Segs[k].Start, f.Segs[k].Len)) then
          finds.Add(f, f.Segs[k].Line);
    end;
    finds.Check('WINDOWS or CPUX86_64 in {$IFDEF}, {$IFNDEF}, {$IF} or {$ELSEIF} (write MSWINDOWS, CPUX64)',
      ExpConditionalSymbols);
  finally
    finds.Free;
  end;
end;

procedure TAdvChartDelphiSyntaxTest.TestFpcOnlyNames;
begin
  // TThread.GetTickCount64 both compilers have; any other GetTickCount64 (SysUtils.GetTickCount64
  // too) counts
  CountNames(SourceAndTests,
    'FPC-only names outside {$IFDEF FPC} lines (for TStringArray write TTyStringArray; ' +
    'for TArray<T> a named "array of T" type; for TFPList TTyList; for GetTickCount64 ' +
    'TThread.GetTickCount64; for TryStrToQWord TryStrToUInt64; for TryStrToDWord TryStrToUInt; ' +
    'for Floor64 and Ceil64 TyFloor64 and TyCeil64; for GetLocalTimeOffset TyLocalTimeOffsetMinutes; ' +
    'for UTF8Decode TyJsUnits; for UTF8Encode TyFromJsUnits; for UnicodeToUTF8 TyCodePointStr; ' +
    'for IndexByte over a string Pos; no LazUTF8 in uses but Option''s {$IFDEF FPC} line: ' +
    'tyControls.AdvanceChart.NativeStr; for TFPHashList TTyHashList, and no contnrs in uses: ' +
    'tyControls.AdvanceChart.HashList; vtQWord and VQWord, which Delphi lacks, only on {$IFDEF FPC} lines)',
    ['DefaultFormatSettings', 'LineEnding', 'SarLongint', 'StrToQWord', 'TStringArray', 'TArray',
    'TFPList', 'GetTickCount64', 'TryStrToQWord', 'TryStrToDWord', 'Floor64', 'Ceil64',
    'GetLocalTimeOffset', 'UTF8Decode', 'UTF8Encode', 'UnicodeToUTF8', 'IndexByte', 'LazUTF8',
    'TFPHashList', 'contnrs', 'vtQWord', 'VQWord'],
    True, ExpFpcOnlyNames, 'TThread.GetTickCount64');
end;

{ True when S, trimmed, is a float literal: an optional sign, digits, then a '.' and digits
  with an optional exponent, or an exponent alone (1e8). }
function IsFloatLiteral(const S: string): Boolean;
var
  t: string;
  i, n: Integer;

  function Digits: Boolean;
  var
    j: Integer;
  begin
    j := i;
    while (i <= n) and (t[i] in ['0'..'9']) do
      Inc(i);
    Result := i > j;
  end;

  function Exponent: Boolean;
  begin
    Result := False;
    if (i > n) or not (t[i] in ['e', 'E']) then
      Exit;
    Inc(i);
    if (i <= n) and (t[i] in ['+', '-']) then
      Inc(i);
    Result := Digits;
  end;

begin
  t := Trim(S);
  n := Length(t);
  i := 1;
  if (i <= n) and (t[i] in ['+', '-']) then
    Inc(i);
  Result := False;
  if not Digits then
    Exit;
  if (i <= n) and (t[i] = '.') then
  begin
    Inc(i);
    if not Digits then
      Exit;
    if (i <= n) and (t[i] in ['e', 'E']) and not Exponent then
      Exit;
  end
  else if not Exponent then
    Exit;
  Result := i > n;
end;

{ ---- the tokens of the code, and its untyped constants ---- }

type
  TCodeTokenKind = (ctkWord, ctkInteger, ctkFloat, ctkString, ctkSymbol);
  TCodeToken = record
    Kind: TCodeTokenKind;
    Start: Integer;   // in the code-only text
    Text: string;     // lower case
  end;
  TCodeTokens = array of TCodeToken;

{ The tokens of a code-only text (TyPasCodeOnly): words (identifiers and keywords); integer literals
  (decimal, and the $hex, #character, %binary and &octal ones); float literals (digits, then a '.'
  and digits, an exponent or both: 1.5, 1e8, 2.5E-3; in 1..9 the '..' is a symbol between two
  integers); strings; and symbols, one character each but ':=', '..', '<=', '>=' and '<>'. }
function CodeTokens(const ACode: string): TCodeTokens;
var
  n, i, j, k, cnt: Integer;
  kind: TCodeTokenKind;
  two: string;

  procedure SkipDigits;
  begin
    while (j <= n) and (ACode[j] in ['0'..'9']) do
      Inc(j);
  end;

begin
  Result := nil;
  cnt := 0;
  n := Length(ACode);
  i := 1;
  while i <= n do
  begin
    if ACode[i] in [' ', #9, #10, #13] then
    begin
      Inc(i);
      Continue;
    end;
    j := i + 1;
    if ACode[i] in ['A'..'Z', 'a'..'z', '_'] then
    begin
      while (j <= n) and IsIdentChar(ACode[j]) do
        Inc(j);
      kind := ctkWord;
    end
    else if ACode[i] in ['0'..'9'] then
    begin
      kind := ctkInteger;
      SkipDigits;
      if (j < n) and (ACode[j] = '.') and (ACode[j + 1] in ['0'..'9']) then
      begin
        Inc(j);
        SkipDigits;
        kind := ctkFloat;
      end;
      if (j <= n) and (ACode[j] in ['e', 'E']) then
      begin
        k := j + 1;
        if (k <= n) and (ACode[k] in ['+', '-']) then
          Inc(k);
        if (k <= n) and (ACode[k] in ['0'..'9']) then
        begin
          j := k;
          SkipDigits;
          kind := ctkFloat;
        end;
      end;
    end
    else if (ACode[i] = '$') or (ACode[i] = '#') then
    begin
      if (ACode[i] = '#') and (j <= n) and (ACode[j] = '$') then
        Inc(j);
      while (j <= n) and (ACode[j] in ['0'..'9', 'A'..'F', 'a'..'f']) do
        Inc(j);
      kind := ctkInteger;
    end
    else if (ACode[i] in ['%', '&']) and (j <= n) and (ACode[j] in ['0'..'9']) then
    begin
      SkipDigits;
      kind := ctkInteger;
    end
    else if ACode[i] = '''' then
    begin
      // the code-only text keeps a string's quotes and writes S for what is between them
      while (j <= n) and not (ACode[j] in ['''', #10, #13]) do
        Inc(j);
      if (j <= n) and (ACode[j] = '''') then
        Inc(j);
      kind := ctkString;
    end
    else
    begin
      two := Copy(ACode, i, 2);
      if (two = ':=') or (two = '..') or (two = '<=') or (two = '>=') or (two = '<>') then
        j := i + 2;
      kind := ctkSymbol;
    end;
    if cnt = Length(Result) then
      SetLength(Result, cnt * 2 + 256);
    Result[cnt].Kind := kind;
    Result[cnt].Start := i;
    Result[cnt].Text := Lower(Copy(ACode, i, j - i));
    Inc(cnt);
    i := j;
  end;
  SetLength(Result, cnt);
end;

type
  { An untyped constant of a const section, Name = Value;: the index of its name's token and those of
    the first and the last token of its value (the ';' follows the last). }
  TUntypedConst = record
    NameTok, ValueFirst, ValueLast: Integer;
  end;
  TUntypedConsts = array of TUntypedConst;

{ The untyped constants of the const sections of ATokens (CodeTokens). A const section starts at the
  word const outside brackets (inside them it is a parameter's) and goes on while a name is followed
  by '=' (an untyped constant) or ':' (a typed one). A declaration ends at the ';' outside brackets
  and, in a typed constant's type, outside record .. end. }
function UntypedConsts(const ATokens: TCodeTokens): TUntypedConsts;
var
  n, i, j, k, depth, d, nesting, cnt: Integer;
  t: string;
begin
  Result := nil;
  cnt := 0;
  n := Length(ATokens);
  depth := 0;
  i := 0;
  while i < n do
  begin
    t := ATokens[i].Text;
    if (t = '(') or (t = '[') then
      Inc(depth)
    else if (t = ')') or (t = ']') then
      Dec(depth)
    else if (t = 'const') and (depth = 0) then
    begin
      j := i + 1;
      while (j + 1 < n) and (ATokens[j].Kind = ctkWord) and
        ((ATokens[j + 1].Text = '=') or (ATokens[j + 1].Text = ':')) do
      begin
        k := j + 2;
        d := 0;
        nesting := 0;
        while (k < n) and ((ATokens[k].Text <> ';') or (d > 0) or (nesting > 0)) do
        begin
          t := ATokens[k].Text;
          if (t = '(') or (t = '[') then
            Inc(d)
          else if (t = ')') or (t = ']') then
            Dec(d)
          else if t = 'record' then
            Inc(nesting)
          else if (t = 'end') and (nesting > 0) then
            Dec(nesting);
          Inc(k);
        end;
        if ATokens[j + 1].Text = '=' then
        begin
          if cnt = Length(Result) then
            SetLength(Result, cnt * 2 + 16);
          Result[cnt].NameTok := j;
          Result[cnt].ValueFirst := j + 2;
          Result[cnt].ValueLast := k - 1;
          Inc(cnt);
        end;
        j := k + 1;
      end;
      i := j;
      Continue;
    end;
    Inc(i);
  end;
  SetLength(Result, cnt);
end;

{ The index of the token that closes the bracket ATokens[AOpen] opens, or -1. }
function ClosingToken(const ATokens: TCodeTokens; AOpen: Integer): Integer;
var
  d, k: Integer;
begin
  d := 0;
  for k := AOpen to High(ATokens) do
    if (ATokens[k].Text = '(') or (ATokens[k].Text = '[') then
      Inc(d)
    else if (ATokens[k].Text = ')') or (ATokens[k].Text = ']') then
    begin
      Dec(d);
      if d = 0 then
        Exit(k);
    end;
  Result := -1;
end;

{ True when the value of AConst is Double( ... ) as a whole: the word Double, a '(' and, as its last
  token, the ')' that closes it. }
function IsWholeDoubleCast(const ATokens: TCodeTokens; const AConst: TUntypedConst): Boolean;
begin
  Result := (AConst.ValueLast > AConst.ValueFirst + 1) and (ATokens[AConst.ValueFirst].Text = 'double') and
    (ATokens[AConst.ValueFirst + 1].Text = '(') and
    (ClosingToken(ATokens, AConst.ValueFirst + 1) = AConst.ValueLast);
end;

{ True when one of the tokens AFirst..ALast of ATokens is a float literal. }
function HasFloatLiteral(const ATokens: TCodeTokens; AFirst, ALast: Integer): Boolean;
var
  k: Integer;
begin
  Result := False;
  for k := AFirst to ALast do
    if ATokens[k].Kind = ctkFloat then
      Exit(True);
end;

{ True when the tokens AFirst..ALast of ATokens make a float value by their look: a float literal, a
  '/' (a quotient is a float whatever its operands) or Pi. }
function IsFloatValue(const ATokens: TCodeTokens; AFirst, ALast: Integer): Boolean;
var
  k: Integer;
begin
  Result := HasFloatLiteral(ATokens, AFirst, ALast);
  for k := AFirst to ALast do
    if ((ATokens[k].Kind = ctkSymbol) and (ATokens[k].Text = '/')) or
       ((ATokens[k].Kind = ctkWord) and (ATokens[k].Text = 'pi')) then
      Result := True;
end;

{ True when one of the tokens AFirst..ALast of ATokens is a word in ANames (sorted). }
function NamesOneOf(const ATokens: TCodeTokens; AFirst, ALast: Integer; ANames: TStringList): Boolean;
var
  k, at: Integer;
begin
  Result := False;
  for k := AFirst to ALast do
    if (ATokens[k].Kind = ctkWord) and ANames.Find(ATokens[k].Text, at) then
      Exit(True);
end;

{ True when the tokens AFirst..ALast of ATokens are a float expression that no compiler reads as an
  integer: a float value by its look (IsFloatValue: a float literal, a '/' or Pi) made of integer and
  float literals and names, joined by + - * / and parentheses, with no call (no name followed by
  '('). FPC converts such an operand of Double( ... ) by its value. }
function IsFloatConstantOperand(const ATokens: TCodeTokens; AFirst, ALast: Integer): Boolean;
var
  k: Integer;
  t: string;
begin
  Result := False;
  if not IsFloatValue(ATokens, AFirst, ALast) then
    Exit;
  for k := AFirst to ALast do
  begin
    t := ATokens[k].Text;
    case ATokens[k].Kind of
      ctkWord:
        if (k < ALast) and (ATokens[k + 1].Text = '(') then
          Exit;
      ctkInteger, ctkFloat:
        ;
      ctkSymbol:
        if (t <> '+') and (t <> '-') and (t <> '*') and (t <> '/') and (t <> '(') and (t <> ')') then
          Exit;
    else
      Exit;
    end;
  end;
  Result := True;
end;

type
  { Double, Single, Extended, Real, Currency, Comp or TDateTime, then ( ... ) up to the matching
    parenthesis, white space allowed before the '('. Counted unless the operand is a float
    literal: in FPC's Delphi mode a cast of an integer reinterprets its bits, without an error.
    Nor is the Double( ... ) that is the whole value of an untyped constant counted when its
    operand is a float expression (IsFloatConstantOperand: C = Double(60.0 * cOneSecond),
    C = Double(Pi / 180)), as TestUntypedFloatConstants asks for. }
  TFloatCastCounter = class(TWordWalker)
    Current: TSourceFile;
    // where, in Current's code-only text, such a whole value starts
    Accepted: array of Integer;
    procedure OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer); override;
  end;

procedure TFloatCastCounter.OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer);
var
  c: string;
  j, n, open, depth, k: Integer;
  toks: TCodeTokens;
  consts: TUntypedConsts;
begin
  if (AWord <> 'double') and (AWord <> 'single') and (AWord <> 'extended') and (AWord <> 'real') and
     (AWord <> 'currency') and (AWord <> 'comp') and (AWord <> 'tdatetime') then
    Exit;
  if AFile <> Current then
  begin
    Current := AFile;
    Accepted := nil;
    toks := CodeTokens(AFile.Code);
    consts := UntypedConsts(toks);
    for k := 0 to High(consts) do
      if IsWholeDoubleCast(toks, consts[k]) and
         IsFloatConstantOperand(toks, consts[k].ValueFirst + 2, consts[k].ValueLast - 1) then
      begin
        SetLength(Accepted, Length(Accepted) + 1);
        Accepted[High(Accepted)] := toks[consts[k].ValueFirst].Start;
      end;
  end;
  for k := 0 to High(Accepted) do
    if Accepted[k] = AStart then
      Exit;
  c := AFile.Code;
  n := Length(c);
  j := AEnd;
  while (j <= n) and (c[j] in [' ', #9, #10, #13]) do
    Inc(j);
  if (j > n) or (c[j] <> '(') then
    Exit;
  open := j;
  depth := 0;
  while j <= n do
  begin
    if c[j] = '(' then
      Inc(depth)
    else if c[j] = ')' then
    begin
      Dec(depth);
      if depth = 0 then
        Break;
    end;
    Inc(j);
  end;
  // an operand without its closing parenthesis counts as well
  if (j > n) or not IsFloatLiteral(Copy(c, open + 1, j - open - 1)) then
    Finds.Add(AFile, LineOf(AFile, AStart));
end;

procedure TAdvChartDelphiSyntaxTest.TestFloatCastOperands;
var
  w: TFloatCastCounter;
begin
  w := TFloatCastCounter.Create;
  try
    w.Walk(SourceAndTests);
    w.Finds.Check('casts to Double, Single, Extended, Real, Currency, Comp or TDateTime of anything ' +
      'but a float literal (write Double(1.0) for a literal, TyIntToDouble(expr) for an integer ' +
      'expression, and no cast for a value that already is a Double)', ExpFloatCastsOfNonLiterals);
  finally
    w.Free;
  end;
end;

{ dcc64, under the $EXCESSPRECISION OFF of the chart's include, gives an untyped constant declared
  with some short float literals (const C = 0.1: 0.1, 0.05 and 0.8 do, 0.123456 does not) only
  single precision, so that x * C multiplies x by 0.100000001490116. dcc32 keeps an untyped float
  constant Extended, a literal or not (C = 0.1, C = Pi / 180, C = Pi * 2), and the x87 computes and
  compares with its 64-bit mantissa: a Double 2 * Pi is less than an Extended one. FPC does the same
  where its best real type is the 80-bit Extended (i386, measured): MINFPCONSTPREC 64 raises a
  constant to Double and no further, so only where its best real type is Double (Win64, for one)
  does FPC make all of them Double. Double(0.1), Double(Pi / 180) and a typed constant are Double
  under every compiler and on every target (on Win64 FPC compiles the same code for each
  spelling). Which literals dcc64 shortens follows no rule one could keep, so every untyped
  constant whose value has a float literal, a '/' or Pi (IsFloatValue) is Double( ... ) as a whole
  (delphi/tests/tyadvchart_num.const.inc shows both effects on a literal). So is one whose value
  names such a constant (C2 = C1 * 3: dcc32 folds it in Extended), the names matched across every
  file read, until no more are found. The rule reads source/, the neutral test set, the core copy and
  the Delphi-only units of delphi/painter/ and delphi/chart/ (CopyAndDelphiUnits), which dcc compiles
  under the same switches. A failure lists every
  place, with the constant's name. }
procedure TAdvChartDelphiSyntaxTest.TestUntypedFloatConstants;
var
  finds: TFinds;
  scanned: TList;
  floats: TStringList;
  toks: array of TCodeTokens;
  consts: array of TUntypedConsts;
  f: TSourceFile;
  i, k: Integer;
  grew: Boolean;
  name: string;

  function IsFloatConst(AFile, AConst: Integer): Boolean;
  begin
    Result := IsFloatValue(toks[AFile], consts[AFile][AConst].ValueFirst, consts[AFile][AConst].ValueLast) or
      NamesOneOf(toks[AFile], consts[AFile][AConst].ValueFirst, consts[AFile][AConst].ValueLast, floats);
  end;

begin
  scanned := TList.Create;
  floats := TStringList.Create;
  finds := TFinds.Create;
  try
    for i := 0 to SourceAndTests.Count - 1 do
      scanned.Add(SourceAndTests[i]);
    for i := 0 to CopyAndDelphiUnits.Count - 1 do
      scanned.Add(CopyAndDelphiUnits[i]);
    SetLength(toks, scanned.Count);
    SetLength(consts, scanned.Count);
    for i := 0 to scanned.Count - 1 do
    begin
      toks[i] := CodeTokens(TSourceFile(scanned[i]).Code);
      consts[i] := UntypedConsts(toks[i]);
    end;
    floats.Sorted := True;
    repeat
      grew := False;
      for i := 0 to scanned.Count - 1 do
        for k := 0 to High(consts[i]) do
        begin
          name := toks[i][consts[i][k].NameTok].Text;
          if (floats.IndexOf(name) < 0) and IsFloatConst(i, k) then
          begin
            floats.Add(name);
            grew := True;
          end;
        end;
    until not grew;
    finds.Limit := MaxInt;
    for i := 0 to scanned.Count - 1 do
    begin
      f := TSourceFile(scanned[i]);
      for k := 0 to High(consts[i]) do
        if IsFloatConst(i, k) and not IsWholeDoubleCast(toks[i], consts[i][k]) then
          finds.Add(f, LineOf(f, toks[i][consts[i][k].NameTok].Start),
            Copy(f.Code, toks[i][consts[i][k].NameTok].Start, Length(toks[i][consts[i][k].NameTok].Text)));
    end;
    finds.Check('untyped constants whose value has a float literal, a / or Pi, or names such a constant, but ' +
      'is not Double( ... ) as a whole (under the chart''s $EXCESSPRECISION OFF dcc64 makes an untyped ' +
      'constant such as C = 0.1 a Single, and dcc32 makes C = 0.1, C = Pi / 180 and C2 = C1 * 3 Extended: ' +
      'write C = Double(0.1), C = Double(Pi / 180), C2 = Double(C1 * 3))', ExpUntypedFloatConstants);
  finally
    finds.Free;
    floats.Free;
    scanned.Free;
  end;
end;

type
  { Notes, per file, the line of the first finalization and whether initialization occurs. }
  TSectionWalker = class(TWordWalker)
    Current: TSourceFile;
    FinLine: Integer;
    HasInit: Boolean;
    procedure Flush;
    procedure OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer); override;
  end;

procedure TSectionWalker.Flush;
begin
  if (Current <> nil) and (FinLine <> 0) and not HasInit then
    Finds.Add(Current, FinLine);
  Current := nil;
  FinLine := 0;
  HasInit := False;
end;

procedure TSectionWalker.OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer);
begin
  if Lower(ExtractFileExt(AFile.Name)) <> '.pas' then
    Exit;
  if AFile <> Current then
  begin
    Flush;
    Current := AFile;
  end;
  if AWord = 'initialization' then
    HasInit := True
  else if (AWord = 'finalization') and (FinLine = 0) then
    FinLine := LineOf(AFile, AStart);
end;

procedure TAdvChartDelphiSyntaxTest.TestFinalizationHasInitialization;
var
  w: TSectionWalker;
begin
  w := TSectionWalker.Create;
  try
    w.Walk(SourceAndTests);
    w.Flush;
    w.Finds.Check('units with a finalization section but no initialization section (Delphi ' +
      'requires one: put an empty initialization on the line before finalization)',
      ExpFinalizationWithoutInitialization);
  finally
    w.Free;
  end;
end;

{ Option links LazUTF8 under FPC for its initialization, which sets the RTL's code page to UTF-8:
  nothing else in source/ does, and a program without the LCL would run with the ANSI code page.
  TestFpcOnlyNames keeps the name out of every other line. }
procedure TAdvChartDelphiSyntaxTest.TestOptionLinksLazUtf8;
const
  Why = 'Option links LazUTF8 under FPC for its initialization, which makes UTF-8 the RTL''s code ' +
    'page (the chart''s strings are UTF-8 under FPC) also in a program without the LCL; nothing ' +
    'else in source/ does. Write it once, as {$IFDEF FPC}LazUTF8,{$ENDIF} on one line';
var
  f: TSourceFile;
  i, j, n, found, ln: Integer;
begin
  Load;
  f := nil;
  for i := 0 to Files.Count - 1 do
    if Lower(FileAt(i).Name) = 'tycontrols.advancechart.option.pas' then
      f := FileAt(i);
  AssertTrue('tyControls.AdvanceChart.Option.pas not found under source/', f <> nil);
  found := 0;
  ln := 0;
  n := Length(f.Code);
  i := 1;
  while i <= n do
    if IsIdentChar(f.Code[i]) then
    begin
      j := i;
      while (j <= n) and IsIdentChar(f.Code[j]) do
        Inc(j);
      if Lower(Copy(f.Code, i, j - i)) = 'lazutf8' then
      begin
        Inc(found);
        ln := LineOf(f, i);
      end;
      i := j;
    end
    else
      Inc(i);
  AssertEquals('LazUTF8 in the code of tyControls.AdvanceChart.Option.pas. ' + Why, 1, found);
  AssertTrue('LazUTF8 on line ' + IntToStr(ln) + ' of tyControls.AdvanceChart.Option.pas, a line ' +
    'without {$IFDEF FPC} (Delphi has no LazUTF8). ' + Why, LineHasIfdefFpc(f, ln));
end;

{ The character escape (#n or #$n) that starts at APos of ACode, a '#': False when no digit
  follows; else its value, held at 256 for anything larger, and the position after it. }
function ReadEscape(const ACode: string; APos: Integer; out AValue, AEnd: Integer): Boolean;
var
  first, d, n: Integer;
  hex: Boolean;
begin
  AValue := 0;
  n := Length(ACode);
  first := APos + 1;
  hex := (first <= n) and (ACode[first] = '$');
  if hex then
    Inc(first);
  AEnd := first;
  while AEnd <= n do
  begin
    if ACode[AEnd] in ['0'..'9'] then
      d := Ord(ACode[AEnd]) - Ord('0')
    else if hex and (ACode[AEnd] in ['a'..'f']) then
      d := Ord(ACode[AEnd]) - Ord('a') + 10
    else if hex and (ACode[AEnd] in ['A'..'F']) then
      d := Ord(ACode[AEnd]) - Ord('A') + 10
    else
      Break;
    if AValue < 256 then
    begin
      if hex then
        AValue := AValue * 16 + d
      else
        AValue := AValue * 10 + d;
      if AValue > 256 then
        AValue := 256;
    end;
    Inc(AEnd);
  end;
  Result := AEnd > first;
end;

{ How many bytes the UTF-8 sequence has that a byte of value AByte starts: 2, 3 or 4; 0 when
  AByte starts none ($80..$C1, $F5..$FF). }
function Utf8LeadLength(AByte: Integer): Integer;
begin
  if (AByte >= $C2) and (AByte <= $DF) then
    Result := 2
  else if (AByte >= $E0) and (AByte <= $EF) then
    Result := 3
  else if (AByte >= $F0) and (AByte <= $F4) then
    Result := 4
  else
    Result := 0;
end;

{ True when the escapes AValues[0..ACount-1] of one run hold their values of 128..255 as whole
  UTF-8 sequences only: a lead byte, then directly as many escapes of $80..$BF as it announces.
  An escape below 128 (or above 255) stands for itself between two sequences, never inside one. }
function RunIsWholeUtf8(const AValues: array of Integer; ACount: Integer): Boolean;
var
  i, k, len: Integer;
begin
  Result := False;
  i := 0;
  while i < ACount do
    if (AValues[i] < 128) or (AValues[i] > 255) then
      Inc(i)
    else
    begin
      len := Utf8LeadLength(AValues[i]);
      if len = 0 then
        Exit;
      for k := 1 to len - 1 do
        if (i + k >= ACount) or (AValues[i + k] < $80) or (AValues[i + k] > $BF) then
          Exit;
      Inc(i, len);
    end;
  Result := True;
end;

{ The name of a directive, lower case: 'ifdef' for $IFDEF FPC, 'i' for $I x.inc. }
function DirectiveName(const ADirective: string): string;
var
  j: Integer;
begin
  j := 3;
  while (j <= Length(ADirective)) and IsIdentChar(ADirective[j]) do
    Inc(j);
  Result := Lower(Copy(ADirective, 3, j - 3));
end;

{ True when APos of AFile's text lies in the first branch of an $IFDEF FPC, at any depth: text that
  only FPC compiles. }
function InFpcBranch(AFile: TSourceFile; APos: Integer): Boolean;
var
  inFpc: array of Boolean;   // per open conditional: whether its current branch is an $IFDEF FPC's first
  k, depth: Integer;
  name: string;
begin
  Result := False;
  depth := 0;
  k := 0;
  while (k <= High(AFile.Segs)) and (AFile.Segs[k].Start < APos) do
  begin
    if AFile.Segs[k].Kind = pskDirective then
    begin
      name := DirectiveName(Copy(AFile.Text, AFile.Segs[k].Start, AFile.Segs[k].Len));
      if (name = 'ifdef') or (name = 'ifndef') or (name = 'if') or (name = 'ifopt') then
      begin
        Inc(depth);
        if Length(inFpc) < depth then
          SetLength(inFpc, depth);
        inFpc[depth - 1] := DirectiveText(AFile, AFile.Segs[k]) = '{$ifdeffpc}';
      end
      else if ((name = 'else') or (name = 'elseif')) and (depth > 0) then
        inFpc[depth - 1] := False
      else if ((name = 'endif') or (name = 'ifend')) and (depth > 0) then
        Dec(depth);
    end;
    Inc(k);
  end;
  for k := 0 to depth - 1 do
    if inFpc[k] then
      Result := True;
end;

{ Character escapes of 128..255 (#$80..#$FF, #128..#255, any leading zeros) that do not form whole
  UTF-8 sequences. A run is a longest chain of escapes with nothing between them. With
  --codepage:65001 Delphi decodes the bytes of a run as UTF-8 and every byte that is not part of a
  whole sequence becomes U+FFFD; FPC takes the bytes as they are, so nothing on Lazarus notices.
  Measured with dcc32 and dcc64 (the same): #13#$E2#$96#$B6 gives $000D $25B6, #$E2#$96 one $FFFD,
  #$80#$80 and #13#$E2 two units ($FFFD $FFFD, $000D $FFFD), #$E2#13#$96#$B6 $FFFD $000D $FFFD $FFFD.
  When a run fails, each of its escapes of 128..255 counts, unless the run is in a unit of the neutral
  test set and in the first branch of an $IFDEF FPC there, which only FPC reads (those tests feed FPC's
  string, bytes, malformed UTF-8 so). source/ has no such exception. }
procedure TAdvChartDelphiSyntaxTest.TestHighByteEscapesComeInRuns;
var
  finds: TFinds;
  scanned: TList;
  f: TSourceFile;
  c: string;
  runValues, runLines: array of Integer;
  runCount, runStart, i, p, v, e, prevEnd: Integer;

  procedure CheckRun;
  var
    k: Integer;
  begin
    if not RunIsWholeUtf8(runValues, runCount) and
       not (f.InTestSet and InFpcBranch(f, runStart)) then
      for k := 0 to runCount - 1 do
        if (runValues[k] >= 128) and (runValues[k] <= 255) then
          finds.Add(f, runLines[k]);
    runCount := 0;
  end;

begin
  scanned := SourceAndTests;
  finds := TFinds.Create;
  try
    for i := 0 to scanned.Count - 1 do
    begin
      f := TSourceFile(scanned[i]);
      c := f.Code;
      runCount := 0;
      runStart := 0;
      prevEnd := 0;
      p := 1;
      while p <= Length(c) do
        if (c[p] = '#') and ReadEscape(c, p, v, e) then
        begin
          if prevEnd <> p then
            CheckRun;
          if runCount = 0 then
            runStart := p;
          if runCount = Length(runValues) then
          begin
            SetLength(runValues, runCount * 2 + 8);
            SetLength(runLines, runCount * 2 + 8);
          end;
          runValues[runCount] := v;
          runLines[runCount] := LineOf(f, p);
          Inc(runCount);
          prevEnd := e;
          p := e;
        end
        else
          Inc(p);
      CheckRun;
    end;
    finds.Check('character escapes #$80..#$FF that are not part of a whole UTF-8 sequence in a run ' +
      'of escapes (Delphi reads each such byte as an invalid character, U+FFFD; write the character ' +
      'itself, or its UTF-8 bytes as one contiguous run like #$E5#$9B#$BD, never joined by +; malformed ' +
      'bytes that only FPC''s string can hold, in a neutral test, in the first branch of an {$IFDEF FPC})',
      ExpLoneHighByteEscapes);
  finally
    finds.Free;
  end;
end;

{ Adds to AList, in order, every directive of the Pascal text AText that is not a conditional itself,
  as '<where> <directive>' with the directive's spaces removed and in lower case. <where> is 'fpc' in
  the first branch of an $IFDEF FPC that is in no other conditional, 'else' in that one's $ELSE
  branch, 'top' outside every conditional and 'nested' anywhere else. }
procedure ListDirectives(const AText: string; AList: TStrings);
var
  segs: TTyPasSegs;
  k, depth: Integer;
  raw, name, where: string;
  outerFpc, inElse: Boolean;
begin
  segs := TyPasScan(AText);
  depth := 0;
  outerFpc := False;
  inElse := False;
  for k := 0 to High(segs) do
    if segs[k].Kind = pskDirective then
    begin
      raw := Copy(AText, segs[k].Start, segs[k].Len);
      name := DirectiveName(raw);
      if (name = 'endif') or (name = 'ifend') then
        Dec(depth)
      else if (name = 'else') or (name = 'elseif') then
      begin
        if depth = 1 then
        begin
          inElse := True;
          // what follows an $ELSEIF is not simply "not FPC"
          if name = 'elseif' then
            outerFpc := False;
        end;
      end
      else if (name = 'ifdef') or (name = 'ifndef') or (name = 'if') or (name = 'ifopt') then
      begin
        Inc(depth);
        if depth = 1 then
        begin
          outerFpc := NoSpaces(Lower(raw)) = '{$ifdeffpc}';
          inElse := False;
        end;
      end
      else
      begin
        if depth = 0 then
          where := 'top'
        else if (depth = 1) and outerFpc and not inElse then
          where := 'fpc'
        else if (depth = 1) and outerFpc then
          where := 'else'
        else
          where := 'nested';
        AList.Add(where + ' ' + NoSpaces(Lower(raw)));
      end;
    end;
end;

{ The entries of AList that contain ASub, joined by ', '; '' when none does. }
function EntriesWith(AList: TStrings; const ASub: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to AList.Count - 1 do
    if Pos(ASub, AList[i]) > 0 then
    begin
      if Result <> '' then
        Result := Result + ', ';
      Result := Result + AList[i];
    end;
end;

{ The two switches that make the compilers round floating-point expressions alike. FPC types a
  constant that a Single holds exactly (0.5, 100.0) as Single, so that i + 0.5 is computed in single
  precision; $MINFPCONSTPREC 64 makes every such constant a Double, as it is in Delphi. dcc64
  computes Single expressions in double precision unless $EXCESSPRECISION OFF; FPC rounds each
  Single operation to Single. The first goes in the FPC branch of the shared include (dcc rejects it
  with E1030), the second in its other branch and in the core copy's Delphi include, which the copy's
  units read under Delphi. }
procedure TAdvChartDelphiSyntaxTest.TestFloatPrecisionSwitches;
const
  Shape = ' (where, directive; see TestFloatPrecisionSwitches)';
var
  f: TSourceFile;
  list: TStringList;
  i: Integer;
begin
  Load;
  f := nil;
  for i := 0 to Files.Count - 1 do
    if Lower(FileAt(i).Name) = 'tycontrols.advancechart.compiler.inc' then
      f := FileAt(i);
  AssertTrue('tyControls.AdvanceChart.Compiler.inc not found under source/', f <> nil);
  list := TStringList.Create;
  try
    ListDirectives(f.Text, list);
    AssertEquals('{$MINFPCONSTPREC} in tyControls.AdvanceChart.Compiler.inc' + Shape,
      'fpc {$minfpconstprec64}', EntriesWith(list, '{$minfpconstprec'));
    AssertEquals('{$EXCESSPRECISION} in tyControls.AdvanceChart.Compiler.inc' + Shape,
      'else {$excessprecisionoff}', EntriesWith(list, '{$excessprecision'));
    list.Clear;
    ListDirectives(ReadWhole(ExpandFileName(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'delphi' +
      PathDelim + 'core-delphi' + PathDelim + 'tyControls.Compiler.inc')), list);
    AssertEquals('{$EXCESSPRECISION} in delphi/core-delphi/tyControls.Compiler.inc' + Shape,
      'top {$excessprecisionoff}', EntriesWith(list, '{$excessprecision'));
  finally
    list.Free;
  end;
end;

{ The name a 'function' or 'procedure' heading gives, AEnd being the position after that word in
  ACode: the last part of a dotted name (TFoo.Bar), lower case; '' for a procedural type. }
function HeadingName(const ACode: string; AEnd: Integer): string;
var
  i, j, n: Integer;
begin
  n := Length(ACode);
  j := AEnd;
  while (j <= n) and (ACode[j] in [' ', #9, #10, #13]) do
    Inc(j);
  i := j;
  while (j <= n) and (IsIdentChar(ACode[j]) or (ACode[j] = '.')) do
  begin
    if ACode[j] = '.' then
      i := j + 1;
    Inc(j);
  end;
  Result := Lower(Copy(ACode, i, j - i));
end;

{ The routine the text at APos of AFile is in: the name of the last 'function' or 'procedure'
  heading before APos in the code-only text (HeadingName); '' before the first. }
function RoutineAt(AFile: TSourceFile; APos: Integer): string;
var
  c, name: string;
  i, j: Integer;
begin
  Result := '';
  c := AFile.Code;
  i := 1;
  while (i < APos) and (i <= Length(c)) do
    if IsIdentChar(c[i]) then
    begin
      j := i;
      while (j <= Length(c)) and IsIdentChar(c[j]) do
        Inc(j);
      name := Lower(Copy(c, i, j - i));
      if (name = 'function') or (name = 'procedure') then
      begin
        name := HeadingName(c, j);
        if name <> '' then
          Result := name;
      end;
      i := j;
    end
    else
      Inc(i);
end;

const
  { the run-time library's trigonometric, logarithmic and power functions, lower case }
  cRtlMathNames: array[0..20] of string = ('sin', 'cos', 'tan', 'arctan', 'arctan2', 'arccos',
    'arcsin', 'power', 'intpower', 'exp', 'ln', 'log10', 'log2', 'logn', 'sincos', 'sinh', 'cosh',
    'tanh', 'arcsinh', 'arccosh', 'arctanh');
  { the calls that stay: JsMath's TyJsSin, TyJsCos and TyJsTan fall back to the run-time library
    past 2^19 pi/2, where fdlibm's long argument reduction is not transcribed; as (file, routine,
    the name called), lower case }
  cRtlMathAllowed: array[0..2, 0..2] of string = (
    ('tycontrols.advancechart.jsmath.pas', 'tyjssin', 'sin'),
    ('tycontrols.advancechart.jsmath.pas', 'tyjscos', 'cos'),
    ('tycontrols.advancechart.jsmath.pas', 'tyjstan', 'tan'));

type
  { A call of one of cRtlMathNames: the name, then '(' after any white space, qualified or not (a
    routine of the chart's own with one of these names counts too). The routine a call is in is
    the one whose 'function' or 'procedure' heading comes last before it in the same file. }
  TRtlMathCounter = class(TWordWalker)
    Current: TSourceFile;
    Routine: string;
    procedure OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer); override;
  end;

procedure TRtlMathCounter.OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer);
var
  c, name: string;
  i, j, k, n: Integer;
begin
  if AFile <> Current then
  begin
    Current := AFile;
    Routine := '';
  end;
  c := AFile.Code;
  n := Length(c);
  if (AWord = 'function') or (AWord = 'procedure') then
  begin
    name := HeadingName(c, AEnd);
    if name <> '' then
      Routine := name;
    Exit;
  end;
  for k := 0 to High(cRtlMathNames) do
    if AWord = cRtlMathNames[k] then
    begin
      j := AEnd;
      while (j <= n) and (c[j] in [' ', #9, #10, #13]) do
        Inc(j);
      if (j > n) or (c[j] <> '(') then
        Exit;
      for i := 0 to High(cRtlMathAllowed) do
        if (Lower(AFile.Name) = cRtlMathAllowed[i, 0]) and (Routine = cRtlMathAllowed[i, 1]) and
           (AWord = cRtlMathAllowed[i, 2]) then
          Exit;
      Finds.Add(AFile, LineOf(AFile, AStart), AWord);
      Exit;
    end;
end;

{ The run-time library's trigonometric, logarithmic and power functions differ between FPC, dcc32
  and dcc64 in the last bits (and from V8's, which upstream's answers come from); JsMath's TyJs*
  are fdlibm, as V8 is, and give the same bits under FPC and dcc64 (under dcc32 the x87 may leave
  a result a unit off in the last place). }
procedure TAdvChartDelphiSyntaxTest.TestRtlMathFunctions;
var
  w: TRtlMathCounter;
begin
  w := TRtlMathCounter.Create;
  try
    w.Walk(SourceFiles);
    w.Finds.Check('calls of the run-time library''s trigonometric, logarithmic and power functions ' +
      '(call JsMath''s instead: TyJsSin, TyJsCos, TyJsTan, TyJsAtan for ArcTan, TyJsAtan2 for ' +
      'ArcTan2, TyJsAcos for ArcCos, TyJsAsin for ArcSin, TyJsPow for Power and IntPower, TyJsLog ' +
      'for Ln, TyJsLog10 for Log10; for any other, add its fdlibm transcription to JsMath first)',
      ExpRtlMathCalls);
  finally
    w.Free;
  end;
end;

const
  { the run-time library's conversions between numbers and text, lower case }
  cRtlNumberTextNames: array[0..27] of string = ('strtofloat', 'strtofloatdef', 'trystrtofloat',
    'texttofloat', 'floattostr', 'floattostrf', 'floattotext', 'floattotextfmt', 'floattodecimal',
    'formatfloat', 'currtostr', 'strtocurr', 'val', 'strtoint', 'strtointdef', 'trystrtoint',
    'strtoint64', 'strtoint64def', 'trystrtoint64', 'strtouint', 'trystrtouint', 'strtouint64',
    'trystrtouint64', 'strtoqword', 'trystrtoqword', 'strtobool', 'strtobooldef', 'trystrtobool');
  { where they may stay, as (file, routine), lower case, '*' for every routine of the file:
    tyControls.NumberText, which is FPC's conversions themselves, and TyChartNumToStr, whose
    FormatFloat nothing in source/ calls (only tests do; FPC's FormatFloat would be about 540
    more lines to port) }
  cRtlNumberTextAllowed: array[0..1, 0..1] of string = (
    ('tycontrols.numbertext.pas', '*'),
    ('tycontrols.advancechart.handlers.pas', 'tychartnumtostr'));

{ True when the text at APos of AFile is in a place cRtlNumberTextAllowed names. }
function NumberTextAllowed(AFile: TSourceFile; APos: Integer): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to High(cRtlNumberTextAllowed) do
    if Lower(AFile.Name) = cRtlNumberTextAllowed[i, 0] then
      if (cRtlNumberTextAllowed[i, 1] = '*') or
         (RoutineAt(AFile, APos) = cRtlNumberTextAllowed[i, 1]) then
        Exit(True);
end;

{ True when the string literal ALiteral holds a format specifier of a floating-point type as
  Format reads one: '%', an optional index, '-', width, '.' and precision (digits, '*', ':', '-'
  and '.' in any order), then g, e, f, n or m in either case. '%%' is a percent sign. }
function HasFloatFormatSpec(const ALiteral: string): Boolean;
var
  i, j, n: Integer;
begin
  Result := False;
  n := Length(ALiteral);
  i := 1;
  while i <= n do
    if ALiteral[i] <> '%' then
      Inc(i)
    else if (i < n) and (ALiteral[i + 1] = '%') then
      Inc(i, 2)
    else
    begin
      j := i + 1;
      while (j <= n) and (ALiteral[j] in ['0'..'9', '*', ':', '-', '.']) do
        Inc(j);
      if (j <= n) and (ALiteral[j] in ['g', 'e', 'f', 'n', 'm', 'G', 'E', 'F', 'N', 'M']) then
        Exit(True);
      i := j;
    end;
end;

type
  { A call of one of cRtlNumberTextNames outside cRtlNumberTextAllowed: the name, then '(' after
    any white space, qualified or not (a routine of the chart's own with one of these names
    counts too, its heading included). }
  TRtlNumberTextCounter = class(TWordWalker)
    procedure OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer); override;
  end;

procedure TRtlNumberTextCounter.OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer);
var
  c: string;
  j, k: Integer;
begin
  c := AFile.Code;
  for k := 0 to High(cRtlNumberTextNames) do
    if AWord = cRtlNumberTextNames[k] then
    begin
      j := AEnd;
      while (j <= Length(c)) and (c[j] in [' ', #9, #10, #13]) do
        Inc(j);
      if (j <= Length(c)) and (c[j] = '(') and not NumberTextAllowed(AFile, AStart) then
        Finds.Add(AFile, LineOf(AFile, AStart), AWord);
      Exit;
    end;
end;

{ The run-time library's conversions between numbers and text are not the same under FPC and
  Delphi: in the digits they write, the texts they accept (FPC's Val takes '%101', '&17' and a
  leading tab, wraps a 64-bit value into an Integer and refuses a text over 255 characters) and
  the values they read. tyControls.NumberText is FPC 3.2.2's own code, ported so that both
  compilers run it: under FPC it gives the run-time library's results bit for bit
  (test.advchart.numbertext), and the same under Delphi. A float's format specifier in a string
  ('%g', '%.2f', '%e', '%n', '%m') is that library's conversion inside Format, so the literals are
  checked too: every string literal, whether a format string or not (the literals come first in
  the places a failure lists). Str is not checked: source/ has eleven local functions of that
  name, none of them a conversion. }
procedure TAdvChartDelphiSyntaxTest.TestRtlNumberText;
var
  w: TRtlNumberTextCounter;
  f: TSourceFile;
  i, k: Integer;
begin
  Load;
  w := TRtlNumberTextCounter.Create;
  try
    for i := 0 to Files.Count - 1 do
    begin
      f := FileAt(i);
      for k := 0 to High(f.Segs) do
        if (f.Segs[k].Kind = pskString) and
           HasFloatFormatSpec(Copy(f.Text, f.Segs[k].Start, f.Segs[k].Len)) and
           not NumberTextAllowed(f, f.Segs[k].Start) then
          w.Finds.Add(f, f.Segs[k].Line, 'a float format specifier');
    end;
    w.Walk(SourceFiles);
    w.Finds.Check('conversions between numbers and text through the run-time library, as calls ' +
      'or as a float''s format specifier in a string (use tyControls.NumberText, which gives FPC''s ' +
      'results under both compilers: TyValFloat for Val of a Double, TyTextToFloat for ' +
      'TryStrToFloat and StrToFloatDef, TyFloatToStr for FloatToStr, TyFloatToStrG for ' +
      'FloatToStrF(x, ffGeneral, p, d) and Format''s %g, TyValInt and the Ty* namesakes of the integer ' +
      'readers; or TyJs* where JavaScript''s semantics are wanted)', ExpRtlNumberText);
  finally
    w.Free;
  end;
end;

type
  { A call of LoadFromFile or LoadFromStream as a method: a '.' before the name and a '(' after it,
    white space allowed between. test.support.rtl, whose TyTestLoadLines is the place that reads a
    file so, does not count. A call with no '.' before it (with sl do LoadFromFile(...)) gets
    through; the set has none. }
  TLoadCallCounter = class(TWordWalker)
    procedure OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer); override;
  end;

procedure TLoadCallCounter.OnWord(AFile: TSourceFile; const AWord: string; AStart, AEnd: Integer);
var
  c: string;
  i, j: Integer;
begin
  if ((AWord <> 'loadfromfile') and (AWord <> 'loadfromstream')) or
     (Lower(AFile.Name) = 'test.support.rtl.pas') then
    Exit;
  c := AFile.Code;
  i := AStart - 1;
  while (i >= 1) and (c[i] in [' ', #9, #10, #13]) do
    Dec(i);
  j := AEnd;
  while (j <= Length(c)) and (c[j] in [' ', #9, #10, #13]) do
    Inc(j);
  if (i >= 1) and (c[i] = '.') and (j <= Length(c)) and (c[j] = '(') then
    Finds.Add(AFile, LineOf(AFile, AStart), AWord);
end;

{ Delphi's TStrings.LoadFromFile and LoadFromStream decode the ANSI code page unless given an
  encoding, where FPC's string takes the file's bytes as they are: a UTF-8 fixture read so loses
  its characters under Delphi. The neutral tests read files through test.support.rtl. }
procedure TAdvChartDelphiSyntaxTest.TestNeutralTestsReadFilesAsUtf8;
var
  w: TLoadCallCounter;
begin
  w := TLoadCallCounter.Create;
  try
    w.Walk(NeutralTestSet);
    w.Finds.Check('LoadFromFile or LoadFromStream in the neutral tests outside test.support.rtl ' +
      '(Delphi decodes the ANSI code page; read a file through test.support.rtl: TyTestLoadLines for ' +
      'its lines, TyTestReadText for its text, TyTestReadBytes for its bytes)', ExpNeutralTestLoadCalls);
  finally
    w.Free;
  end;
end;

{ Every rule above reads the neutral test set: a set that came out short (a moved folder, a
  misspelt include) would let them pass on fewer files. }
procedure TAdvChartDelphiSyntaxTest.TestTheNeutralTestSetIsComplete;
begin
  AssertTrue(Format('found %d units in the neutral test set (the units of tests/ and tests/support/ ' +
    'that include tyadvchart.tests.inc), expected at least %d', [NeutralTestSet.Count,
    MinNeutralTestUnits]), NeutralTestSet.Count >= MinNeutralTestUnits);
end;

{ The names of the first uses clause of the Pascal text AText, lower case, in order: what lies in its
  code between the word uses and the next ';', split at the commas, white space removed. }
function UsesClause(const AText: string): TStringList;
var
  c, item: string;
  i, p, q: Integer;
begin
  Result := TStringList.Create;
  c := Lower(TyPasCodeOnly(AText));
  p := 0;
  i := 1;
  while (p = 0) and (i + 3 <= Length(c)) do
  begin
    if (Copy(c, i, 4) = 'uses') and ((i = 1) or not IsIdentChar(c[i - 1])) and
       ((i + 4 > Length(c)) or not IsIdentChar(c[i + 4])) then
      p := i + 4;
    Inc(i);
  end;
  if p = 0 then
    Exit;
  q := p;
  while (q <= Length(c)) and (c[q] <> ';') do
    Inc(q);
  item := '';
  for i := p to q do
    if (i = q) or (c[i] = ',') then
    begin
      Result.Add(item);
      item := '';
    end
    else if not (c[i] in [' ', #9, #10, #13]) then
      item := item + c[i];
end;

{ delphi/tests/tyadvchart_dtests.dpr is the program that runs the neutral test set under Delphi:
  the units its uses clause lists after tyconsolerunner are exactly the set, those that
  tests/tyadvchart_tests.lpr's uses clause lists in its order, so that each suite registers in the
  order FPC registers it (scripts/delphi-probe.py --tests compares the two lists of tests line by
  line), then those it does not list (the Lazarus runner reaches them through other units) in the
  set's order. }
procedure TAdvChartDelphiSyntaxTest.TestTheDelphiRunnerListsTheSet;
var
  root, dprName, name: string;
  dpr, lpr, members, wanted, got: TStringList;
  i, k: Integer;
begin
  root := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..') + PathDelim;
  dprName := root + 'delphi' + PathDelim + 'tests' + PathDelim + 'tyadvchart_dtests.dpr';
  AssertTrue('the Delphi test runner delphi/tests/tyadvchart_dtests.dpr exists (' + dprName + ')',
    FileExists(dprName));
  members := TStringList.Create;
  wanted := TStringList.Create;
  got := TStringList.Create;
  dpr := nil;
  lpr := nil;
  try
    for i := 0 to NeutralTestSet.Count - 1 do
    begin
      name := Lower(TSourceFile(NeutralTestSet[i]).Name);
      members.Add(Copy(name, 1, Length(name) - Length('.pas')));
    end;
    lpr := UsesClause(ReadWhole(root + 'tests' + PathDelim + 'tyadvchart_tests.lpr'));
    for i := 0 to lpr.Count - 1 do
      if members.IndexOf(lpr[i]) >= 0 then
        wanted.Add(lpr[i]);
    for i := 0 to members.Count - 1 do
      if lpr.IndexOf(members[i]) < 0 then
        wanted.Add(members[i]);
    dpr := UsesClause(ReadWhole(dprName));
    k := dpr.IndexOf('tyconsolerunner');
    AssertTrue('delphi/tests/tyadvchart_dtests.dpr''s uses names tyconsolerunner', k >= 0);
    for i := k + 1 to dpr.Count - 1 do
      got.Add(dpr[i]);
    for i := 0 to wanted.Count - 1 do
      if (i >= got.Count) or (got[i] <> wanted[i]) then
        if i >= got.Count then
          Fail(Format('delphi/tests/tyadvchart_dtests.dpr lists %d units after tyconsolerunner, the neutral ' +
            'test set has %d; the first one missing is %s (number %d in the order wanted)',
            [got.Count, wanted.Count, wanted[i], i + 1]))
        else
          Fail(Format('delphi/tests/tyadvchart_dtests.dpr, unit %d after tyconsolerunner: expected %s (the ' +
            'neutral test set in tests/tyadvchart_tests.lpr''s order, then the rest of it in its own), found %s',
            [i + 1, wanted[i], got[i]]));
    AssertEquals('units after tyconsolerunner in delphi/tests/tyadvchart_dtests.dpr (the neutral test set ' +
      'has ' + IntToStr(wanted.Count) + ')', wanted.Count, got.Count);
  finally
    dpr.Free;
    lpr.Free;
    got.Free;
    wanted.Free;
    members.Free;
  end;
end;

initialization
  RegisterTest(TPascalScanTest);
  RegisterTest(TAdvChartDelphiSyntaxTest);
end.
