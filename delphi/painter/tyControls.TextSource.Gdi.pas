unit tyControls.TextSource.Gdi;

{ TEXT ON WINDOWS, AS WINDOWS DRAWS IT (Delphi only): the GDI text source.

  A port of TyControls' TTyGdiTextRenderer (tyControls.Painter, TyControls 591575de, lines
  1854-2637) and of the parts of BGRABitmap's system font renderer it stands on, without the LCL
  and without BGRABitmap: GDI lays a run out and draws it with DrawText, in the ink's polarity --
  dark ink black on white, light ink white on black -- on a kept memory DC and DIB section, and the
  three channels are read back as the subpixel coverage tyControls.TextSource lays down; a turned
  run is drawn white on black by ExtTextOut with the font turned, and its green channel, through
  BGRA's gamma expansion, is the mask; a line is measured by DrawText(DT_CALCRECT) on a kept DC.
  The original's class comment (1856-1907) says why each choice; this header says how the port
  keeps to it.

  THE FONT IS THE LCL'S. Widths depend on every LOGFONT field, so the font is built exactly as the
  LCL builds one from a TFont on Win32 (TFont.ReferenceNeeded, lcl/include/font.inc 1101-1170, and
  TWin32WidgetSet.CreateFontIndirect, win32winapi.inc 855-875): lfHeight = -Height (the em height),
  lfWidth 0, lfEscapement = lfOrientation = the orientation, lfWeight FW_BOLD or FW_NORMAL,
  lfItalic / lfUnderline / lfStrikeOut 255 or 0, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS,
  CLIP_DEFAULT_PRECIS, the quality (DEFAULT_QUALITY, the original's fqDefault), DEFAULT_PITCH, and
  the face: the name's UTF-8 cut to 31 bytes, 'default' (any case) read as the desktop's message
  font, a height of 0 as the message font's.

  THE MEASURING IS THE LCL'S TOO. A line's size is LCLIntf.DrawText's with DT_CALCRECT: DrawTextW,
  then, for an italic font, the last character's ABC overhang added to the right (win32winapi.inc
  1115-1179). A canvas extent is TCanvas.TextExtent's: GetTextExtentPoint32W, 0 x 0 for ''.

  WHAT IS KEPT, AND WHEN IT IS DROPPED (as in the original). On the main thread only: a measuring
  DC (with a 1 x 1 32-bit DIB, see MeasureSurface), a 24-bit DIB for straight runs and a 32-bit DIB
  for turned ones, as the original's TBitmaps are (top-down, grown in the
  direction a run needs, at most GdiKeptMaxPixels and GdiKeptMaxWidth), the fonts, the sizes
  (GSizes, 32768 at most, cleared when full) and the runs' coverage (GRuns, 8192 runs or 32 MB at
  most, both dropped with the sizes when full). Another thread, a run too big to keep a DIB for,
  and the test switch for one-off surfaces get a DC and DIB of their own, freed after, and no cache.
  DropKept (TyInvalidateTextMeasureCache's TyGdiTextDropKept) frees the measuring DC, the turned
  run's DIB, the fonts and every cached run and size.

  Whether the desktop draws its own text in ClearType is asked of the system at most once a second
  (TyDesktopClearType, 1977-2023).

  NOT PORTED, because nothing the painter draws reaches it: a texture instead of an ink, and
  BGRA's own underline for FreeSans, FreeMono and FreeSerif (an underlined run in those faces is
  underlined by GDI here); the LCL's fallback for a bitmap that is not a DIB section. A DIB that
  cannot be made leaves the run undrawn. }

{$EXCESSPRECISION OFF}
{$POINTERMATH ON}

interface

uses
  System.SysUtils, System.Types, System.Classes, System.UITypes, System.Generics.Collections,
  Winapi.Windows, tyControls.TextSource;

