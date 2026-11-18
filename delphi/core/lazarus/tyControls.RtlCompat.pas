unit tyControls.RtlCompat;
{ Lazarus side of a unit that exists twice. Under Delphi, the other side (delphi/core-delphi) also declares the
  names FPC's RTL has and Delphi's lacks: LineEnding, TStringArray, TFPList, SizeInt, PtrInt, PtrUInt and
  what tyControls.Types uses of TReader. FPC has all of them, so this side declares only the three routines
  that both sides have, each doing here exactly what the core units did before they called it. }
{$I tyControls.Compiler.inc}
interface

uses
  Classes;

{ The lines of a text file or stream: TStrings.LoadFromFile and LoadFromStream. FPC keeps the bytes as they are,
  except that a byte order mark (UTF-8, or UTF-16 in either order) is dropped and says what they are. }
procedure TyLoadTextFile(AStrings: TStrings; const AFileName: string); inline;
procedure TyLoadTextStream(AStrings: TStrings; AStream: TStream); inline;

{ The text held in a buffer of bytes: SetString(Result, PChar(ABuffer), AByteCount). }
function TyTextOfBuffer(ABuffer: Pointer; AByteCount: SizeInt): string; inline;

implementation

procedure TyLoadTextFile(AStrings: TStrings; const AFileName: string);
begin
  AStrings.LoadFromFile(AFileName);
end;

procedure TyLoadTextStream(AStrings: TStrings; AStream: TStream);
begin
  AStrings.LoadFromStream(AStream);
end;

function TyTextOfBuffer(ABuffer: Pointer; AByteCount: SizeInt): string;
begin
  SetString(Result, PChar(ABuffer), AByteCount);
end;

end.
