unit tyControls.RtlCompat;
{ Delphi side of a unit that exists twice: the names FPC's System, SysUtils and Classes have and Delphi's RTL
  lacks, as far as the core units use them. The Lazarus side (delphi/core/lazarus) is empty: FPC declares
  every one of them itself. }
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

implementation

var
  GPropertyNotFound: TPropertyNotFoundEvent;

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
