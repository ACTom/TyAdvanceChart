unit test.advchart.corecopy;
{ Holds the copy of the TyControls core units under delphi/core to delphi/core/CHECKSUMS, and keeps
  that folder away from Lazarus. The copy is for Delphi only, and an edit to it is allowed only with
  the proof that it changes nothing on Lazarus: scripts/core-copy-check.py makes that proof and is
  what writes CHECKSUMS. A checksum is FNV-1a 64 of a file's bytes after every CRLF became LF, the
  same value the script computes, so a checkout with either line ending passes. }
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, fpcunit, testregistry;

type
  TAdvChartCoreCopyTest = class(TTestCase)
  published
    procedure TestChecksumsMatch;
    procedure TestEveryCopiedFileIsListed;
    procedure TestLazarusProjectsDoNotNameTheDelphiFolder;
  end;

implementation

const
  FnvOffset = QWord($CBF29CE484222325);
  FnvPrime = QWord($100000001B3);
  // Fewer listed or found files than this means the folder was not found or the list was cut.
  MinCopiedFiles = 20;
  KeepFile = '.gitkeep';
  // The top-level folder Lazarus must never compile, and the package a walk of the repository must find.
  DelphiFolder = 'delphi';
  ChartPackage = 'tyadvancechart.lpk';
  EditHint = 'The copy under delphi/core was changed; a change there only counts after '
    + '"python scripts/core-copy-check.py run --write" has proved that Lazarus builds and tests '
    + 'stay the same. ';

function RepoRoot: string;
begin
  Result := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..') + PathDelim;
end;

function CoreDir: string;
begin
  Result := RepoRoot + 'delphi' + PathDelim + 'core' + PathDelim;
end;

function NativePath(const ARelative: string): string;
begin
  Result := StringReplace(ARelative, '/', PathDelim, [rfReplaceAll]);
end;

function ReadWhole(const AFileName: string): string;
var
  fs: TFileStream;
begin
  Result := '';
  fs := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, fs.Size);
    if fs.Size > 0 then
      fs.ReadBuffer(Result[1], fs.Size);
  finally
    fs.Free;
  end;
end;

{$PUSH}{$Q-}{$R-}
{ FNV-1a 64 of AData as if every CRLF in it were LF. The multiplication wraps by definition. }
function ChecksumOf(const AData: string): string;
var
  i, n: SizeInt;
  value: QWord;
