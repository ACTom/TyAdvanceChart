unit tyControls.Bitmap;

{$mode objfpc}{$H+}

{ THE NEUTRAL NAMES OF THE BITMAP AND PIXEL TYPES, Lazarus' side.

  The chart names a bitmap, a pixel, the two draw modes it puts a bitmap
  with and the text layout through this unit, so that the same sources build
  against TyControls' painter here and against the Delphi painter there. On
  Lazarus it is nothing but BGRABitmap's (and the LCL's) own names under
  another spelling: type aliases -- the same types, the same type information
  -- and the same values. Changing anything here changes what the chart is on
  Lazarus.

  The Delphi twin of this unit (same name, another folder) declares the same
  names over its own bitmap. This folder, source/lazarus/, is in the Lazarus
  package and on no Delphi path. }

interface

uses
  Graphics, BGRABitmap, BGRABitmapTypes;

type
  TTyBitmap = TBGRABitmap;
  TTyPixel = TBGRAPixel;
  PTyPixel = PBGRAPixel;
  TTyDrawMode = TDrawMode;
  TTextLayout = Graphics.TTextLayout;

const
  tydmSet = dmSet;
  tydmLinearBlend = dmLinearBlend;
  tlTop = Graphics.tlTop;
  tlCenter = Graphics.tlCenter;
  tlBottom = Graphics.tlBottom;

var
  { BGRABitmap's own two pixels, under these names: the same variables }
  TyPixelTransparent: TTyPixel absolute BGRAPixelTransparent;
  TyPixelBlack: TTyPixel absolute BGRABlack;

{ the pixel of these channels: BGRA(ARed, AGreen, ABlue, AAlpha) }
function TyPixel(ARed, AGreen, ABlue, AAlpha: Byte): TTyPixel; inline;

implementation

function TyPixel(ARed, AGreen, ABlue, AAlpha: Byte): TTyPixel;
begin
  Result := BGRA(ARed, AGreen, ABlue, AAlpha);
end;

end.
