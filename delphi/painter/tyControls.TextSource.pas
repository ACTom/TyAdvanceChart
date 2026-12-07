unit tyControls.TextSource;

{ TEXT FROM THE SYSTEM, AS A SOURCE THE PAINTER ASKS (Delphi only).

  On Lazarus TyControls' painter gets its text from BGRABitmap's text renderer, which on Windows is
  TyControls' own TTyGdiTextRenderer (tyControls.Painter, TyControls 591575de, lines 1854-2637):
  GDI measures a line and draws a run of it, the run's coverage is read back and laid down on the
  painter's 32-bit bitmap. The Delphi painter has neither the LCL nor BGRABitmap, so the same job is
  split in two here:

    * this unit, platform-neutral (no Windows unit, no VCL, no FMX): the font a run is drawn in, the
      coverage a run comes back as, the blend that lays a run down on 32-bit pixels in plain memory,
      the placement BGRA's TextOutAngle and TextRect give a run, and the register a platform puts
      its text source in;
    * a text source per platform, a TTyTextSource. The Windows one is GDI,
      tyControls.TextSource.Gdi, a port of TTyGdiTextRenderer; it registers itself when it is linked
      in.

  The painter calls the Ty* routines below the way TyControls' painter calls its TBGRABitmap:
  TyTextSize for TBGRABitmap.TextSize, TyTextOutAngle for TextOutAngle, TyTextRect for TextRect,
  TyFontPixelMetric for FontPixelMetric, TyTextExtent for an LCL canvas' TextExtent (the measuring
  side TyMeasureTextBlock uses). Behaviour follows TyControls 591575de and the BGRABitmap it was
  built with line by line; each routine names the lines it ports.

  WHAT THE PIXELS ARE. A target is 32-bit pixels in memory: blue, green, red, alpha in that order
  (BGRA's TBGRAPixel on Windows), straight (not premultiplied) alpha, rows from the top, Stride bytes
  from one row to the next. Coordinates are device pixels, (0, 0) the top-left pixel's top-left
  corner, as BGRA's.

  Single-precision arithmetic is written one operation per statement into Single variables and the
  unit is compiled with EXCESSPRECISION OFF: the original does its placement in Single (BGRA's
  TPointF), and this way every operation rounds to Single under dcc32 and dcc64 as it does under FPC. }

{$EXCESSPRECISION OFF}
{$POINTERMATH ON}

interface

uses
  System.SysUtils, System.Types, System.Classes, System.UITypes;