begin
  value := FnvOffset;
  n := Length(AData);
  for i := 1 to n do
  begin
    if (AData[i] = #13) and (i < n) and (AData[i + 1] = #10) then
      Continue;
    value := (value xor QWord(Ord(AData[i]))) * FnvPrime;
  end;
  Result := LowerCase(IntToHex(value, 16));
end;
{$POP}

{ The lines of CHECKSUMS, split into the paths and their values at the same indexes. TStringList
  takes LF and CRLF alike, so the list file may have either line ending. }
procedure LoadChecksums(APaths, AValues: TStrings);
var
  lines: TStringList;
  i: Integer;
begin
  lines := TStringList.Create;
  try
    lines.LoadFromFile(CoreDir + 'CHECKSUMS');
    for i := 0 to lines.Count - 1 do
    begin
      if (Length(lines[i]) < 18) or (lines[i][17] <> ' ') then
        raise Exception.CreateFmt('CHECKSUMS line %d is not "<16 hex digits> <path>": %s',
          [i + 1, lines[i]]);
      AValues.Add(Copy(lines[i], 1, 16));
      APaths.Add(Copy(lines[i], 18, MaxInt));
    end;
  finally
    lines.Free;
  end;
end;

{ Every file under ADir and its subfolders except .gitkeep, as ARelative + its path with '/'. }
procedure CollectFiles(const ADir, ARelative: string; AFiles: TStrings);
var
  sr: TSearchRec;
begin
  if FindFirst(ADir + '*', faAnyFile, sr) <> 0 then
  begin
    FindClose(sr);
    Exit;
  end;
  try
    repeat
      if (sr.Name = '.') or (sr.Name = '..') then
        Continue;
      if (sr.Attr and faDirectory) <> 0 then
        CollectFiles(ADir + sr.Name + PathDelim, ARelative + sr.Name + '/', AFiles)
      else if sr.Name <> KeepFile then
        AFiles.Add(ARelative + sr.Name);
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
end;

{ Every .lpk and .lpi under ADir and its subfolders, as ARelative + its path with '/'. Leaves out the
  top-level delphi folder and every file or folder whose name starts with a dot (.git, a tool's folder),
  as scripts/core-copy-check.py verify does. }
procedure CollectProjects(const ADir, ARelative: string; AFiles: TStrings);
var
  sr: TSearchRec;
  ext: string;
begin
  if FindFirst(ADir + '*', faAnyFile, sr) <> 0 then
  begin
    FindClose(sr);
    Exit;
  end;
  try
    repeat
      if (sr.Name = '') or (sr.Name[1] = '.') then
        Continue;
      if (sr.Attr and faDirectory) <> 0 then
      begin
        if (ARelative <> '') or (LowerCase(sr.Name) <> DelphiFolder) then
          CollectProjects(ADir + sr.Name + PathDelim, ARelative + sr.Name + '/', AFiles);
      end
      else
      begin
        ext := LowerCase(ExtractFileExt(sr.Name));
        if (ext = '.lpk') or (ext = '.lpi') then
          AFiles.Add(ARelative + sr.Name);
      end;
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
end;

procedure TAdvChartCoreCopyTest.TestChecksumsMatch;
var
  paths, values: TStringList;
  problems, fileName, actual: string;
  i: Integer;
begin
  problems := '';
  paths := TStringList.Create;
  values := TStringList.Create;
  try
    LoadChecksums(paths, values);
    AssertTrue('CHECKSUMS lists only ' + IntToStr(paths.Count) + ' files', paths.Count >= MinCopiedFiles);
    for i := 0 to paths.Count - 1 do
    begin
      fileName := CoreDir + NativePath(paths[i]);
      if not FileExists(fileName) then
      begin
        problems := problems + paths[i] + ': listed in CHECKSUMS, no such file; ';
        Continue;
      end;
      actual := ChecksumOf(ReadWhole(fileName));
      if actual <> values[i] then
        problems := problems + paths[i] + ': checksum is ' + actual + ', CHECKSUMS says ' + values[i] + '; ';
    end;
  finally
    values.Free;
    paths.Free;
  end;
  if problems <> '' then
    Fail(EditHint + problems);
end;

procedure TAdvChartCoreCopyTest.TestEveryCopiedFileIsListed;
var
  paths, values, found: TStringList;
  problems: string;
  i: Integer;
begin
  problems := '';
  paths := TStringList.Create;
  values := TStringList.Create;
  found := TStringList.Create;
  try
    paths.CaseSensitive := True;
    LoadChecksums(paths, values);
    CollectFiles(CoreDir + 'units' + PathDelim, 'units/', found);
    CollectFiles(CoreDir + 'lazarus' + PathDelim, 'lazarus/', found);
    AssertTrue('found only ' + IntToStr(found.Count) + ' files under delphi/core',
      found.Count >= MinCopiedFiles);
    for i := 0 to found.Count - 1 do
      if paths.IndexOf(found[i]) < 0 then
        problems := problems + found[i] + ': not listed in CHECKSUMS; ';
  finally
    found.Free;
    values.Free;
    paths.Free;
  end;
  if problems <> '' then
    Fail(EditHint + problems);
end;

procedure TAdvChartCoreCopyTest.TestLazarusProjectsDoNotNameTheDelphiFolder;
var
  projects: TStringList;
  i: Integer;
  text: string;
begin
  projects := TStringList.Create;
  try
    CollectProjects(RepoRoot, '', projects);
    AssertTrue('the walk for Lazarus projects found no ' + ChartPackage + ', so it did not start at the '
      + 'repository''s root', projects.IndexOf(ChartPackage) >= 0);
    for i := 0 to projects.Count - 1 do
    begin
      text := LowerCase(ReadWhole(RepoRoot + NativePath(projects[i])));
      AssertTrue(projects[i] + ' names the delphi folder: Lazarus must never compile what is under '
        + 'delphi/, the copy under delphi/core included',
        (Pos('delphi/', text) = 0) and (Pos('delphi\', text) = 0));
    end;
  finally
    projects.Free;
  end;
end;

initialization
  RegisterTest(TAdvChartCoreCopyTest);
end.
