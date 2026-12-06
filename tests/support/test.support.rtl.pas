unit test.support.rtl;
{$I ../tyadvchart.tests.inc}
{ What the neutral tests ask of the run-time library that FPC and Delphi spell or do differently.
  Delphi's TStrings.LoadFromFile decodes the ANSI code page unless given an encoding, and its string
  is UTF-16: the neutral tests read their files here (TAdvChartDelphiSyntaxTest checks that no other
  unit of the set calls LoadFromFile or LoadFromStream). }
interface

uses
  Classes;

{ the bytes the heap holds now (FPC: GetFPCHeapStatus.CurrHeapUsed) }
function TyTestHeapUsed: Int64;
{ UTC minus local time, in minutes, now (FPC: GetLocalTimeOffset) }
function TyTestLocalTimeOffset: Integer;
{ AList.LoadFromFile, the file read as UTF-8 under Delphi too (Delphi's default is the ANSI code page) }
procedure TyTestLoadLines(AList: TStrings; const AFileName: string);
{ a file's bytes as they are, in both }
function TyTestReadBytes(const AFileName: string): RawByteString;
{ a file's text: under FPC its bytes (the string is UTF-8 bytes), under Delphi decoded from UTF-8 }
function TyTestReadText(const AFileName: string): string;
{ a string's length in UTF-8 bytes (FPC: its length) }
function TyTestUtf8Len(const S: string): Integer;

implementation

uses
  SysUtils{$IFNDEF FPC}, DateUtils{$ENDIF};

function TyTestUtf8Len(const S: string): Integer;
begin
{$IFDEF FPC}
  Result := Length(S);
{$ELSE}
  Result := TEncoding.UTF8.GetByteCount(S);
{$ENDIF}
end;

procedure TyTestLoadLines(AList: TStrings; const AFileName: string);
begin
{$IFDEF FPC}
  AList.LoadFromFile(AFileName);
{$ELSE}
  AList.LoadFromFile(AFileName, TEncoding.UTF8);
{$ENDIF}
end;

function TyTestReadBytes(const AFileName: string): RawByteString;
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

function TyTestReadText(const AFileName: string): string;
{$IFDEF FPC}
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
{$ELSE}
begin
  Result := UTF8ToString(TyTestReadBytes(AFileName));
end;
{$ENDIF}

function TyTestHeapUsed: Int64;
{$IFNDEF FPC}
var
  st: TMemoryManagerState;
  i: Integer;
{$ENDIF}
begin
{$IFDEF FPC}
  Result := GetFPCHeapStatus.CurrHeapUsed;
{$ELSE}
  GetMemoryManagerState(st);
  Result := Int64(st.TotalAllocatedMediumBlockSize) + Int64(st.TotalAllocatedLargeBlockSize);
  for i := Low(st.SmallBlockTypeStates) to High(st.SmallBlockTypeStates) do
    Inc(Result, Int64(st.SmallBlockTypeStates[i].AllocatedBlockCount) * st.SmallBlockTypeStates[i].UseableBlockSize);
{$ENDIF}
end;

function TyTestLocalTimeOffset: Integer;
begin
  {$IFDEF FPC}Result := GetLocalTimeOffset;{$ELSE}
  Result := -Round(TTimeZone.Local.UtcOffset.TotalMinutes);
  {$ENDIF}
end;

end.
