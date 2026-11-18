unit tyControls.FwGraphics;
{ Delphi side of a unit that exists twice: the names of the LCL's Graphics unit that tyControls.Types and
  tyControls.SystemTheme use, without a framework. TColor and TFontStyles are System.UITypes', the types
  VCL and FMX both use. The routines compute what the LCL's compute; a system colour is read with
  GetSysColor on Windows, as the LCL's Win32 widgetset does. The Lazarus side is in delphi/core/lazarus. }
{$I tyControls.Compiler.inc}
interface

uses
  System.UITypes;

type
  TColor = System.UITypes.TColor;
  TFontStyle = System.UITypes.TFontStyle;
  TFontStyles = System.UITypes.TFontStyles;

const
  fsBold = System.UITypes.TFontStyle.fsBold;
  fsItalic = System.UITypes.TFontStyle.fsItalic;
  fsUnderline = System.UITypes.TFontStyle.fsUnderline;
  fsStrikeOut = System.UITypes.TFontStyle.fsStrikeOut;
  { the LCL's values: SYS_COLOR_BASE or COLOR_WINDOW, COLOR_WINDOWTEXT, COLOR_HIGHLIGHT }
  clWindow = TColor($80000005);
  clWindowText = TColor($80000008);
  clHighlight = TColor($8000000D);

function RGBToColor(R, G, B: Byte): TColor;
{ the $00BBGGRR value of Color; a system colour is looked up. Without Windows there is no table to look it
  up in, and its low 24 bits are returned. }
function ColorToRGB(Color: TColor): Longint;
procedure RedGreenBlue(rgb: Cardinal; out Red, Green, Blue: Byte);

implementation

{$IFDEF MSWINDOWS}
uses
  Winapi.Windows;

const
  SysColorBase = Cardinal($80000000);
  { the LCL's own index for a form's background; its Win32 widgetset answers it with COLOR_BTNFACE }
  ColorIndexForm = 31;
{$ENDIF}

function RGBToColor(R, G, B: Byte): TColor;
begin
  Result := (B shl 16) or (G shl 8) or R;
end;

function ColorToRGB(Color: TColor): Longint;
{$IFDEF MSWINDOWS}
var
  index: Integer;
{$ENDIF}
begin
  Result := Color;
  {$IFDEF MSWINDOWS}
  if (Cardinal(Color) and SysColorBase) <> 0 then
  begin
    index := Color and $FF;
    if index = ColorIndexForm then
      index := COLOR_BTNFACE;
    Result := Longint(GetSysColor(index));
  end;
  {$ENDIF}
  Result := Result and $FFFFFF;
end;

procedure RedGreenBlue(rgb: Cardinal; out Red, Green, Blue: Byte);
begin
  Red := rgb and $FF;
  Green := (rgb shr 8) and $FF;
  Blue := (rgb shr 16) and $FF;
end;

end.
