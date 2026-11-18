unit tyControls.RtlCompat;
{ Delphi side of a unit that exists twice: the names FPC's System, SysUtils and Classes have and Delphi's RTL
  lacks, as far as the core units use them, and the three routines that turn bytes into text as FPC's
  strings hold it. The Lazarus side (delphi/core/lazarus) declares only those three: FPC has all the rest. }
{$I tyControls.Compiler.inc}
interface

uses
  System.SysUtils, System.Classes;

const
  LineEnding = sLineBreak;

type
  TStringArray = TArray<string>;
  TFPList = TList;
  SizeInt = NativeInt;
  PtrInt = NativeInt;
  PtrUInt = NativeUInt;

  { FPC's Classes: tyControls.Types reads past the properties TyControls 3.x wrote with the event
    TReader.OnPropertyNotFound and with TReader.Driver.SkipValue. Delphi's TReader has SkipValue itself, and
    no such event: the handler given here is kept, for the code that restores it, but Delphi's reader never
    calls it. No form file written by TyControls 3.x exists under Delphi. }
  TPropertyNotFoundEvent = procedure(Reader: TReader; Instance: TPersistent;
    var PropName: string; IsPath: Boolean; var Handled, Skip: Boolean) of object;

  TTyReaderHelper = class helper for TReader
  private
    function GetPropertyNotFound: TPropertyNotFoundEvent;
    procedure SetPropertyNotFound(const AValue: TPropertyNotFoundEvent);
  public
    { FPC: the reader's driver. Here the reader itself, which has SkipValue. }
    function Driver: TReader;
    property OnPropertyNotFound: TPropertyNotFoundEvent read GetPropertyNotFound write SetPropertyNotFound;
  end;

{ The lines of a text file or stream, as FPC's TStrings.LoadFromFile and LoadFromStream give them: a byte order
  mark for UTF-16 (either order) or UTF-8 says what the bytes are and is dropped; without one they are read as
  UTF-8, an invalid sequence becoming U+FFFD. A line ends at CR, LF or CR LF; a last line needs no end. The
  stream is read from where it stands. }
procedure TyLoadTextFile(AStrings: TStrings; const AFileName: string);
procedure TyLoadTextStream(AStrings: TStrings; AStream: TStream);

{ The text held in a buffer of bytes: decoded as UTF-8, an invalid sequence becoming U+FFFD. A byte order mark is
  kept, as U+FEFF: FPC's SetString keeps its bytes. }
function TyTextOfBuffer(ABuffer: Pointer; AByteCount: SizeInt): string;

implementation

uses
  tyfclutf8;

const
  LOAD_CHUNK = 65536;

var
  GPropertyNotFound: TPropertyNotFoundEvent;

{ From where the stream stands to its end, by reading until a read comes back short. }
function RestOfStream(AStream: TStream): TBytes;
var
  used, got: Integer;
begin
  used := 0;
  repeat
    SetLength(Result, used + LOAD_CHUNK);
    got := AStream.Read(Result[used], LOAD_CHUNK);
    Inc(used, got);
  until got <> LOAD_CHUNK;
  SetLength(Result, used);
end;

function Utf16Text(const ABytes: TBytes; ABigEndian: Boolean): string;
var
  i: Integer;
begin
  SetLength(Result, (Length(ABytes) - 2) div 2);
  for i := 1 to Length(Result) do
    if ABigEndian then
      Result[i] := Char((ABytes[2 * i] shl 8) or ABytes[2 * i + 1])
    else
      Result[i] := Char(ABytes[2 * i] or (ABytes[2 * i + 1] shl 8));
end;

{ What FPC's LoadFromStream makes of the bytes, in the order it looks for the marks. }
function TextOfFileBytes(const ABytes: TBytes): string;
var
  n: Integer;
begin
  n := Length(ABytes);
  if (n >= 2) and (ABytes[0] = $FF) and (ABytes[1] = $FE) then
    Result := Utf16Text(ABytes, False)
  else if (n >= 2) and (ABytes[0] = $FE) and (ABytes[1] = $FF) then
    Result := Utf16Text(ABytes, True)
  else if (n >= 3) and (ABytes[0] = $EF) and (ABytes[1] = $BB) and (ABytes[2] = $BF) then
    Result := TyFclUtf8Decode(Copy(ABytes, 3, n - 3))
  else
    Result := TyFclUtf8Decode(ABytes);
end;

{ AText's lines into AStrings. Delphi's own TStrings.Text stops at a #0, which FPC's does not. }
procedure SetLines(AStrings: TStrings; const AText: string);
var
  start, p, n: Integer;
begin
  AStrings.BeginUpdate;
  try
    AStrings.Clear;
    n := Length(AText);
    start := 1;
    while start <= n do
    begin
      p := start;
      while (p <= n) and (AText[p] <> #10) and (AText[p] <> #13) do
        Inc(p);
      AStrings.Add(Copy(AText, start, p - start));
      if (p <= n) and (AText[p] = #13) then
        Inc(p);
      if (p <= n) and (AText[p] = #10) then
        Inc(p);
      start := p;
    end;
  finally
    AStrings.EndUpdate;
  end;
end;

procedure TyLoadTextStream(AStrings: TStrings; AStream: TStream);
begin
  SetLines(AStrings, TextOfFileBytes(RestOfStream(AStream)));
end;

procedure TyLoadTextFile(AStrings: TStrings; const AFileName: string);
var
  stream: TFileStream;
begin
  stream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    TyLoadTextStream(AStrings, stream);
  finally
    stream.Free;
  end;
end;

function TyTextOfBuffer(ABuffer: Pointer; AByteCount: SizeInt): string;
var
  bytes: TBytes;
begin
  SetLength(bytes, AByteCount);
  if AByteCount > 0 then
    Move(ABuffer^, bytes[0], AByteCount);
  Result := TyFclUtf8Decode(bytes);
end;

function TTyReaderHelper.Driver: TReader;
begin
  Result := Self;
end;

function TTyReaderHelper.GetPropertyNotFound: TPropertyNotFoundEvent;
begin
  Result := GPropertyNotFound;
end;

procedure TTyReaderHelper.SetPropertyNotFound(const AValue: TPropertyNotFoundEvent);
begin
  GPropertyNotFound := AValue;
end;

end.
