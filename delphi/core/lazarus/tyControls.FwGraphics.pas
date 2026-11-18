unit tyControls.FwGraphics;
{ Lazarus side of a unit that exists twice: the few names of the LCL's Graphics unit that tyControls.Types
  and tyControls.SystemTheme use, passed on unchanged (aliases of the same types, the same constants,
  inline wrappers that call the LCL's routines). The other side (delphi/core-delphi) declares them without
  a framework. }
{$I tyControls.Compiler.inc}
interface

uses
  Graphics, LCLType;

type
  TColor = Graphics.TColor;
  TFontStyle = Graphics.TFontStyle;
  TFontStyles = Graphics.TFontStyles;

const
  fsBold = Graphics.fsBold;
  fsItalic = Graphics.fsItalic;
  fsUnderline = Graphics.fsUnderline;
  fsStrikeOut = Graphics.fsStrikeOut;
  clWindow = Graphics.clWindow;
  clWindowText = Graphics.clWindowText;
  clHighlight = Graphics.clHighlight;

function RGBToColor(R, G, B: Byte): TColor; inline;
function ColorToRGB(Color: TColor): Longint; inline;
procedure RedGreenBlue(rgb: TColorRef; out Red, Green, Blue: Byte); inline;

implementation

function RGBToColor(R, G, B: Byte): TColor;
begin
  Result := Graphics.RGBToColor(R, G, B);
end;

function ColorToRGB(Color: TColor): Longint;
begin
  Result := Graphics.ColorToRGB(Color);
end;

procedure RedGreenBlue(rgb: TColorRef; out Red, Green, Blue: Byte);
begin
  Graphics.RedGreenBlue(rgb, Red, Green, Blue);
end;

end.