type
  { What a run of text is drawn in -- every property that reaches the font the system realises, so
    two runs with equal TTyTextFont are measured and drawn alike (the original's FontSig, 2084).
    Name: the face, as the painter resolved it (the style's family, else TyFallbackFontName --
    TyEffectiveFontName); '' leaves the face to the system's font mapper, as an LCL TFont with an
    empty Name does, and 'default' (any case) is the desktop's message font, as the LCL has it.
    Height: the em height in device pixels -- what TyFontHeightPx gives, BGRA calls FontHeight and
    the LCL a negative Font.Height; at least 1. Style: TyFontStylesOf of the weight (bold from 600,
    italic, underline, strikeout). }
  TTyTextFont = record
    Name: string;
    Height: Integer;
    Style: TFontStyles;
  end;

  { The colour text is drawn in, straight alpha (BGRA's TBGRAPixel; TyColorToBGRA of a TTyColor). }
  TTyTextInk = record
    Red, Green, Blue, Alpha: Byte;
  end;

  { BGRA's TFontPixelMetric (bgrabitmaptypes.pas 412-425): rows, from the top of a line's box, where
    the baseline, the top of small letters (x), the top of capitals, the bottom of descenders lie,
    and the line's height. Defined is False when the font gave nothing to measure. }
  TTyFontPixelMetric = record
    Defined: Boolean;
    Baseline, xLine, CapLine, DescentLine, Lineheight: Integer;
  end;

  TTyTextCoverage = array of Byte;

  { How a run's coverage is laid down (TyBlendTextRun):
      trkSubpixel  three bytes a pixel, the red, green and blue subpixels' coverage 0..255 in that
                   order: a straight run (TTyGdiTextRenderer's TTyRunInk, 2064-2067). Laid down
                   channel by channel where the target is opaque and the platform draws its own
                   text by subpixels, averaged into one grey elsewhere (2582-2635).
      trkMask      one byte a pixel, the alpha the ink is drawn with: a turned run (the grayscale
                   mask TurnedTextOut keeps, 2333-2348), laid down as BGRA's DrawAsAlpha does. }
  TTyTextRunKind = (trkSubpixel, trkMask);

  { A run of text as coverage: Width x Height pixels, rows from the top, whose top-left pixel lands
    on the target's pixel (Left, Top). Cov holds Width * Height * 3 bytes (trkSubpixel) or
    Width * Height bytes (trkMask). A run is a value: Cov is a dynamic array, so a run handed out of
    a source's cache stays valid however long the caller keeps it, and nobody frees anything. }
  TTyTextRun = record
    Kind: TTyTextRunKind;
    Left, Top: Integer;
    Width, Height: Integer;
    Cov: TTyTextCoverage;
  end;

  { 32-bit pixels to draw on (see WHAT THE PIXELS ARE above). ClipRect bounds every pixel written,
    as a BGRA bitmap's ClipRect does; TyTextTarget without a rectangle clips to the whole surface,
    and the blend never writes outside (0, 0, Width, Height) whatever ClipRect says. }
  TTyTextTarget = record
    Bits: Pointer;
    Stride: Integer;
    Width, Height: Integer;
    ClipRect: TRect;
  end;

  { The vertical placement of TyTextRect: the LCL's TTextLayout (tlTop, tlCenter, tlBottom), in that
    order. }
  TTyTextLayout = (ttlTop, ttlCenter, ttlBottom);

  { The part of the LCL's TTextStyle a single-line TextRect reads (TyTextRect). The painter's
    DrawTextLine sets Alignment and Layout and turns Clipping on; SingleLine is implied: TyTextRect
    is the single-line, no-wordbreak, no-ellipsis case, the only one the painter draws. }
  TTyTextStyle = record
    Alignment: TAlignment;
    Layout: TTyTextLayout;
    Clipping: Boolean;
    ShowPrefix: Boolean;
    RightToLeft: Boolean;
  end;

  { WHERE TEXT COMES FROM ON A PLATFORM. A platform unit derives from this class, makes one
    instance and registers it (TyRegisterTextSource). Every method is main-thread work in the
    painter's use, as in the original; a source may still answer other threads (the GDI one does,
    without its caches, as the original does).

    Measuring:
      TextSizeStyle  the size of one line as the drawing side lays it out: TTyGdiTextRenderer's
                     InternalTextSizeStyle (2126-2162) with the single-line run style RunStyle gives
                     (2025-2035), left-to-right reading or right-to-left, the '&' prefix shown or
                     not. The text is measured as given (no line breaks or tabs are removed: that
                     is TyTextSize's).
      TextExtent     the size of one line as an LCL canvas measures it (TCanvas.TextExtent; '' is
                     0 x 0): what TyMeasureTextBlock and TyNaturalLineHeight read. It can be a pixel
                     or two off TextSizeStyle (kerning, an italic's overhang): the two are different
                     questions, see TyMeasureRenderedTextWidth's header in tyControls.Painter.
      FontPixelMetric  BGRA's GetLCLFontPixelMetric of the font (bgratext.pas 414-603).
    Rendering:
      RenderRun        a straight run, pen at (AX, AY), in the polarity ALight gives
                       (TyTextInkIsLight of the ink): trkSubpixel coverage, placed. False when
                       there is nothing to draw (the line measures 0 wide or 0 tall).
      RenderTurnedRun  a run turned AOrientation tenths of a degree counter-clockwise about
                       (AX, AY) (not a multiple of 3600): trkMask coverage, placed. False when
                       there is nothing to draw.
      Both may come from the source's cache; the result is the caller's either way.
    The platform's text:
      SubpixelText       whether the platform draws its own text by subpixels (Windows: ClearType
                         on), so that a run is laid down channel by channel on an opaque target.
      ForgetSubpixelText the next SubpixelText asks the platform again.
      DropKept           let go of what the source keeps (surfaces, caches): what
                         TyInvalidateTextMeasureCache does to the original's (TyGdiTextDropKept). }
  TTyTextSource = class
  public
    function TextSizeStyle(const AFont: TTyTextFont; const AText: string;
      ARightToLeft, AShowPrefix: Boolean): TSize; virtual; abstract;
    function TextExtent(const AFont: TTyTextFont; const AText: string): TSize; virtual; abstract;
    function FontPixelMetric(const AFont: TTyTextFont): TTyFontPixelMetric; virtual; abstract;
    function RenderRun(const AFont: TTyTextFont; AX, AY: Single; AAlign: TAlignment;
      const AText: string; ALight, ARightToLeft, AShowPrefix: Boolean;
      out ARun: TTyTextRun): Boolean; virtual; abstract;
    function RenderTurnedRun(const AFont: TTyTextFont; AX, AY: Single; AOrientation: Integer;
      AAlign: TAlignment; const AText: string; out ARun: TTyTextRun): Boolean; virtual; abstract;
    function SubpixelText: Boolean; virtual; abstract;
    procedure ForgetSubpixelText; virtual;
    procedure DropKept; virtual;
  end;

  { Where a turned run lands (TyTurnedRunPlace): the mask is Width x Height pixels, its top-left on
    the target's (X, Y); the run is drawn into the mask with the pen at (PenX, PenY); DeltaX and
    DeltaY are the sub-pixel offsets the pen was rounded to, which a kept mask is keyed on. }
  TTyTurnedRunPlace = record
    X, Y: Integer;
    DeltaX, DeltaY: Integer;
    PenX, PenY: Integer;
    Width, Height: Integer;
  end;

function TyTextFont(const AName: string; AHeight: Integer; AStyle: TFontStyles): TTyTextFont;
function TyTextInk(ARed, AGreen, ABlue, AAlpha: Byte): TTyTextInk;
function TyTextTarget(ABits: Pointer; AStride, AWidth, AHeight: Integer): TTyTextTarget; overload;
function TyTextTarget(ABits: Pointer; AStride, AWidth, AHeight: Integer;
  const AClipRect: TRect): TTyTextTarget; overload;
function TyTextStyle(AAlignment: TAlignment; ALayout: TTyTextLayout;
  AClipping: Boolean): TTyTextStyle;

{ Which polarity an ink is drawn in (TyInkIsLight, 1849-1852): light ink (luma above 128) is drawn
  white on black, dark ink black on white, as Windows draws them. }
function TyTextInkIsLight(const AInk: TTyTextInk): Boolean;

{ The register. TyRegisterTextSource makes ASource the one the Ty* routines ask (nil: none); the
  caller keeps owning it and unregisters it before freeing it. TyUnregisterTextSource clears the
  register only if ASource is the one in it. TyTextSource is the registered source, or nil. }
procedure TyRegisterTextSource(ASource: TTyTextSource);
procedure TyUnregisterTextSource(ASource: TTyTextSource);
function TyTextSource: TTyTextSource;

{ BGRA's helpers, ported. TyCleanTextOutString: AText without CR, LF and TAB (CleanTextOutString,
  bgrabitmaptypes.pas 797-813), what TBGRABitmap.TextSize and TextOutAngle measure and draw.
  TyRemoveTextPrefix: AText with each single '&' dropped and '&&' made '&' (RemovePrefix,
  bgratext.pas 224-250). TyTextHalfUp: Floor(AValue + 0.5) in Single (HalfUp,
  bgrabitmaptypes.pas 1179-1182). TyTextGammaExpansion: BGRA's GammaExpansionTab at its default
  gamma 1.7 (see the implementation). }
function TyCleanTextOutString(const AText: string): string;
function TyRemoveTextPrefix(const AText: string): string;
function TyTextHalfUp(AValue: Single): Integer;
function TyTextGammaExpansion(AValue: Byte): Word;

{ Where a straight run's pen lands, in whole pixels: AAdvance is the line's width (TextSizeStyle's
  cx), AAlign puts the pen's x at its left, centre or right; rounded half up, as BGRA places a run
  (InternalTextOutAngle 2403-2412). }
procedure TyTextRunOrigin(AX, AY: Single; AAlign: TAlignment; AAdvance: Integer;
  out AOriginX, AOriginY: Integer);
{ Where a run of ASize (the turned font's TextExtent), turned AOrientation tenths of a degree
  counter-clockwise about (AX, AY), lands: BGRATextOutAngle's arithmetic as TurnedTextOut keeps it
  (2200-2262), Single for Single. False when the mask would be empty. }
function TyTurnedRunPlace(const ASize: TSize; AX, AY: Single; AOrientation: Integer;
  AAlign: TAlignment; out APlace: TTyTurnedRunPlace): Boolean;

{ Lay ARun down on ATarget in AInk, within ATarget's ClipRect. trkSubpixel: channel by channel on
  an opaque pixel when ASubpixels (the platform's SubpixelText), else averaged into one grey and
  blended as BGRA's FastBlendPixel blends (InternalTextOutAngle 2582-2635). trkMask: BGRA's
  DrawAsAlpha, the ink's alpha times the mask through BGRA's gamma-aware blend (TGrayscaleMask.
  DrawAsAlpha -> FillMask -> DrawPixelInlineWithAlphaCheck); ASubpixels is not read. }
procedure TyBlendTextRun(const ATarget: TTyTextTarget; const ARun: TTyTextRun;
  const AInk: TTyTextInk; ASubpixels: Boolean);

{ THE PAINTER'S CALLS, through the registered source (with none registered nothing is drawn and
  every size is 0).
  TyTextSize       TBGRABitmap.TextSize: the line without CR, LF and TAB, as the drawing side lays
                   it out, left to right, no prefix.
  TyTextExtent     an LCL canvas' TextExtent (see TTyTextSource.TextExtent).
  TyFontPixelMetric  TBGRABitmap.FontPixelMetric.
  TyTextOutAngle   TBGRABitmap.TextOutAngle: the line without CR, LF and TAB, pen at (AX, AY),
                   turned AOrientation tenths of a degree counter-clockwise (0: straight),
                   aligned on the pen; ARightToLeft is the paragraph's reading order (straight
                   runs only, as in the original).
  TyTextRect       TBGRABitmap.TextRect, single line: the line as given, placed in ARect by
                   AStyle, clipped to ARect when AStyle.Clipping (and always to ATarget's
                   ClipRect).
  TyTextBySubpixels  the registered source's SubpixelText (TyKeptTextBySubpixels); False with
                   none.
  TyForgetSubpixelText, TyTextDropKept  the source's ForgetSubpixelText and DropKept. }
function TyTextSize(const AFont: TTyTextFont; const AText: string): TSize;
function TyTextExtent(const AFont: TTyTextFont; const AText: string): TSize;
function TyFontPixelMetric(const AFont: TTyTextFont): TTyFontPixelMetric;
procedure TyTextOutAngle(const ATarget: TTyTextTarget; AX, AY: Single; AOrientation: Integer;
  const AText: string; const AFont: TTyTextFont; const AInk: TTyTextInk; AAlign: TAlignment;
  ARightToLeft: Boolean = False);
procedure TyTextRect(const ATarget: TTyTextTarget; const ARect: TRect; AX, AY: Integer;
  const AText: string; const AFont: TTyTextFont; const AInk: TTyTextInk;
  const AStyle: TTyTextStyle);
function TyTextBySubpixels: Boolean;
procedure TyForgetSubpixelText;
procedure TyTextDropKept;

implementation

uses
  System.Math;

const
  { BGRA's gamma tables after BGRASetGamma(1.7), the gamma it sets itself up with (basiccolorspace.inc
    654-686, called from bgrapixel.inc 781): GammaExpansionTab[i] = Round(i ^ 1.7 * 65535 / 255 ^ 1.7)
    and GammaExpansionTabHalf[i] = Round((i + 0.5) ^ 1.7 * 65535 / 255 ^ 1.7). Written out as the
    numbers FPC 3.2.2 for Win64 computes (dumped from BGRABitmapTypes by the step's check program),
    not recomputed here: they come from Power, whose last bits differ between FPC's and Delphi's
    run-time libraries, and one step's difference moves a pixel. GammaCompressionTab is built from
    them at start-up by BGRASetGamma's own loop (BuildGammaCompression). }
  GammaExpansionTab: array[0..255] of Word = (
    0, 5, 17, 34, 56, 82, 112, 145, 182, 223, 266, 313, 363, 416, 472, 531,
    592, 656, 723, 793, 865, 940, 1017, 1097, 1180, 1264, 1351, 1441, 1533, 1627, 1724, 1823,
    1924, 2027, 2132, 2240, 2350, 2462, 2576, 2693, 2811, 2931, 3054, 3179, 3305, 3434, 3565, 3698,
    3832, 3969, 4108, 4248, 4391, 4535, 4682, 4830, 4981, 5133, 5287, 5443, 5600, 5760, 5921, 6085,
    6250, 6417, 6585, 6756, 6928, 7102, 7278, 7456, 7635, 7816, 7999, 8184, 8370, 8558, 8748, 8940,
    9133, 9328, 9524, 9723, 9923, 10124, 10328, 10533, 10739, 10948, 11158, 11369, 11582, 11797,
    12014, 12232,
    12451, 12673, 12896, 13120, 13346, 13574, 13803, 14034, 14266, 14500, 14736, 14973, 15212,
    15452, 15694, 15937,
    16182, 16428, 16676, 16925, 17176, 17429, 17683, 17938, 18195, 18454, 18714, 18976, 19239,
    19503, 19769, 20036,
    20305, 20576, 20848, 21121, 21396, 21672, 21950, 22229, 22510, 22792, 23075, 23360, 23647,
    23935, 24224, 24515,
    24807, 25100, 25395, 25692, 25990, 26289, 26589, 26892, 27195, 27500, 27806, 28114, 28423,
    28733, 29045, 29358,
    29673, 29989, 30306, 30625, 30945, 31266, 31589, 31913, 32239, 32566, 32894, 33224, 33555,
    33887, 34221, 34556,
    34892, 35230, 35569, 35909, 36251, 36594, 36938, 37284, 37631, 37979, 38329, 38680, 39032,
    39386, 39741, 40097,
    40455, 40813, 41174, 41535, 41898, 42262, 42627, 42994, 43362, 43731, 44101, 44473, 44846,
    45221, 45596, 45973,
    46351, 46731, 47112, 47494, 47877, 48261, 48647, 49034, 49423, 49812, 50203, 50595, 50989,
    51383, 51779, 52176,
    52575, 52974, 53375, 53777, 54181, 54585, 54991, 55398, 55806, 56216, 56627, 57039, 57452,
    57866, 58282, 58699,
    59117, 59537, 59957, 60379, 60802, 61226, 61652, 62078, 62506, 62935, 63366, 63797, 64230,
    64664, 65099, 65535);
  GammaExpansionTabHalf: array[0..254] of Word = (
    2, 11, 25, 45, 69, 96, 128, 163, 202, 244, 289, 338, 389, 444, 501, 561,
    624, 689, 758, 829, 902, 978, 1057, 1138, 1222, 1308, 1396, 1487, 1580, 1675, 1773, 1873,
    1975, 2079, 2186, 2295, 2406, 2519, 2634, 2752, 2871, 2993, 3116, 3242, 3370, 3499, 3631, 3765,
    3900, 4038, 4178, 4319, 4463, 4608, 4756, 4905, 5056, 5209, 5364, 5521, 5680, 5840, 6003, 6167,
    6333, 6501, 6670, 6842, 7015, 7190, 7367, 7545, 7726, 7908, 8091, 8277, 8464, 8653, 8844, 9036,
    9230, 9426, 9623, 9822, 10023, 10226, 10430, 10636, 10843, 11052, 11263, 11475, 11689, 11905,
    12122, 12341,
    12562, 12784, 13008, 13233, 13460, 13688, 13918, 14150, 14383, 14618, 14854, 15092, 15332,
    15573, 15815, 16059,
    16305, 16552, 16801, 17051, 17303, 17556, 17811, 18067, 18325, 18584, 18845, 19107, 19371,
    19636, 19903, 20171,
    20440, 20712, 20984, 21258, 21534, 21811, 22089, 22369, 22651, 22933, 23218, 23503, 23791,
    24079, 24369, 24661,
    24953, 25248, 25543, 25841, 26139, 26439, 26740, 27043, 27347, 27653, 27960, 28268, 28578,
    28889, 29201, 29515,
    29831, 30147, 30465, 30785, 31105, 31428, 31751, 32076, 32402, 32730, 33059, 33389, 33721,
    34054, 34388, 34724,
    35061, 35399, 35739, 36080, 36422, 36766, 37111, 37457, 37805, 38154, 38504, 38856, 39209,
    39563, 39919, 40276,
    40634, 40993, 41354, 41716, 42080, 42444, 42810, 43178, 43546, 43916, 44287, 44660, 45033,
    45408, 45785, 46162,
    46541, 46921, 47302, 47685, 48069, 48454, 48841, 49228, 49617, 50008, 50399, 50792, 51186,
    51581, 51978, 52375,
    52774, 53175, 53576, 53979, 54383, 54788, 55194, 55602, 56011, 56421, 56833, 57245, 57659,
    58074, 58490, 58908,
    59327, 59747, 60168, 60590, 61014, 61439, 61865, 62292, 62721, 63150, 63581, 64013, 64447,
    64881, 65317);

  { Pi as the Double FPC for Win64 multiplies with (its Pi is a Double there): typed, so that dcc32
    does not use the 80-bit constant instead. }
  cPiDouble: Double = Pi;

var
  GSource: TTyTextSource = nil;
  GammaCompressionTab: array[0..65535] of Byte;

{ BGRASetGamma's loop (basiccolorspace.inc 667-685) with midpos and nextpos read from the tables
  above instead of recomputed. }
procedure BuildGammaCompression;
var
  i, j, prevpos, midpos, nextpos: Integer;
begin
  nextpos := 0;
  for i := 0 to 255 do
  begin
    prevpos := nextpos;
    midpos := GammaExpansionTab[i];
    if i = 255 then
      nextpos := 65536
    else
      nextpos := GammaExpansionTabHalf[i];
    for j := prevpos to midpos - 1 do
      GammaCompressionTab[j] := i;
    for j := midpos to nextpos - 1 do
      GammaCompressionTab[j] := i;
  end;
  GammaCompressionTab[0] := 0;
end;

{ TTyTextSource }

procedure TTyTextSource.ForgetSubpixelText;
begin
end;

procedure TTyTextSource.DropKept;
begin
end;

{ small constructors }

function TyTextFont(const AName: string; AHeight: Integer; AStyle: TFontStyles): TTyTextFont;
begin
  Result.Name := AName;
  Result.Height := AHeight;
  Result.Style := AStyle;
end;

function TyTextInk(ARed, AGreen, ABlue, AAlpha: Byte): TTyTextInk;
begin
  Result.Red := ARed;
  Result.Green := AGreen;
  Result.Blue := ABlue;
  Result.Alpha := AAlpha;
end;

function TyTextTarget(ABits: Pointer; AStride, AWidth, AHeight: Integer): TTyTextTarget;
begin
  Result := TyTextTarget(ABits, AStride, AWidth, AHeight, Rect(0, 0, AWidth, AHeight));
end;

function TyTextTarget(ABits: Pointer; AStride, AWidth, AHeight: Integer;
  const AClipRect: TRect): TTyTextTarget;
begin
  Result.Bits := ABits;
  Result.Stride := AStride;
  Result.Width := AWidth;
  Result.Height := AHeight;
  Result.ClipRect := AClipRect;
end;

function TyTextStyle(AAlignment: TAlignment; ALayout: TTyTextLayout;
  AClipping: Boolean): TTyTextStyle;
begin
  Result.Alignment := AAlignment;
  Result.Layout := ALayout;
  Result.Clipping := AClipping;
  Result.ShowPrefix := False;
  Result.RightToLeft := False;
end;

function TyTextInkIsLight(const AInk: TTyTextInk): Boolean;
begin
  Result := (AInk.Red * 30 + AInk.Green * 59 + AInk.Blue * 11) div 100 > 128;
end;

{ the register }

procedure TyRegisterTextSource(ASource: TTyTextSource);
begin
  GSource := ASource;
end;

procedure TyUnregisterTextSource(ASource: TTyTextSource);
begin
  if GSource = ASource then
    GSource := nil;
end;

function TyTextSource: TTyTextSource;
begin
  Result := GSource;
end;

{ BGRA's helpers }

function TyCleanTextOutString(const AText: string): string;
var
  idxIn, idxOut: Integer;
begin
  SetLength(Result, Length(AText));
  idxOut := 1;
  for idxIn := 1 to Length(AText) do
    if (AText[idxIn] <> #13) and (AText[idxIn] <> #10) and (AText[idxIn] <> #9) then
    begin
      Result[idxOut] := AText[idxIn];
      Inc(idxOut);
    end;
  SetLength(Result, idxOut - 1);
end;

function TyRemoveTextPrefix(const AText: string): string;
var
  i, resLen: Integer;
begin
  SetLength(Result, Length(AText));
  resLen := 0;
  i := 1;
  while i <= Length(AText) do
  begin
    if AText[i] = '&' then
    begin
      { '&&' is one '&'; a single one marks the underlined letter and is dropped }
      if (i < Length(AText)) and (AText[i + 1] = '&') then
      begin
        Inc(resLen);
        Result[resLen] := '&';
        Inc(i, 2);
      end
      else
        Inc(i);
    end
    else
    begin
      Inc(resLen);
      Result[resLen] := AText[i];
      Inc(i);
    end;
  end;
  SetLength(Result, resLen);
end;

function TyTextHalfUp(AValue: Single): Integer;
var
  t: Single;
begin
  t := AValue + 0.5;
  Result := Floor(t);
end;

function TyTextGammaExpansion(AValue: Byte): Word;
begin
  Result := GammaExpansionTab[AValue];
end;

{ placement }

procedure TyTextRunOrigin(AX, AY: Single; AAlign: TAlignment; AAdvance: Integer;
  out AOriginX, AOriginY: Integer);
var
  ofsX, t: Single;
begin
  { InternalTextOutAngle 2403-2412: Floor(x - ofsX + 0.5), Floor(y + 0.5), in Single }
  case AAlign of
    taCenter: ofsX := AAdvance / 2;
    taRightJustify: ofsX := AAdvance;
  else
    ofsX := 0;
  end;
  t := AX - ofsX;
  t := t + 0.5;
  AOriginX := Floor(t);
  t := AY + 0.5;
  AOriginY := Floor(t);
end;

function TyTurnedRunPlace(const ASize: TSize; AX, AY: Single; AOrientation: Integer;
  AAlign: TAlignment; out APlace: TTyTurnedRunPlace): Boolean;
{ TurnedTextOut 2200-2262 (BGRATextOutAngle, bgratext.pas 1229-1353, for fqSystem): each TPointF
  operation of the original is one Single statement here, in the original's order. }
var
  sizeFactor: Integer;
  ang: Double;
  cosA, sinA, dy, t, f: Single;
  topLeftX, topLeftY, topRightX, topRightY, botRightX, botRightY, botLeftX, botLeftY: Single;
  posX, posY: Single;
  left, top: Single;
  rb: TRect;
  x, y, deltaX, deltaY: Integer;

  procedure RotBoundsAdd(APtX, APtY: Single);
  var
    q: Single;
  begin
    if APtX < left then left := APtX;
    if APtY < top then top := APtY;
    if Floor(APtX) < rb.Left then
    begin
      q := APtX / sizeFactor;
      rb.Left := Floor(q) * sizeFactor;
    end;
    if Floor(APtY) < rb.Top then
    begin
      q := APtY / sizeFactor;
      rb.Top := Floor(q) * sizeFactor;
    end;
    if Ceil(APtX) > rb.Right then
    begin
      q := APtX / sizeFactor;
      rb.Right := Ceil(q) * sizeFactor;
    end;
    if Ceil(APtY) > rb.Bottom then
    begin
      q := APtY / sizeFactor;
      rb.Bottom := Ceil(q) * sizeFactor;
    end;
  end;

begin
  sizeFactor := 1;
  { BGRA's extra vertical margin measures the run a second time with the orientation put back to
    the same angle, so it is always 0 and dy is 0 (2224-2226) }
  dy := 0;
  { cos(AOrientation*Pi/1800): the angle in Double, as FPC for Win64 computes it, and the run-time
    library's Cos and Sin, as the original calls FPC's. Rounded to Single, dcc64's give FPC
    Win64's bits for every orientation from -3600 to 3600 (measured); dcc32's (the x87's) differ
    in the last bits at the exact quarter turns, where the value should be 0 and both are a tiny
    number of the same sign, which the Floor and Ceil below take alike. }
  ang := AOrientation;
  ang := ang * cPiDouble;
  ang := ang / 1800;
  cosA := Cos(ang);
  sinA := Sin(ang);
  { TopLeft := PointF(sinA*dy, cosA*dy) }
  topLeftX := sinA * dy;
  topLeftY := cosA * dy;
  { posF := PointF(xf, yf); posF.Offset(TopLeft * (1/sizeFactor)) }
  posX := AX;
  posY := AY;
  f := 1 / sizeFactor;
  t := topLeftX * f;
  posX := posX + t;
  t := topLeftY * f;
  posY := posY + t;
  { TopRight := TopLeft + PointF(cosA*size.cx, -sinA*size.cx) }
  t := ASize.cx;
  t := cosA * t;
  topRightX := topLeftX + t;
  t := ASize.cx;
  t := sinA * t;
  t := -t;
  topRightY := topLeftY + t;
  { BottomRight := TopRight + PointF(sinA*size.cy, cosA*size.cy) }
  t := ASize.cy;
  t := sinA * t;
  botRightX := topRightX + t;
  t := ASize.cy;
  t := cosA * t;
  botRightY := topRightY + t;
  { BottomLeft := TopLeft + PointF(sinA*size.cy, cosA*size.cy) }
  t := ASize.cy;
  t := sinA * t;
  botLeftX := topLeftX + t;
  t := ASize.cy;
  t := cosA * t;
  botLeftY := topLeftY + t;
  rb := Rect(0, 0, 0, 0);
  top := 0;
  left := 0;
  RotBoundsAdd(topRightX, topRightY);
  RotBoundsAdd(botRightX, botRightY);
  RotBoundsAdd(botLeftX, botLeftY);
  Inc(rb.Right);
  Inc(rb.Bottom);
  { posF.Offset(Left/sizeFactor, Top/sizeFactor) }
  t := left / sizeFactor;
  posX := posX + t;
  t := top / sizeFactor;
  posY := posY + t;
  case AAlign of
    taCenter:
      begin
        { posF.Offset(-TopRight*(1/(2*sizeFactor))) }
        f := 1 / (2 * sizeFactor);
        t := -topRightX;
        t := t * f;
        posX := posX + t;
        t := -topRightY;
        t := t * f;
        posY := posY + t;
      end;
    taRightJustify:
      begin
        { posF.Offset(-TopRight*(1/sizeFactor)) }
        f := 1 / sizeFactor;
        t := -topRightX;
        t := t * f;
        posX := posX + t;
        t := -topRightY;
        t := t * f;
        posY := posY + t;
      end;
  end;
  x := Floor(posX);
  t := x;
  t := posX - t;
  t := t * sizeFactor;
  deltaX := TyTextHalfUp(t);
  y := Floor(posY);
  t := y;
  t := posY - t;
  t := t * sizeFactor;
  deltaY := TyTextHalfUp(t);
  if deltaX <> 0 then Inc(rb.Right, sizeFactor);
  if deltaY <> 0 then Inc(rb.Bottom, sizeFactor);
  APlace.X := x;
  APlace.Y := y;
  APlace.DeltaX := deltaX;
  APlace.DeltaY := deltaY;
  { GTurn.Canvas.TextOut(-rotBounds.Left+deltaX, -rotBounds.Top+deltaY, ...) (2331) }
  APlace.PenX := -rb.Left + deltaX;
  APlace.PenY := -rb.Top + deltaY;
  APlace.Width := rb.Right - rb.Left;
  APlace.Height := rb.Bottom - rb.Top;
  Result := (APlace.Width > 0) and (APlace.Height > 0);
end;

{ the blend }

{ the clip a BGRA bitmap holds: its ClipRect, which never reaches past the bitmap }
function TargetClip(const ATarget: TTyTextTarget): TRect;
begin
  Result := ATarget.ClipRect;
  if Result.Left < 0 then Result.Left := 0;
  if Result.Top < 0 then Result.Top := 0;
  if Result.Right > ATarget.Width then Result.Right := ATarget.Width;
  if Result.Bottom > ATarget.Height then Result.Bottom := ATarget.Height;
end;

{ FastBlendPixelInline (bgrablend.pas 1904-1941): a straight-alpha blend without gamma. The
  original's (not x) of a byte is 255 - x here. Every product stays below 2^32. }
procedure FastBlendPixel(ADest: PByte; const AInk: TTyTextInk);
var
  a1f, a2f, a12, a12m, alphaCorr: Cardinal;
  r, g, b, a: Cardinal;
begin
  case AInk.Alpha of
    0: ;
    255:
      begin
        ADest[0] := AInk.Blue;
        ADest[1] := AInk.Green;
        ADest[2] := AInk.Red;
        ADest[3] := 255;
      end;
  else
    case ADest[3] of
      0:
        begin
          ADest[0] := AInk.Blue;
          ADest[1] := AInk.Green;
          ADest[2] := AInk.Red;
          ADest[3] := AInk.Alpha;
        end;
      255:
        begin
          alphaCorr := AInk.Alpha;
          if alphaCorr >= 128 then Inc(alphaCorr);
          ADest[2] := Byte((ADest[2] * (256 - alphaCorr) + AInk.Red * (alphaCorr + 1)) shr 8);
          ADest[1] := Byte((ADest[1] * (256 - alphaCorr) + AInk.Green * (alphaCorr + 1)) shr 8);
          ADest[0] := Byte((ADest[0] * (256 - alphaCorr) + AInk.Blue * (alphaCorr + 1)) shr 8);
        end;
    else
      begin
        a12 := 65025 - Cardinal(255 - ADest[3]) * Cardinal(255 - AInk.Alpha);
        a12m := a12 shr 1;
        a1f := Cardinal(ADest[3]) * Cardinal(255 - AInk.Alpha);
        a2f := (Cardinal(AInk.Alpha) shl 8) - AInk.Alpha;
        r := (ADest[2] * a1f + AInk.Red * a2f + a12m) div a12;
        g := (ADest[1] * a1f + AInk.Green * a2f + a12m) div a12;
        b := (ADest[0] * a1f + AInk.Blue * a2f + a12m) div a12;
        a := (a12 + a12 shr 7) shr 8;
        ADest[0] := Byte(b);
        ADest[1] := Byte(g);
        ADest[2] := Byte(r);
        ADest[3] := Byte(a);
      end;
    end;
  end;
end;

{ DrawPixelInlineWithAlphaCheck and DrawPixelInlineNoAlphaCheck (bgrablend.pas 1767-1775,
  1828-1861): BGRA's gamma-aware blend, dmDrawWithTransparency. }
procedure DrawPixelWithAlphaCheck(ADest: PByte; const AInk: TTyTextInk);
var
  a1f, a2f, a12, a12m, alphaCorr: Cardinal;
  r, g, b, a: Cardinal;
begin
  case AInk.Alpha of
    0: ;
    255:
      begin
        ADest[0] := AInk.Blue;
        ADest[1] := AInk.Green;
        ADest[2] := AInk.Red;
        ADest[3] := 255;
      end;
  else
    case ADest[3] of
      0:
        begin
          ADest[0] := AInk.Blue;
          ADest[1] := AInk.Green;
          ADest[2] := AInk.Red;
          ADest[3] := AInk.Alpha;
        end;
      255:
        begin
          alphaCorr := AInk.Alpha;
          if alphaCorr >= 128 then Inc(alphaCorr);
          ADest[2] := GammaCompressionTab[(GammaExpansionTab[ADest[2]] * (256 - alphaCorr)
            + GammaExpansionTab[AInk.Red] * alphaCorr) shr 8];
          ADest[1] := GammaCompressionTab[(GammaExpansionTab[ADest[1]] * (256 - alphaCorr)
            + GammaExpansionTab[AInk.Green] * alphaCorr) shr 8];
          ADest[0] := GammaCompressionTab[(GammaExpansionTab[ADest[0]] * (256 - alphaCorr)
            + GammaExpansionTab[AInk.Blue] * alphaCorr) shr 8];
        end;
    else
      begin
        a12 := 65025 - Cardinal(255 - ADest[3]) * Cardinal(255 - AInk.Alpha);
        a12m := a12 shr 1;
        a1f := Cardinal(ADest[3]) * Cardinal(255 - AInk.Alpha);
        a2f := (Cardinal(AInk.Alpha) shl 8) - AInk.Alpha;
        r := GammaCompressionTab[(GammaExpansionTab[ADest[2]] * a1f
          + GammaExpansionTab[AInk.Red] * a2f + a12m) div a12];
        g := GammaCompressionTab[(GammaExpansionTab[ADest[1]] * a1f
          + GammaExpansionTab[AInk.Green] * a2f + a12m) div a12];
        b := GammaCompressionTab[(GammaExpansionTab[ADest[0]] * a1f
          + GammaExpansionTab[AInk.Blue] * a2f + a12m) div a12];
        a := (a12 + a12 shr 7) shr 8;
        ADest[0] := Byte(b);
        ADest[1] := Byte(g);
        ADest[2] := Byte(r);
        ADest[3] := Byte(a);
      end;
    end;
  end;
end;

{ InternalTextOutAngle 2582-2635. }
procedure BlendSubpixelRun(const ATarget: TTyTextTarget; const ARun: TTyTextRun;
  const AInk: TTyTextInk; AClearType: Boolean);
var
  clip: TRect;
  ink: TTyTextInk;
  w, h, px, py, dx, dy, cov, a: Integer;
  cr, cg, cb, ir, ig, ib, v: Integer;
  pc, dline, d: PByte;
begin
  w := ARun.Width;
  h := ARun.Height;
  if (w <= 0) or (h <= 0) or (Length(ARun.Cov) < w * h * 3) then Exit;
  clip := TargetClip(ATarget);
  ink := AInk;
  ir := AInk.Red;   { Integer copies: (byte - byte) goes negative here }
  ig := AInk.Green;
  ib := AInk.Blue;
  for py := 0 to h - 1 do
  begin
    dy := ARun.Top + py;
    if (dy < clip.Top) or (dy >= clip.Bottom) then Continue;
    pc := @ARun.Cov[py * w * 3];
    dline := PByte(ATarget.Bits) + NativeInt(dy) * ATarget.Stride;
    for px := 0 to w - 1 do
    begin
      cr := pc[px * 3];
      cg := pc[px * 3 + 1];
      cb := pc[px * 3 + 2];
      if (cr = 0) and (cg = 0) and (cb = 0) then Continue;
      dx := ARun.Left + px;
      { An opaque surface: each coverage on its own channel, as GDI lays it on a window. }
      if AClearType and (dx >= clip.Left) and (dx < clip.Right) then
      begin
        d := dline + dx * 4;
        if d[3] = 255 then
        begin
          v := d[2];
          d[2] := Byte(v + (ir - v) * (cr * AInk.Alpha div 255) div 255);
          v := d[1];
          d[1] := Byte(v + (ig - v) * (cg * AInk.Alpha div 255) div 255);
          v := d[0];
          d[0] := Byte(v + (ib - v) * (cb * AInk.Alpha div 255) div 255);
          Continue;
        end;
      end;
      cov := (cr + cg + cb) div 3;
      if cov > 0 then
      begin
        a := cov * AInk.Alpha div 255;
        if a > 0 then
        begin
          ink.Alpha := a;
          { ADest.FastBlendPixel: clipped against ClipRect there }
          if (dx >= clip.Left) and (dx < clip.Right) then
            FastBlendPixel(dline + dx * 4, ink);
        end;
      end;
    end;
  end;
end;

{ TGrayscaleMask.DrawAsAlpha (bgragrayscalemask.pas 879-882) -> TBGRADefaultBitmap.FillMask
  (bgradefaultbitmap.pas 3266-3275: nothing for a clear ink) -> FillRect over the mask's rectangle
  clipped to ClipRect -> TBGRASolidColorMaskScanner.ScanPutPixels (bgragradientscanner.pas 2503-2561):
  the ink with its alpha times the mask (ApplyOpacity, bgrablend.pas 1795-1798) through
  DrawPixelInlineWithAlphaCheck. }
procedure BlendMaskRun(const ATarget: TTyTextTarget; const ARun: TTyTextRun;
  const AInk: TTyTextInk);
var
  clip, r: TRect;
  ink: TTyTextInk;
  xb, yb: Integer;
  pm, d: PByte;
begin
  if AInk.Alpha = 0 then Exit;
  if (ARun.Width <= 0) or (ARun.Height <= 0)
    or (Length(ARun.Cov) < ARun.Width * ARun.Height) then Exit;
  clip := TargetClip(ATarget);
  r := Rect(ARun.Left, ARun.Top, ARun.Left + ARun.Width, ARun.Top + ARun.Height);
  if r.Left < clip.Left then r.Left := clip.Left;
  if r.Top < clip.Top then r.Top := clip.Top;
  if r.Right > clip.Right then r.Right := clip.Right;
  if r.Bottom > clip.Bottom then r.Bottom := clip.Bottom;
  if (r.Left >= r.Right) or (r.Top >= r.Bottom) then Exit;
  ink := AInk;
  for yb := r.Top to r.Bottom - 1 do
  begin
    pm := @ARun.Cov[(yb - ARun.Top) * ARun.Width + (r.Left - ARun.Left)];
    d := PByte(ATarget.Bits) + NativeInt(yb) * ATarget.Stride + r.Left * 4;
    for xb := r.Left to r.Right - 1 do
    begin
      ink.Alpha := Byte(Cardinal(AInk.Alpha) * (Cardinal(pm^) + 1) shr 8);
      DrawPixelWithAlphaCheck(d, ink);
      Inc(pm);
      Inc(d, 4);
    end;
  end;
end;

procedure TyBlendTextRun(const ATarget: TTyTextTarget; const ARun: TTyTextRun;
  const AInk: TTyTextInk; ASubpixels: Boolean);
begin
  if ATarget.Bits = nil then Exit;
  case ARun.Kind of
    trkSubpixel: BlendSubpixelRun(ATarget, ARun, AInk, ASubpixels);
    trkMask: BlendMaskRun(ATarget, ARun, AInk);
  end;
end;

{ the painter's calls }

function TyTextSize(const AFont: TTyTextFont; const AText: string): TSize;
begin
  { TBGRADefaultBitmap.TextSize (bgradefaultbitmap.pas 3066-3069) -> TBGRASystemFontRenderer.TextSize
    -> InternalTextSize -> InternalTextSizeAngle with orientation 0, which on Windows with the LCL
    (TEXTOUT_KERNING_PATCH, bgratext.pas 38-45) is InternalTextSizeStyle with BGRA's default run
    style: single line, left to right, no prefix (bgratext.pas 1474-1480, 894-902). }
  if GSource = nil then
    Exit(TSize.Create(0, 0));
  Result := GSource.TextSizeStyle(AFont, TyCleanTextOutString(AText), False, False);
end;

function TyTextExtent(const AFont: TTyTextFont; const AText: string): TSize;
begin
  if GSource = nil then
    Exit(TSize.Create(0, 0));
  Result := GSource.TextExtent(AFont, AText);
end;

function TyFontPixelMetric(const AFont: TTyTextFont): TTyFontPixelMetric;
begin
  if GSource = nil then
  begin
    Result := Default(TTyFontPixelMetric);
    Exit;
  end;
  Result := GSource.FontPixelMetric(AFont);
end;

{ TTyGdiTextRenderer.InternalTextOutAngle 2359-2401 (the choice of path, and the ink's polarity)
  with its blend 2582-2635 in TyBlendTextRun. A turned run with the prefix shown is BGRA's own path
  in the original (2391-2396): BGRA removes the prefix and draws with BGRATextOutAngle, which is the
  turned path's arithmetic on fresh surfaces (bgratext.pas 1944-1948), so the prefix is removed
  here and the turned path taken. }
procedure InternalTextOutAngle(const ATarget: TTyTextTarget; AX, AY: Single;
  AOrientation: Integer; const AText: string; const AFont: TTyTextFont; const AInk: TTyTextInk;
  AAlign: TAlignment; AShowPrefix, ARightToLeft: Boolean);
var
  run: TTyTextRun;
  s: string;
begin
  if AText = '' then Exit;
  if GSource = nil then Exit;
  if AOrientation mod 3600 <> 0 then
  begin
    if AInk.Alpha <> 0 then
    begin
      s := AText;
      if AShowPrefix then
        s := TyRemoveTextPrefix(s);
      if GSource.RenderTurnedRun(AFont, AX, AY, AOrientation, AAlign, s, run) then
        TyBlendTextRun(ATarget, run, AInk, False);
    end;
    Exit;
  end;
  if AInk.Alpha = 0 then Exit;
  { Light ink is drawn white on black, as Windows draws light text. }
  if GSource.RenderRun(AFont, AX, AY, AAlign, AText, TyTextInkIsLight(AInk), ARightToLeft,
    AShowPrefix, run) then
    TyBlendTextRun(ATarget, run, AInk, GSource.SubpixelText);
end;

procedure TyTextOutAngle(const ATarget: TTyTextTarget; AX, AY: Single; AOrientation: Integer;
  const AText: string; const AFont: TTyTextFont; const AInk: TTyTextInk; AAlign: TAlignment;
  ARightToLeft: Boolean);
begin
  { TBGRADefaultBitmap.TextOutAngle (bgradefaultbitmap.pas 2954-2959): the pen less the font's
    vertical anchor offset, which is 0 for the default anchor (the top, 946-974); CR, LF and TAB
    removed; TBGRASystemFontRenderer.TextOutAngle (bgratext.pas 1549-1555) without the prefix. }
  InternalTextOutAngle(ATarget, AX, AY, AOrientation, TyCleanTextOutString(AText), AFont, AInk,
    AAlign, False, ARightToLeft);
end;

procedure TyTextRect(const ATarget: TTyTextTarget; const ARect: TRect; AX, AY: Integer;
  const AText: string; const AFont: TTyTextFont; const AInk: TTyTextInk;
  const AStyle: TTyTextStyle);
{ TBGRASystemFontRenderer.InternalTextRect (bgratext.pas 1723-1825), the single-line case, reached
  from TBGRADefaultBitmap.TextRect (bgradefaultbitmap.pas 3050-3055) for the default anchor. The
  clip is the target's own, narrowed to ARect for the run and given back after (ATarget is not
  changed: the narrowed clip lives in a copy). }
var
  t: TTyTextTarget;
  r: TRect;
  x, y: Integer;
begin
  if AText = '' then Exit;
  t := ATarget;
  r := ARect;
  if AStyle.Clipping then
  begin
    { TRect.Intersect(previousClip, ARect); empty: nothing to draw }
    if r.Left > t.ClipRect.Left then t.ClipRect.Left := r.Left;
    if r.Top > t.ClipRect.Top then t.ClipRect.Top := r.Top;
    if r.Right < t.ClipRect.Right then t.ClipRect.Right := r.Right;
    if r.Bottom < t.ClipRect.Bottom then t.ClipRect.Bottom := r.Bottom;
    if (t.ClipRect.Right <= t.ClipRect.Left) or (t.ClipRect.Bottom <= t.ClipRect.Top) then Exit;
  end;
  if not (AStyle.Alignment in [taCenter, taRightJustify]) then r.Left := AX;
  if not (AStyle.Layout in [ttlCenter, ttlBottom]) then r.Top := AY;
  if (r.Right <= r.Left) and AStyle.Clipping then Exit;
  if AStyle.Layout = ttlCenter then
    y := (r.Top + r.Bottom) div 2
  else if AStyle.Layout = ttlBottom then
    y := r.Bottom
  else
    y := r.Top;
  if AStyle.Alignment = taCenter then
    x := (r.Left + r.Right) div 2
  else if AStyle.Alignment = taRightJustify then
    x := r.Right
  else
    x := r.Left;
  if GSource = nil then Exit;
  { InternalTextSize(sUTF8, style.ShowPrefix): orientation 0, BGRA's default run style, left to
    right (bgratext.pas 1468-1480) }
  if AStyle.Layout = ttlCenter then
    Dec(y, GSource.TextSizeStyle(AFont, AText, False, AStyle.ShowPrefix).cy div 2);
  if AStyle.Layout = ttlBottom then
    Dec(y, GSource.TextSizeStyle(AFont, AText, False, AStyle.ShowPrefix).cy);
  InternalTextOutAngle(t, x, y, 0, AText, AFont, AInk, AStyle.Alignment, AStyle.ShowPrefix,
    AStyle.RightToLeft);
end;

function TyTextBySubpixels: Boolean;
begin
  Result := (GSource <> nil) and GSource.SubpixelText;
end;

procedure TyForgetSubpixelText;
begin
  if GSource <> nil then
    GSource.ForgetSubpixelText;
end;

procedure TyTextDropKept;
begin
  if GSource <> nil then
    GSource.DropKept;
end;

initialization
  BuildGammaCompression;

end.