type
  { a run's coverage as kept: W x H pixels, three bytes a pixel (straight) or one (turned) }
  TTyGdiKeptRun = record
    W, H: Integer;
    Cov: TTyTextCoverage;
  end;

  { a memory DC, with a top-down DIB section selected into it when Bits <> nil }
  TTyGdiSurface = record
    DC: HDC;
    Bitmap: HBITMAP;
    SavedBitmap: HGDIOBJ;
    SavedFont: HGDIOBJ;
    Bits: PByte;
    Stride: Integer;
    Width, Height: Integer;
  end;

  TTyGdiPixelMetricEntry = record
    Usage: Integer;
    Name: string;
    Height: Integer;
    Italic: Boolean;
    Bold: Boolean;
    Metric: TTyFontPixelMetric;
  end;

  TTyGdiTextSource = class(TTyTextSource)
  private
    FMeasure: TTyGdiSurface;   { GMeasure: the measuring DC }
    FShot: TTyGdiSurface;      { GShot: straight runs, 24-bit }
    FTurn: TTyGdiSurface;      { GTurn: turned runs, 32-bit }
    FFonts: TDictionary<string, HFONT>;
    FSizes: TDictionary<string, TSize>;
    FRuns: TDictionary<string, TTyGdiKeptRun>;
    FRunBytes: Int64;
    { BGRA's FontPixelMetricArray (bgratext.pas 205-218) }
    FMetrics: array of TTyGdiPixelMetricEntry;
    FMetricCount: Integer;
    function OnMainThread: Boolean;
    function RunCacheOn: Boolean;
    function FontSig(const AFont: TTyTextFont): string;
    function NewFont(const AFont: TTyTextFont; AOrientation: Integer; AQuality: Byte;
      AStyle: TFontStyles): HFONT;
    function KeptFont(const AFont: TTyTextFont; AOrientation: Integer; AQuality: Byte;
      AStyle: TFontStyles): HFONT;
    procedure ReleaseFonts;
    procedure KeepRun(const AKey: string; const ARun: TTyGdiKeptRun; ABytes: Integer);
    procedure DropRuns;
    function MeasureSurface(var ASurface: TTyGdiSurface; out AOneOff: Boolean): Boolean;
    function ExtentOf(const AFont: TTyTextFont; AOrientation: Integer; AQuality: Byte;
      const AText: string): TSize;
    function DrawStraight(const AFont: TTyTextFont; const AText: string;
      ALight, ARightToLeft, AShowPrefix: Boolean; AW, AH, AMX, AMY: Integer;
      out ARun: TTyGdiKeptRun): Boolean;
    function DrawTurned(const AFont: TTyTextFont; AOrientation: Integer; const AText: string;
      const APlace: TTyTurnedRunPlace; AKept: Boolean; out ARun: TTyGdiKeptRun): Boolean;
    procedure ComputeFontVerticalBounds(const AText: string; const AFont: TTyTextFont;
      out ATop, ABottom, ATotalHeight: Integer);
    function ComputeFontPixelMetric(const AFont: TTyTextFont): TTyFontPixelMetric;
    function ComparePixelMetric(AIndex: Integer; const AName: string; AHeight: Integer): Integer;
    procedure FindPixelMetricPos(const AName: string; AHeight: Integer;
      out AStartPos, AEndPos: Integer);
    procedure RemoveOldPixelMetric;
    function GetLCLFontPixelMetric(const AFont: TTyTextFont): TTyFontPixelMetric;
  public
    constructor Create;
    destructor Destroy; override;
    function TextSizeStyle(const AFont: TTyTextFont; const AText: string;
      ARightToLeft, AShowPrefix: Boolean): TSize; override;
    function TextExtent(const AFont: TTyTextFont; const AText: string): TSize; override;
    function FontPixelMetric(const AFont: TTyTextFont): TTyFontPixelMetric; override;
    function RenderRun(const AFont: TTyTextFont; AX, AY: Single; AAlign: TAlignment;
      const AText: string; ALight, ARightToLeft, AShowPrefix: Boolean;
      out ARun: TTyTextRun): Boolean; override;
    function RenderTurnedRun(const AFont: TTyTextFont; AX, AY: Single; AOrientation: Integer;
      AAlign: TAlignment; const AText: string; out ARun: TTyTextRun): Boolean; override;
    function SubpixelText: Boolean; override;
    procedure ForgetSubpixelText; override;
    procedure DropKept; override;
  end;

{ Whether the desktop draws its own text in ClearType (kept for a second), and a way to make the
  next call ask again (TyForgetDesktopClearType, 2784-2789). }
function TyDesktopClearType: Boolean;
procedure TyForgetDesktopClearType;

{ FOR THE TESTS, as the original's (2791-2927): how many times the system was asked; a shift added
  to the clock the kept answer is aged by; answer as if the setting were this one (0 off,
  1 ClearType, -1 ask again); the straight-run DIB made or grown; its handle and size (0 when there
  is none); one-off straight-run DIBs; drop every kept surface, font and run; the run and size
  caches on or off; how many runs are kept; the measuring DC and the turned-run DIB made or grown;
  one-off surfaces for measuring and turned runs, and no caches (the original's switch back to
  BGRA's own per-call paths, TyGdiTextBgraPathsForTest, of which these are the ports); the
  LOGFONT quality the runs and sizes use (DEFAULT_QUALITY; everything kept is dropped). }
function TyDesktopClearTypeAsksForTest: Integer;
procedure TyDesktopClearTypeClockShiftForTest(AMs: Int64);
procedure TyDesktopClearTypeForceForTest(AForce: Integer);
function TyGdiTextBitmapsMade: Integer;
function TyGdiTextKeptBitmapForTest(out AWidth, AHeight: Integer): THandle;
function TyGdiTextOneOffBitmapsForTest: Integer;
procedure TyGdiTextResetForTest;
procedure TyGdiTextRunCacheForTest(AOn: Boolean);
function TyGdiTextRunsKeptForTest: Integer;
function TyGdiTextKeptSurfacesMadeForTest: Integer;
procedure TyGdiTextOneOffSurfacesForTest(AOn: Boolean);
procedure TyGdiTextQualityForTest(AQuality: Byte);

implementation

uses
  System.Math;

const
  { The kept DIBs stay at most this big; a run that would need more -- a very long unwrapped line,
    a huge title -- gets a DIB of its own, freed after (1967-1971). }
  GdiKeptMaxPixels = 4 * 1024 * 1024;
  GdiKeptMaxWidth = 8192;
  { the caches' caps: past either, everything kept is dropped (2069-2074) }
  GdiRunsMaxCount = 8192;
  GdiRunsMaxBytes = 32 * 1024 * 1024;
  GdiSizesMaxCount = 32768;
  { fonts kept at most: past this, every kept font is let go (the LCL keeps its own font handles
    in a process-wide cache; this is that cache's stand-in) }
  GdiFontsMaxCount = 256;
  { BGRA's MaxPixelMetricCount (bgratext.pas 203) }
  MaxPixelMetricCount = 100;

  ClearTypeKeepMs = 1000;
  SPI_GETFONTSMOOTHING = $004A;
  SPI_GETFONTSMOOTHINGTYPE = $200A;
  FE_FONTSMOOTHINGCLEARTYPE = 2;

var
  GGdi: TTyGdiTextSource = nil;

  GClearTypeKnown: Boolean = False;
  GClearType: Boolean = False;
  GClearTypeAskedAt: UInt64 = 0;
  GClearTypeAsks: Integer = 0;
  GClearTypeClockShift: Int64 = 0;
  GClearTypeForced: Integer = -1;

  { the original's class vars, FOR THE TESTS }
  GBitmapsMade: Integer = 0;
  GOneOffs: Integer = 0;
  GKeptMade: Integer = 0;
  GNoRunCache: Boolean = False;
  GOneOffSurfaces: Boolean = False;
  GQuality: Byte = DEFAULT_QUALITY;

  { the desktop's message font, as the LCL reads it once (win32object.inc 30-40) }
  GMessageFontKnown: Boolean = False;
  GMessageFace: string = '';
  GMessageHeight: Integer = 0;

{ ClearType (1977-2023) }

function TyAskDesktopClearType: Boolean;
var
  smooth: BOOL;
  kind: UINT;
begin
  Inc(GClearTypeAsks);
  smooth := False;
  kind := 0;
  Result := SystemParametersInfoW(SPI_GETFONTSMOOTHING, 0, @smooth, 0) and smooth
    and SystemParametersInfoW(SPI_GETFONTSMOOTHINGTYPE, 0, @kind, 0)
    and (kind = FE_FONTSMOOTHINGCLEARTYPE);
end;

function TyDesktopClearType: Boolean;
var
  now: UInt64;
begin
  if GClearTypeForced >= 0 then Exit(GClearTypeForced = 1);
  now := UInt64(Int64(GetTickCount64) + GClearTypeClockShift);
  if not GClearTypeKnown or (now - GClearTypeAskedAt >= ClearTypeKeepMs) then
  begin
    GClearType := TyAskDesktopClearType;
    GClearTypeAskedAt := now;
    GClearTypeKnown := True;
  end;
  Result := GClearType;
end;

procedure TyForgetDesktopClearType;
begin
  GClearTypeKnown := False;
end;

{ fonts }

procedure ReadMessageFont;
var
  ncm: TNonClientMetricsW;
begin
  if GMessageFontKnown then Exit;
  GMessageFontKnown := True;
  FillChar(ncm, SizeOf(ncm), 0);
  ncm.cbSize := SizeOf(ncm);
  if SystemParametersInfoW(SPI_GETNONCLIENTMETRICS, SizeOf(ncm), @ncm, 0) then
  begin
    GMessageFace := ncm.lfMessageFont.lfFaceName;
    GMessageHeight := ncm.lfMessageFont.lfHeight;
  end;
end;

{ The face the LCL gives GDI for a TFont's Name: its UTF-8 cut to the 31 bytes a LOGFONTA holds
  (font.inc 1110-1124), 'default' read as the message font's face (win32winapi.inc 861-871). }
function GdiFaceName(const AName: string): string;
var
  u: TBytes;
  n: Integer;
begin
  u := TEncoding.UTF8.GetBytes(AName);
  n := Length(u);
  if n > LF_FACESIZE - 1 then n := LF_FACESIZE - 1;
  if n = 0 then
    Result := ''
  else
    Result := TEncoding.UTF8.GetString(u, 0, n);
  if CompareText(Result, 'default') = 0 then
  begin
    ReadMessageFont;
    Result := GMessageFace;
  end;
end;

function StyleBits(AStyle: TFontStyles): Integer;
var
  st: TFontStyle;
begin
  Result := 0;
  for st := Low(TFontStyle) to High(TFontStyle) do
    if st in AStyle then Result := Result or (1 shl Ord(st));
end;

function TTyGdiTextSource.NewFont(const AFont: TTyTextFont; AOrientation: Integer;
  AQuality: Byte; AStyle: TFontStyles): HFONT;
const
  LF_BOOL: array[Boolean] of Byte = (0, 255);
  LF_WEIGHT: array[Boolean] of Integer = (FW_NORMAL, FW_BOLD);
var
  lf: TLogFontW;
  face: string;
  i, n: Integer;
begin
  FillChar(lf, SizeOf(lf), 0);
  lf.lfHeight := -AFont.Height;
  lf.lfWidth := 0;
  lf.lfEscapement := AOrientation;
  lf.lfOrientation := AOrientation;
  lf.lfWeight := LF_WEIGHT[TFontStyle.fsBold in AStyle];
  lf.lfItalic := LF_BOOL[TFontStyle.fsItalic in AStyle];
  lf.lfUnderline := LF_BOOL[TFontStyle.fsUnderline in AStyle];
  lf.lfStrikeOut := LF_BOOL[TFontStyle.fsStrikeOut in AStyle];
  lf.lfCharSet := DEFAULT_CHARSET;
  lf.lfOutPrecision := OUT_DEFAULT_PRECIS;
  lf.lfClipPrecision := CLIP_DEFAULT_PRECIS;
  lf.lfQuality := AQuality;
  lf.lfPitchAndFamily := DEFAULT_PITCH;
  face := GdiFaceName(AFont.Name);
  n := Length(face);
  if n > LF_FACESIZE - 1 then n := LF_FACESIZE - 1;
  for i := 1 to n do
    lf.lfFaceName[i - 1] := face[i];
  lf.lfFaceName[n] := #0;
  if lf.lfHeight = 0 then
  begin
    ReadMessageFont;
    lf.lfHeight := GMessageHeight;
  end;
  Result := CreateFontIndirectW(lf);
end;

function TTyGdiTextSource.KeptFont(const AFont: TTyTextFont; AOrientation: Integer;
  AQuality: Byte; AStyle: TFontStyles): HFONT;
var
  key: string;
begin
  key := IntToStr(AFont.Height) + ',' + IntToStr(StyleBits(AStyle)) + ',' + IntToStr(AQuality)
    + ',' + IntToStr(AOrientation) + ',' + AFont.Name;
  if FFonts.TryGetValue(key, Result) then Exit;
  if FFonts.Count >= GdiFontsMaxCount then
    ReleaseFonts;
  Result := NewFont(AFont, AOrientation, AQuality, AStyle);
  if Result <> 0 then
    FFonts.Add(key, Result);
end;

procedure SelectFont(var ASurface: TTyGdiSurface; AFont: HFONT);
var
  old: HGDIOBJ;
begin
  old := SelectObject(ASurface.DC, AFont);
  if ASurface.SavedFont = 0 then
    ASurface.SavedFont := old;
end;

procedure UnselectFont(var ASurface: TTyGdiSurface);
begin
  if (ASurface.DC <> 0) and (ASurface.SavedFont <> 0) then
  begin
    SelectObject(ASurface.DC, ASurface.SavedFont);
    ASurface.SavedFont := 0;
  end;
end;

procedure TTyGdiTextSource.ReleaseFonts;
var
  f: HFONT;
begin
  UnselectFont(FMeasure);
  UnselectFont(FShot);
  UnselectFont(FTurn);
  for f in FFonts.Values do
    DeleteObject(f);
  FFonts.Clear;
end;

{ surfaces }

function NewSurface(AWidth, AHeight, ABitCount: Integer; out ASurface: TTyGdiSurface): Boolean;
var
  bi: TBitmapInfo;
  bits: Pointer;
  ds: TDIBSection;
begin
  FillChar(ASurface, SizeOf(ASurface), 0);
  Result := False;
  ASurface.DC := CreateCompatibleDC(0);
  if ASurface.DC = 0 then Exit;
  if ABitCount > 0 then
  begin
    FillChar(bi, SizeOf(bi), 0);
    bi.bmiHeader.biSize := SizeOf(TBitmapInfoHeader);
    bi.bmiHeader.biWidth := AWidth;
    bi.bmiHeader.biHeight := -AHeight;   { top-down, as the LCL makes its DIB sections }
    bi.bmiHeader.biPlanes := 1;
    bi.bmiHeader.biBitCount := ABitCount;
    bi.bmiHeader.biCompression := BI_RGB;
    bits := nil;
    ASurface.Bitmap := CreateDIBSection(ASurface.DC, bi, DIB_RGB_COLORS, bits, 0, 0);
    FillChar(ds, SizeOf(ds), 0);
    if (ASurface.Bitmap = 0) or (bits = nil)
      or (GetObject(ASurface.Bitmap, SizeOf(ds), @ds) <> SizeOf(ds))
      or (ds.dsBm.bmBits = nil) or (ds.dsBm.bmBitsPixel <> ABitCount) then
    begin
      if ASurface.Bitmap <> 0 then DeleteObject(ASurface.Bitmap);
      DeleteDC(ASurface.DC);
      FillChar(ASurface, SizeOf(ASurface), 0);
      Exit;
    end;
    ASurface.SavedBitmap := SelectObject(ASurface.DC, ASurface.Bitmap);
    ASurface.Bits := ds.dsBm.bmBits;
    ASurface.Stride := ds.dsBm.bmWidthBytes;   { the row length GDI reports }
    ASurface.Width := AWidth;
    ASurface.Height := AHeight;
  end;
  Result := True;
end;

procedure FreeSurface(var ASurface: TTyGdiSurface);
begin
  if ASurface.DC <> 0 then
  begin
    if ASurface.SavedFont <> 0 then SelectObject(ASurface.DC, ASurface.SavedFont);
    if ASurface.SavedBitmap <> 0 then SelectObject(ASurface.DC, ASurface.SavedBitmap);
    DeleteDC(ASurface.DC);
  end;
  if ASurface.Bitmap <> 0 then DeleteObject(ASurface.Bitmap);
  FillChar(ASurface, SizeOf(ASurface), 0);
end;

{ the measuring as the LCL does it }

{ LCLIntf.DrawText on Win32 (win32winapi.inc 1115-1179): DrawTextW; with DT_CALCRECT and an
  italic font, the overhang of the last UTF-16 unit added to the right. }
procedure LclDrawText(ADC: HDC; const AText: string; var ARect: TRect; AFlags: Cardinal;
  AItalic: Boolean);
var
  abc: TABC;
  len: Integer;
begin
  len := Length(AText);
  DrawTextW(ADC, PChar(AText), len, ARect, AFlags);
  if (len > 0) and (AFlags and DT_CALCRECT = DT_CALCRECT) and AItalic then
    if GetCharABCWidthsW(ADC, Ord(AText[len]), Ord(AText[len]), abc) then
      ARect.Right := ARect.Right + Abs(abc.abcC);
end;

{ TCanvas.TextExtent (lcl/include/canvas.inc 1774-1803) -> GetTextExtentPoint (win32winapi.inc
  2304-2320) }
function LclTextExtent(ADC: HDC; const AText: string): TSize;
begin
  Result.cx := 0;
  Result.cy := 0;
  if AText = '' then Exit;
  GetTextExtentPoint32W(ADC, PChar(AText), Length(AText), Result);
end;

{ TTyGdiTextSource }

constructor TTyGdiTextSource.Create;
begin
  inherited Create;
  FFonts := TDictionary<string, HFONT>.Create;
  FSizes := TDictionary<string, TSize>.Create;
  FRuns := TDictionary<string, TTyGdiKeptRun>.Create;
  SetLength(FMetrics, MaxPixelMetricCount);
  FMetricCount := 0;
end;

destructor TTyGdiTextSource.Destroy;
begin
  ReleaseFonts;
  FreeSurface(FMeasure);
  FreeSurface(FShot);
  FreeSurface(FTurn);
  DropRuns;
  FRuns.Free;
  FSizes.Free;
  FFonts.Free;
  inherited Destroy;
end;

function TTyGdiTextSource.OnMainThread: Boolean;
begin
  Result := GetCurrentThreadId = MainThreadID;
end;

function TTyGdiTextSource.RunCacheOn: Boolean;
begin
  Result := OnMainThread and not GNoRunCache and not GOneOffSurfaces;
end;

{ Every property that reaches the LOGFONT GDI realises (FontSig, 2082-2096): two fonts with one
  signature are drawn and measured alike. The LCL TFont's PixelsPerInch, in the original's, has
  no counterpart here: a pixel height carries none. }
function TTyGdiTextSource.FontSig(const AFont: TTyTextFont): string;
begin
  Result := IntToStr(-AFont.Height) + ',' + IntToStr(StyleBits(AFont.Style)) + ','
    + IntToStr(GQuality) + ',0,' + IntToStr(DEFAULT_CHARSET) + ',' + IntToStr(DEFAULT_PITCH)
    + ',' + IntToStr(Length(AFont.Name)) + ',' + AFont.Name;
end;

{ the bytes a key takes in the original, where it is UTF-8 (FPC's string) }
function Utf8Length(const S: string): Integer;
var
  i, n: Integer;
  c: Cardinal;
begin
  Result := 0;
  i := 1;
  n := Length(S);
  while i <= n do
  begin
    c := Ord(S[i]);
    if c < $80 then
      Inc(Result)
    else if c < $800 then
      Inc(Result, 2)
    else if (c >= $D800) and (c <= $DBFF) and (i < n) and (Ord(S[i + 1]) >= $DC00)
      and (Ord(S[i + 1]) <= $DFFF) then
    begin
      Inc(Result, 4);
      Inc(i);
    end
    else
      Inc(Result, 3);
    Inc(i);
  end;
end;

procedure TTyGdiTextSource.KeepRun(const AKey: string; const ARun: TTyGdiKeptRun;
  ABytes: Integer);
begin
  { KeepRun 2104-2111 }
  if (FRuns.Count >= GdiRunsMaxCount) or (FRunBytes + ABytes > GdiRunsMaxBytes) then
    DropRuns;
  FRuns.AddOrSetValue(AKey, ARun);
  Inc(FRunBytes, ABytes + Utf8Length(AKey));
end;

procedure TTyGdiTextSource.DropRuns;
begin
  { DropRuns 2113-2124: the runs and the sizes }
  FRuns.Clear;
  FRunBytes := 0;
  FSizes.Clear;
end;

{ MeasureSurface (2045-2058): the kept measuring DC on the main thread, a DC of its own
  elsewhere (BGRA's per-call scratch, which the original falls back to there). Either has a
  1 x 1 32-bit DIB selected, as the LCL TBitmap the original measures on has a 1 x 1 bitmap in
  the screen's format (TRasterImage.BitmapHandleNeeded, rasterimage.inc 188-207): a bare memory
  DC holds a monochrome bitmap, GDI realises the font for black and white there, and an italic's
  ABC overhang -- which LclDrawText adds -- comes out a pixel or two smaller. }
function TTyGdiTextSource.MeasureSurface(var ASurface: TTyGdiSurface;
  out AOneOff: Boolean): Boolean;
begin
  AOneOff := not OnMainThread or GOneOffSurfaces;
  if AOneOff then
    Exit(NewSurface(1, 1, 32, ASurface));
  if FMeasure.DC = 0 then
  begin
    if not NewSurface(1, 1, 32, FMeasure) then Exit(False);
    Inc(GKeptMade);
  end;
  ASurface := FMeasure;
  Result := True;
end;

{ AText's TextExtent on the measuring DC in the font AFont, turned AOrientation, in AQuality --
  what the original asks of an LCL canvas: TyMeasureTextBlock's (DEFAULT_QUALITY), the turned
  run's (2211-2215) and the pixel metric's (bgratext.pas 838-892). }
function TTyGdiTextSource.ExtentOf(const AFont: TTyTextFont; AOrientation: Integer;
  AQuality: Byte; const AText: string): TSize;
var
  s: TTyGdiSurface;
  oneOff: Boolean;
  f: HFONT;
begin
  Result.cx := 0;
  Result.cy := 0;
  if not MeasureSurface(s, oneOff) then Exit;
  if oneOff then
  begin
    f := NewFont(AFont, AOrientation, AQuality, AFont.Style);
    try
      SelectFont(s, f);
      Result := LclTextExtent(s.DC, AText);
    finally
      FreeSurface(s);
      DeleteObject(f);
    end;
  end
  else
  begin
    SelectFont(FMeasure, KeptFont(AFont, AOrientation, AQuality, AFont.Style));
    Result := LclTextExtent(FMeasure.DC, AText);
  end;
end;

function TTyGdiTextSource.TextSizeStyle(const AFont: TTyTextFont; const AText: string;
  ARightToLeft, AShowPrefix: Boolean): TSize;
{ InternalTextSizeStyle 2126-2162 with RunStyle(ARightToLeft, AShowPrefix) (2025-2035) and the
  width BGRA always passes, MaxLongint. }
var
  bounds: TRect;
  flags: Cardinal;
  key: string;
  s: TTyGdiSurface;
  oneOff: Boolean;
  f: HFONT;
begin
  flags := DT_CALCRECT or DT_SINGLELINE;
  if ARightToLeft then flags := flags or DT_RTLREADING;
  if not AShowPrefix then flags := flags or DT_NOPREFIX;
  key := '';
  if RunCacheOn then
  begin
    key := IntToStr(flags) + ',' + IntToStr(MaxInt) + ',' + FontSig(AFont) + AText;
    if FSizes.TryGetValue(key, Result) then Exit;
  end;
  Result.cx := 0;
  Result.cy := 0;
  bounds := Rect(0, 0, MaxInt, MaxInt);
  if not MeasureSurface(s, oneOff) then Exit;
  if oneOff then
  begin
    f := NewFont(AFont, 0, GQuality, AFont.Style);
    try
      SelectFont(s, f);
      LclDrawText(s.DC, AText, bounds, flags, TFontStyle.fsItalic in AFont.Style);
    finally
      FreeSurface(s);
      DeleteObject(f);
    end;
  end
  else
  begin
    SelectFont(FMeasure, KeptFont(AFont, 0, GQuality, AFont.Style));
    LclDrawText(FMeasure.DC, AText, bounds, flags, TFontStyle.fsItalic in AFont.Style);
  end;
  Result.cx := bounds.Right - bounds.Left;
  Result.cy := bounds.Bottom - bounds.Top;
  if key <> '' then
  begin
    if FSizes.Count >= GdiSizesMaxCount then FSizes.Clear;
    FSizes.AddOrSetValue(key, Result);
  end;
end;

function TTyGdiTextSource.TextExtent(const AFont: TTyTextFont; const AText: string): TSize;
begin
  { an LCL canvas' font: Name, Height and Style set, the rest at a fresh TFont's defaults
    (TyConfigureMeasureFont 1719-1733), so DEFAULT_QUALITY whatever GQuality is }
  Result := ExtentOf(AFont, 0, DEFAULT_QUALITY, AText);
end;

{ the straight run's coverage (2428-2579) }
function TTyGdiTextSource.DrawStraight(const AFont: TTyTextFont; const AText: string;
  ALight, ARightToLeft, AShowPrefix: Boolean; AW, AH, AMX, AMY: Integer;
  out ARun: TTyGdiKeptRun): Boolean;
var
  kept: Boolean;
  nw, nh, px, py, cr, cg, cb: Integer;
  oneOff: TTyGdiSurface;
  surf: ^TTyGdiSurface;
  f: HFONT;
  fill: Byte;
  r: TRect;
  flags: Cardinal;
  line, pc: PByte;
begin
  Result := False;
  ARun.W := AW;
  ARun.H := AH;
  ARun.Cov := nil;
  { The kept DIB (GShot) grows in the direction a run needs more room and stays within
    GdiKeptMaxPixels / GdiKeptMaxWidth (it gives up height only to make room for width under that
    cap); only the w x h the run uses is cleared and read. A run too big for that, and a thread
    other than the main one, draw on a DIB of their own, freed after. }
  kept := OnMainThread and (AW <= GdiKeptMaxWidth) and (Int64(AW) * AH <= GdiKeptMaxPixels);
  nw := 0;
  nh := 0;
  if kept then
  begin
    if FShot.DC <> 0 then
    begin
      nw := FShot.Width;
      nh := FShot.Height;
    end;
    if nw < AW then nw := Min(Max(AW, nw + nw div 2), GdiKeptMaxWidth);
    if nh < AH then nh := Max(AH, nh + nh div 2);
    if Int64(nw) * nh > GdiKeptMaxPixels then
    begin
      nh := Max(AH, GdiKeptMaxPixels div nw);
      if Int64(nw) * nh > GdiKeptMaxPixels then
        kept := False;
    end;
  end;
  FillChar(oneOff, SizeOf(oneOff), 0);
  f := 0;
  try
    if kept then
    begin
      if (FShot.DC = 0) or (FShot.Width <> nw) or (FShot.Height <> nh) then
      begin
        FreeSurface(FShot);
        if not NewSurface(nw, nh, 24, FShot) then Exit;
        Inc(GBitmapsMade);
      end;
      surf := @FShot;
      SelectFont(FShot, KeptFont(AFont, 0, GQuality, AFont.Style));
    end
    else
    begin
      if not NewSurface(AW, AH, 24, oneOff) then Exit;
      Inc(GOneOffs);
      surf := @oneOff;
      f := NewFont(AFont, 0, GQuality, AFont.Style);
      SelectFont(oneOff, f);
    end;
    { dark ink black on white, light ink white on black: the w x h the run uses }
    GdiFlush;
    if ALight then fill := 0 else fill := 255;
    for py := 0 to AH - 1 do
      FillChar((surf^.Bits + NativeInt(py) * surf^.Stride)^, AW * 3, fill);
    SetBkMode(surf^.DC, TRANSPARENT);
    if ALight then SetTextColor(surf^.DC, $FFFFFF) else SetTextColor(surf^.DC, 0);
    { the flags BGRA's BitmapTextExtentStyle measures RunStyle with, less DT_CALCRECT }
    flags := DT_SINGLELINE or DT_NOCLIP;
    if ARightToLeft then flags := flags or DT_RTLREADING;
    if not AShowPrefix then flags := flags or DT_NOPREFIX;
    r := Rect(AMX, AMY, AW, AH);
    LclDrawText(surf^.DC, AText, r, flags, False);
    GdiFlush;                          { GDI may still be batching the DrawText }
    { the whole box's coverage, row by row; a DIB row is blue, green, red }
    SetLength(ARun.Cov, AW * AH * 3);
    pc := PByte(ARun.Cov);
    for py := 0 to AH - 1 do
    begin
      line := surf^.Bits + NativeInt(py) * surf^.Stride;
      for px := 0 to AW - 1 do
      begin
        cb := line[px * 3];
        cg := line[px * 3 + 1];
        cr := line[px * 3 + 2];
        if not ALight then
        begin
          cr := 255 - cr;
          cg := 255 - cg;
          cb := 255 - cb;
        end;
        pc[0] := Byte(cr);
        pc[1] := Byte(cg);
        pc[2] := Byte(cb);
        Inc(pc, 3);
      end;
    end;
    Result := True;
  finally
    if oneOff.DC <> 0 then FreeSurface(oneOff);
    if f <> 0 then DeleteObject(f);
  end;
end;

function TTyGdiTextSource.RenderRun(const AFont: TTyTextFont; AX, AY: Single;
  AAlign: TAlignment; const AText: string; ALight, ARightToLeft, AShowPrefix: Boolean;
  out ARun: TTyTextRun): Boolean;
{ InternalTextOutAngle 2397-2581: the size, the placement, the box with room for what overhangs
  the advance box, the run's coverage from the cache or drawn and kept. }
var
  sz: TSize;
  ox, oy, mx, my, w, h: Integer;
  cache, found: Boolean;
  key: string;
  kept: TTyGdiKeptRun;
begin
  Result := False;
  ARun.Kind := trkSubpixel;
  ARun.Left := 0;
  ARun.Top := 0;
  ARun.Width := 0;
  ARun.Height := 0;
  ARun.Cov := nil;
  sz := TextSizeStyle(AFont, AText, ARightToLeft, AShowPrefix);
  if (sz.cx <= 0) or (sz.cy <= 0) then Exit;
  TyTextRunOrigin(AX, AY, AAlign, sz.cx, ox, oy);
  { Room for what overhangs the advance box: an italic's lean, a swash, ClearType's bleed. }
  mx := sz.cy div 2 + 2;
  my := sz.cy div 4 + 2;
  w := sz.cx + 2 * mx;
  h := sz.cy + 2 * my;
  cache := RunCacheOn;
  key := '';
  found := False;
  if cache then
  begin
    key := 'S' + IntToStr(Ord(ALight)) + IntToStr(Ord(ARightToLeft)) + IntToStr(Ord(AShowPrefix))
      + ',' + FontSig(AFont) + AText;
    found := FRuns.TryGetValue(key, kept);
  end;
  if not found then
  begin
    if not DrawStraight(AFont, AText, ALight, ARightToLeft, AShowPrefix, w, h, mx, my, kept) then
      Exit;
    if cache then KeepRun(key, kept, w * h * 3);
  end;
  ARun.Left := ox - mx;
  ARun.Top := oy - my;
  ARun.Width := kept.W;
  ARun.Height := kept.H;
  ARun.Cov := kept.Cov;
  Result := True;
end;

{ the turned run's mask (2274-2347) }
function TTyGdiTextSource.DrawTurned(const AFont: TTyTextFont; AOrientation: Integer;
  const AText: string; const APlace: TTyTurnedRunPlace; AKept: Boolean;
  out ARun: TTyGdiKeptRun): Boolean;
var
  w, h, nw, nh, px, py: Integer;
  oneOff: TTyGdiSurface;
  surf: ^TTyGdiSurface;
  f: HFONT;
  line, pdest: PByte;
begin
  Result := False;
  w := APlace.Width;
  h := APlace.Height;
  ARun.W := w;
  ARun.H := h;
  ARun.Cov := nil;
  FillChar(oneOff, SizeOf(oneOff), 0);
  f := 0;
  try
    if AKept then
    begin
      nw := 0;
      nh := 0;
      if FTurn.DC <> 0 then
      begin
        nw := FTurn.Width;
        nh := FTurn.Height;
      end;
      if nw < w then nw := Min(Max(w, nw + nw div 2), GdiKeptMaxWidth);
      if nh < h then nh := Max(h, nh + nh div 2);
      if Int64(nw) * nh > GdiKeptMaxPixels then nh := Max(h, GdiKeptMaxPixels div nw);
      if (FTurn.DC = 0) or (FTurn.Width <> nw) or (FTurn.Height <> nh) then
      begin
        FreeSurface(FTurn);
        if not NewSurface(nw, nh, 32, FTurn) then Exit;
        Inc(GKeptMade);
      end;
      surf := @FTurn;
      SelectFont(FTurn, KeptFont(AFont, AOrientation, GQuality, AFont.Style));
    end
    else
    begin
      { too big to keep, another thread, or the one-off switch: BGRA's own path, which draws the
        same on a bitmap of its own (BGRATextOutAngle) }
      if not NewSurface(w, h, 32, oneOff) then Exit;
      surf := @oneOff;
      f := NewFont(AFont, AOrientation, GQuality, AFont.Style);
      SelectFont(oneOff, f);
    end;
    { BGRABlack, as BGRA's scratch is made: blue, green, red 0, alpha 255 }
    GdiFlush;
    for py := 0 to h - 1 do
    begin
      line := surf^.Bits + NativeInt(py) * surf^.Stride;
      for px := 0 to w - 1 do
        PCardinal(line + px * 4)^ := $FF000000;
    end;
    { BGRATextOutAngle's "with temp do": the font, white, then BitmapTextOutAngle's orientation,
      clear brush and TCanvas.TextOut (ExtTextOut, no options) }
    SetBkMode(surf^.DC, TRANSPARENT);
    SetTextColor(surf^.DC, $FFFFFF);
    ExtTextOutW(surf^.DC, APlace.PenX, APlace.PenY, 0, nil, PChar(AText), Length(AText), nil);
    GdiFlush;
    { FilterOriginalText for fqSystem (bgratext.pas 1084-1096): the green channel through
      GammaExpansionTab }
    SetLength(ARun.Cov, w * h);
    pdest := PByte(ARun.Cov);
    for py := 0 to h - 1 do
    begin
      line := surf^.Bits + NativeInt(py) * surf^.Stride;
      for px := 0 to w - 1 do
      begin
        pdest^ := Byte(TyTextGammaExpansion(line[px * 4 + 1]) shr 8);
        Inc(pdest);
      end;
    end;
    Result := True;
  finally
    if oneOff.DC <> 0 then FreeSurface(oneOff);
    if f <> 0 then DeleteObject(f);
  end;
end;

function TTyGdiTextSource.RenderTurnedRun(const AFont: TTyTextFont; AX, AY: Single;
  AOrientation: Integer; AAlign: TAlignment; const AText: string; out ARun: TTyTextRun): Boolean;
{ TurnedTextOut 2164-2357, less the blend (TyBlendTextRun). }
var
  cache, found, kept: Boolean;
  sig, key: string;
  size: TSize;
  place: TTyTurnedRunPlace;
  run: TTyGdiKeptRun;
begin
  Result := False;
  ARun.Kind := trkMask;
  ARun.Left := 0;
  ARun.Top := 0;
  ARun.Width := 0;
  ARun.Height := 0;
  ARun.Cov := nil;
  cache := RunCacheOn;
  key := '';
  sig := '';
  if cache then
  begin
    sig := IntToStr(AOrientation) + ',' + FontSig(AFont);
    key := 'T' + sig + AText;
  end;
  if not (cache and FSizes.TryGetValue(key, size)) then
  begin
    size := ExtentOf(AFont, AOrientation, GQuality, AText);
    if cache then
    begin
      if FSizes.Count >= GdiSizesMaxCount then FSizes.Clear;
      FSizes.AddOrSetValue(key, size);
    end;
  end;
  if (size.cx = 0) or (size.cy = 0) then Exit;
  if not TyTurnedRunPlace(size, AX, AY, AOrientation, AAlign, place) then Exit;
  { the mask is the run's at this angle and this sub-pixel offset }
  found := False;
  if cache then
  begin
    key := 'M' + IntToStr(place.DeltaX) + ',' + IntToStr(place.DeltaY) + ',' + sig + AText;
    found := FRuns.TryGetValue(key, run);
  end;
  if not found then
  begin
    kept := OnMainThread and not GOneOffSurfaces and (place.Width <= GdiKeptMaxWidth)
      and (Int64(place.Width) * place.Height <= GdiKeptMaxPixels);
    if not DrawTurned(AFont, AOrientation, AText, place, kept, run) then Exit;
    if cache and kept then KeepRun(key, run, place.Width * place.Height);
  end;
  ARun.Left := place.X;
  ARun.Top := place.Y;
  ARun.Width := run.W;
  ARun.Height := run.H;
  ARun.Cov := run.Cov;
  Result := True;
end;

{ BGRA's font pixel metric (bgratext.pas 414-603) }

{ ComputeFontVerticalBounds (414-467): AText drawn white on black, antialiased, bold and italic
  kept and underline and strikeout dropped, on a bitmap as big as its extent; the rows with more
  lit pixels than a third of the mean are the letters' rows. }
procedure TTyGdiTextSource.ComputeFontVerticalBounds(const AText: string;
  const AFont: TTyTextFont; out ATop, ABottom, ATotalHeight: Integer);
var
  size: TSize;
  s: TTyGdiSurface;
  f: HFONT;
  nbPix: array of Integer;
  xb, yb, nbCur, mean: Integer;
  line: PByte;
begin
  ATop := -1;
  ABottom := -1;
  ATotalHeight := 0;
  { BGRAOriginalTextSize(font, fqSystem, ...): the renderer's font's TextExtent }
  size := ExtentOf(AFont, 0, GQuality, AText);
  { BGRA divides by the height below and would fail on 0 here; there is nothing to measure }
  if (size.cx <= 0) or (size.cy <= 0) then
  begin
    ATotalHeight := size.cy;
    Exit;
  end;
  if not NewSurface(size.cx, size.cy, 32, s) then Exit;
  f := NewFont(AFont, 0, ANTIALIASED_QUALITY,
    AFont.Style * [TFontStyle.fsBold, TFontStyle.fsItalic]);
  try
    SelectFont(s, f);
    for yb := 0 to size.cy - 1 do
    begin
      line := s.Bits + NativeInt(yb) * s.Stride;
      for xb := 0 to size.cx - 1 do
        PCardinal(line + xb * 4)^ := $FF000000;
    end;
    SetBkMode(s.DC, TRANSPARENT);
    SetTextColor(s.DC, $FFFFFF);
    ExtTextOutW(s.DC, 0, 0, 0, nil, PChar(AText), Length(AText), nil);
    GdiFlush;
    ATotalHeight := size.cy;
    mean := 0;
    SetLength(nbPix, size.cy);
    for yb := 0 to size.cy - 1 do
    begin
      line := s.Bits + NativeInt(yb) * s.Stride;
      nbCur := 0;
      for xb := 0 to size.cx - 1 do
        if line[xb * 4 + 1] > 0 then Inc(nbCur);
      nbPix[yb] := nbCur;
      Inc(mean, nbCur);
    end;
    mean := (mean + (size.cy div 2)) div size.cy;
    for yb := 0 to High(nbPix) do
      if nbPix[yb] > mean div 3 then
      begin
        if ATop = -1 then
          ATop := yb
        else
          ABottom := yb + 1;
      end;
  finally
    FreeSurface(s);
    DeleteObject(f);
  end;
end;

function TTyGdiTextSource.ComputeFontPixelMetric(const AFont: TTyTextFont): TTyFontPixelMetric;
begin
  { 469-479 }
  ComputeFontVerticalBounds('acemu', AFont, Result.xLine, Result.Baseline, Result.Lineheight);
  ComputeFontVerticalBounds('gDjSO', AFont, Result.CapLine, Result.DescentLine, Result.Lineheight);
  if Result.xLine = -1 then
    Result.xLine := Result.CapLine
  else if Result.CapLine = -1 then
    Result.CapLine := Result.xLine;
  if Result.DescentLine = -1 then
    Result.DescentLine := Result.Baseline
  else if Result.Baseline = -1 then
    Result.Baseline := Result.DescentLine;
  Result.Defined := (Result.xLine <> -1) and (Result.CapLine <> -1) and (Result.Baseline <> -1)
    and (Result.DescentLine <> -1) and (Result.Lineheight <> -1);
end;

{ 481-500; AHeight is the LCL Font.Height, -Height }
function TTyGdiTextSource.ComparePixelMetric(AIndex: Integer; const AName: string;
  AHeight: Integer): Integer;
begin
  if (AIndex < 0) or (AIndex >= FMetricCount) then
    Result := 0
  else if (FMetrics[AIndex].Name = AName) and (FMetrics[AIndex].Height = AHeight) then
    Result := 0
  else if FMetrics[AIndex].Height > AHeight then
    Result := 1
  else if FMetrics[AIndex].Height < AHeight then
    Result := -1
  else if FMetrics[AIndex].Name > AName then
    Result := 1
  else if FMetrics[AIndex].Name < AName then
    Result := -1
  else
    Result := 0;
end;

{ 502-533 }
procedure TTyGdiTextSource.FindPixelMetricPos(const AName: string; AHeight: Integer;
  out AStartPos, AEndPos: Integer);
var
  middle, iStart, iEnd: Integer;
begin
  iStart := 0;
  iEnd := FMetricCount;
  while iStart < iEnd do
  begin
    middle := (iStart + iEnd) div 2;
    if ComparePixelMetric(middle, AName, AHeight) >= 0 then
      iEnd := middle
    else
      iStart := middle + 1;
  end;
  AStartPos := iStart;
  iStart := AStartPos;
  iEnd := FMetricCount;
  while iStart < iEnd do
  begin
    middle := (iStart + iEnd) div 2;
    if ComparePixelMetric(middle, AName, AHeight) <= 0 then
      iStart := middle + 1
    else
      iEnd := middle;
  end;
  AEndPos := iEnd;
end;

{ 535-553 }
procedure TTyGdiTextSource.RemoveOldPixelMetric;
var
  sum, nb, i: Integer;
begin
  if FMetricCount = 0 then Exit;
  sum := 0;
  for i := 0 to FMetricCount - 1 do
    Inc(sum, FMetrics[i].Usage);
  sum := sum div FMetricCount;
  nb := 0;
  for i := 0 to FMetricCount - 1 do
    if FMetrics[i].Usage > sum then
    begin
      FMetrics[nb] := FMetrics[i];
      Inc(nb);
    end;
  FMetricCount := nb;
end;

{ GetLCLFontPixelMetric (555-603) of the renderer's font: Name, Height -Height, the style }
function TTyGdiTextSource.GetLCLFontPixelMetric(const AFont: TTyTextFont): TTyFontPixelMetric;
var
  i, startPos, endPos, prevHeight, fixHeight, lclHeight: Integer;
  fixed: TTyTextFont;
  t: Double;
begin
  lclHeight := -AFont.Height;
  if (lclHeight < -200) or (lclHeight > 150) then
  begin
    prevHeight := lclHeight;
    if lclHeight < 0 then
      fixHeight := -200
    else
      fixHeight := 150;
    fixed := AFont;
    fixed.Height := -fixHeight;
    Result := GetLCLFontPixelMetric(fixed);
    t := Result.Baseline / fixHeight;
    t := t * prevHeight;
    Result.Baseline := Round(t);
    t := Result.CapLine / fixHeight;
    t := t * prevHeight;
    Result.CapLine := Round(t);
    t := Result.DescentLine / fixHeight;
    t := t * prevHeight;
    Result.DescentLine := Round(t);
    t := Result.Lineheight / fixHeight;
    t := t * prevHeight;
    Result.Lineheight := Round(t);
    t := Result.xLine / fixHeight;
    t := t * prevHeight;
    Result.xLine := Round(t);
    Exit;
  end;
  FindPixelMetricPos(AFont.Name, lclHeight, startPos, endPos);
  for i := startPos to endPos - 1 do
    if (FMetrics[i].Bold = (TFontStyle.fsBold in AFont.Style))
      and (FMetrics[i].Italic = (TFontStyle.fsItalic in AFont.Style)) then
    begin
      Result := FMetrics[i].Metric;
      Inc(FMetrics[i].Usage);
      Exit;
    end;
  if FMetricCount = MaxPixelMetricCount then
  begin
    RemoveOldPixelMetric;
    { BGRA inserts at the position found before the removal, which can lie past the entries
      left (and past the array when none is); here it is looked for again }
    FindPixelMetricPos(AFont.Name, lclHeight, startPos, endPos);
  end;
  for i := FMetricCount downto endPos + 1 do
    FMetrics[i] := FMetrics[i - 1];
  Inc(FMetricCount);
  FMetrics[endPos].Italic := TFontStyle.fsItalic in AFont.Style;
  FMetrics[endPos].Bold := TFontStyle.fsBold in AFont.Style;
  FMetrics[endPos].Usage := 1;
  FMetrics[endPos].Name := AFont.Name;
  FMetrics[endPos].Height := lclHeight;
  FMetrics[endPos].Metric := ComputeFontPixelMetric(AFont);
  Result := FMetrics[endPos].Metric;
end;

function TTyGdiTextSource.FontPixelMetric(const AFont: TTyTextFont): TTyFontPixelMetric;
begin
  { TBGRASystemFontRenderer.GetFontPixelMetric -> InternalGetFontPixelMetric for fqSystem
    (bgratext.pas 1512-1516, 2060-2078) }
  Result := GetLCLFontPixelMetric(AFont);
end;

function TTyGdiTextSource.SubpixelText: Boolean;
begin
  Result := TyDesktopClearType;
end;

procedure TTyGdiTextSource.ForgetSubpixelText;
begin
  TyForgetDesktopClearType;
end;

procedure TTyGdiTextSource.DropKept;
begin
  { TyGdiTextDropKept 2901-2908: the measuring DC, the turned DIB, the runs and sizes; and the
    fonts, which the original leaves to the LCL's font cache }
  ReleaseFonts;
  FreeSurface(FMeasure);
  FreeSurface(FTurn);
  DropRuns;
end;

{ the test hooks }

function TyDesktopClearTypeAsksForTest: Integer;
begin
  Result := GClearTypeAsks;
end;

procedure TyDesktopClearTypeClockShiftForTest(AMs: Int64);
begin
  GClearTypeClockShift := AMs;
end;

procedure TyDesktopClearTypeForceForTest(AForce: Integer);
begin
  GClearTypeForced := AForce;
end;

function TyGdiTextBitmapsMade: Integer;
begin
  Result := GBitmapsMade;
end;

function TyGdiTextKeptBitmapForTest(out AWidth, AHeight: Integer): THandle;
begin
  AWidth := 0;
  AHeight := 0;
  Result := 0;
  if (GGdi = nil) or (GGdi.FShot.DC = 0) then Exit;
  AWidth := GGdi.FShot.Width;
  AHeight := GGdi.FShot.Height;
  Result := GGdi.FShot.Bitmap;
end;

function TyGdiTextOneOffBitmapsForTest: Integer;
begin
  Result := GOneOffs;
end;

procedure TyGdiTextResetForTest;
begin
  if GGdi = nil then Exit;
  GGdi.ReleaseFonts;
  FreeSurface(GGdi.FShot);
  FreeSurface(GGdi.FMeasure);
  FreeSurface(GGdi.FTurn);
  GGdi.DropRuns;
end;

procedure TyGdiTextRunCacheForTest(AOn: Boolean);
begin
  GNoRunCache := not AOn;
end;

function TyGdiTextRunsKeptForTest: Integer;
begin
  Result := 0;
  if GGdi <> nil then Result := GGdi.FRuns.Count;
end;

function TyGdiTextKeptSurfacesMadeForTest: Integer;
begin
  Result := GKeptMade;
end;

procedure TyGdiTextOneOffSurfacesForTest(AOn: Boolean);
begin
  GOneOffSurfaces := AOn;
end;

procedure TyGdiTextQualityForTest(AQuality: Byte);
begin
  GQuality := AQuality;
  if GGdi <> nil then GGdi.DropRuns;   { what is kept was laid down in the quality it had }
end;

initialization
  GGdi := TTyGdiTextSource.Create;
  TyRegisterTextSource(GGdi);

finalization
  TyUnregisterTextSource(GGdi);
  FreeAndNil(GGdi);

end.
