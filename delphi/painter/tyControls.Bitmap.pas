unit tyControls.Bitmap;

{ THE NEUTRAL NAMES OF THE BITMAP AND PIXEL TYPES, Delphi's side.

  The chart names a bitmap, a pixel, the draw modes it puts a bitmap with and the text layout
  through this unit. On Lazarus the twin of this unit (source/lazarus/tyControls.Bitmap.pas) is
  nothing but BGRABitmap's own names under another spelling. Here they are declared over Image32
  (delphi/image32, ty-prefixed): TTyBitmap is a class around a TImage32 with the subset of
  TBGRABitmap's members the chart uses, and each of them behaves as TBGRABitmap's does -- the
  arithmetic is BGRABitmap's (11.6.6, the version TyControls 591575de builds with), ported, and
  each routine names what it ports.

  PIXEL MEMORY. Four bytes a pixel, blue, green, red, alpha in that order (TBGRAPixel on Windows,
  Image32's TARGB), straight (not premultiplied) alpha, rows from the top, each row right after
  the previous one: ScanLine[y] + Width = ScanLine[y + 1], and a PLongWord walk over a row holds,
  alpha in the top byte of each LongWord. Coordinates are pixels, (0, 0) the top-left one.

  THE CANVAS. Canvas2D is the bitmap's canvas, made on first use and kept with the bitmap, as
  BGRABitmap keeps its TBGRACanvas2D: the chart reads Canvas2D.matrix[i, j] (i 1..2, j 1..3,
  BGRA's TAffineMatrix order) and sets Canvas2D.linearBlend. Its class is the raster a painter
  draws with; this unit only declares the base (TTyBitmapCanvas2D) and asks the registered class
  for an instance: TyRegisterBitmapCanvas2D, which tyControls.Raster.Image32 calls when it is
  linked in.

  CODECS. A bitmap reads and writes files through a register of codecs by format name:
  TyRegisterBitmapCodec(class of TTyBitmapCodec). BMP is registered here (reading through
  Image32's tyImg32.Fmt.BMP, writing 32-bit BI_RGB so that alpha comes back). Create(stream),
  Create(fileName), LoadFromStream and LoadFromFile ask each registered codec whether it
  recognises the data; SaveToStreamAsPng asks for the codec named 'png'. When there is none they
  raise ETyBitmapCodec. PNG and JPEG are registered by the framework packages (phase 3).

  LIMITS. Image32 refuses a bitmap wider or taller than 20000 pixels. InvalidateBitmap and
  LoadFromBitmapIfNeeded do nothing: BGRABitmap keeps a second copy for the LCL's canvas, this
  bitmap has only its pixels.

  CREDIT. The arithmetic and algorithms named as BGRABitmap's are translated from BGRABitmap 11.6.6
  (by Johann Elsass, "circular", and contributors; LGPL-3.0 with the linking exception, kept by
  this translation; see THIRD-PARTY-NOTICES.md). }

{$EXCESSPRECISION OFF}
{$POINTERMATH ON}
{$RANGECHECKS OFF}
{$OVERFLOWCHECKS OFF}

interface

uses
  System.SysUtils, System.Classes, System.Types, tyImg32;

type
  { One pixel: BGRABitmap's TBGRAPixel (field names as the chart uses them) }
  TTyPixel = packed record
    blue, green, red, alpha: Byte;
  end;
  PTyPixel = ^TTyPixel;

  { How PutImage, StretchPutImage and FillRect lay pixels: tydmSet copies, tydmLinearBlend is
    BGRA's dmLinearBlend (source over, plain sRGB), tydmDrawWithTransparency BGRA's default
    dmDrawWithTransparency (source over in gamma-expanded light, BGRA's gamma 1.7). The chart uses
    the first two; the third is here for the painter's chrome, which BGRA draws that way. }
  TTyDrawMode = (tydmSet, tydmLinearBlend, tydmDrawWithTransparency);

  { The LCL's TTextLayout under the same names }
  TTextLayout = (tlTop, tlCenter, tlBottom);

  { A pixel in BGRA's gamma-expanded light (TExpandedPixel): channels 0..65535 }
  TTyExpandedPixel = record
    red, green, blue, alpha: Word;
  end;

  ETyBitmap = class(Exception);
  ETyBitmapCodec = class(ETyBitmap);

  TTyBitmap = class;

  { THE BITMAP'S CANVAS, as the chart sees it: the base of the raster a painter draws with
    (tyControls.Raster). linearBlend is BGRA's TBGRACanvas2D.linearBlend -- a property of the
    canvas, not of its saved state; matrix[ARow, ACol] the current transform, BGRA's
    TAffineMatrix order: [1, 1] [1, 2] [1, 3] the first row (x' = [1,1] x + [1,2] y + [1,3]),
    [2, 1] [2, 2] [2, 3] the second. }
  TTyBitmapCanvas2D = class
  private
    FBitmap: TTyBitmap;
    FLinearBlend: Boolean;
  protected
    function GetMatrixEntry(ARow, ACol: Integer): Single; virtual; abstract;
  public
    constructor Create(ABitmap: TTyBitmap); virtual;
    property Bitmap: TTyBitmap read FBitmap;
    property linearBlend: Boolean read FLinearBlend write FLinearBlend;
    property matrix[ARow, ACol: Integer]: Single read GetMatrixEntry;
  end;
  TTyBitmapCanvas2DClass = class of TTyBitmapCanvas2D;

  { A FILE FORMAT. FormatName in lower case ('bmp', 'png', 'jpeg'); Recognizes looks at the
    stream from its position and puts the position back; LoadFromStream replaces ABitmap's size
    and pixels; SaveToStream writes ABitmap at the stream's position. }
  TTyBitmapCodec = class
  public
    class function FormatName: string; virtual; abstract;
    class function Recognizes(AStream: TStream): Boolean; virtual; abstract;
    class procedure LoadFromStream(AStream: TStream; ABitmap: TTyBitmap); virtual; abstract;
    class procedure SaveToStream(ABitmap: TTyBitmap; AStream: TStream); virtual; abstract;
  end;
  TTyBitmapCodecClass = class of TTyBitmapCodec;

  TTyBitmap = class
  private
    FImage: TImage32;
    FClipRect: TRect;
    FCanvas2D: TTyBitmapCanvas2D;
    function GetWidth: Integer;
    function GetHeight: Integer;
    procedure SetClipRect(const AValue: TRect);
    function GetScanLine(AY: Integer): PTyPixel;
    function GetCanvas2D: TTyBitmapCanvas2D;
    function Row(AY: Integer): PTyPixel; inline;
    procedure PutRect(AX, AY: Integer; ASource: TTyBitmap; const ASourceRect: TRect;
      AMode: TTyDrawMode; AOpacity: Byte);
  public
    { BGRA's constructors: empty; AWidth x AHeight of transparent black (zero bytes); filled
      with AColor; read from a stream or a file through the codecs }
    constructor Create; overload;
    constructor Create(AWidth, AHeight: Integer); overload;
    constructor Create(AWidth, AHeight: Integer; const AColor: TTyPixel); overload;
    constructor Create(AStream: TStream); overload;
    constructor Create(const AFileName: string); overload;
    destructor Destroy; override;

    { A new size: nothing when it is the same; otherwise the pixels are lost (here: zero) and
      ClipRect becomes the whole bitmap. Negative sizes are 0. }
    procedure SetSize(AWidth, AHeight: Integer);
    { ClipRect is the whole bitmap again }
    procedure NoClip;

    { the pixel at (AX, AY); transparent outside the bitmap (not outside ClipRect) }
    function GetPixel(AX, AY: Integer): TTyPixel;
    { replaces the pixel at (AX, AY) when it lies inside ClipRect }
    procedure SetPixel(AX, AY: Integer; const AColor: TTyPixel);

    { every pixel AColor, ClipRect or not (BGRA's Fill(TBGRAPixel)) }
    procedure Fill(const AColor: TTyPixel);
    { the pixels from (ALeft, ATop) up to (ARight, ABottom) excluded, inside ClipRect, laid
      with AColor in AMode (BGRA's solid brushes at full alpha) }
    procedure FillRect(ALeft, ATop, ARight, ABottom: Integer; const AColor: TTyPixel;
      AMode: TTyDrawMode = tydmSet); overload;
    procedure FillRect(const ARect: TRect; const AColor: TTyPixel;
      AMode: TTyDrawMode = tydmSet); overload;

    { ASource's pixels with their top-left at (AX, AY), inside ClipRect, laid in AMode at
      AOpacity: tydmSet copies at 255 and merges in gamma-expanded light below it (BGRA's
      MergeBGRAWithGammaCorrection); tydmLinearBlend is FastBlendPixel, the opacity applied to
      the source's alpha first; tydmDrawWithTransparency the same with BGRA's gamma blend }
    procedure PutImage(AX, AY: Integer; ASource: TTyBitmap; AMode: TTyDrawMode;
      AOpacity: Byte = 255);
    { the part ASourceRect of ASource at (AX, AY), the source repeated when the rect reaches
      past it (BGRA's PutImagePart) }
    procedure PutImagePart(AX, AY: Integer; ASource: TTyBitmap; const ASourceRect: TRect;
      AMode: TTyDrawMode; AOpacity: Byte = 255);
    { ASource resampled to ARect (BGRA's StretchPutImage: its own nearest-with-transition
      resampler, not a filter), then laid as PutImage does }
    procedure StretchPutImage(const ARect: TRect; ASource: TTyBitmap; AMode: TTyDrawMode;
      AOpacity: Byte = 255);
    { every pixel inside ClipRect made AAlpha / 255 as opaque, BGRA's rounding (an erase of
      255 - AAlpha); a pixel left with no alpha becomes transparent black }
    procedure ApplyGlobalOpacity(AAlpha: Byte);

    { nothing here: BGRA's second copy of the pixels for the LCL does not exist }
    procedure InvalidateBitmap;
    procedure LoadFromBitmapIfNeeded;

    { through the registered codecs; ETyBitmapCodec when none recognises the data }
    procedure LoadFromStream(AStream: TStream);
    procedure LoadFromFile(const AFileName: string);
    { through the codec named 'png'; ETyBitmapCodec when there is none }
    procedure SaveToStreamAsPng(AStream: TStream);
    { through the codec named AFormatName (Delphi only; 'bmp' is always there) }
    procedure SaveToStreamAs(AStream: TStream; const AFormatName: string);

    property Width: Integer read GetWidth;
    property Height: Integer read GetHeight;
    { the rectangle PutImage, FillRect, SetPixel, ApplyGlobalOpacity and every drawing on the
      bitmap stay inside; written, it is intersected with the bitmap }
    property ClipRect: TRect read FClipRect write SetClipRect;
    { the first pixel of row AY (ERangeError outside the bitmap) }
    property ScanLine[AY: Integer]: PTyPixel read GetScanLine;
    property Canvas2D: TTyBitmapCanvas2D read GetCanvas2D;
    { the Image32 bitmap underneath (Delphi only, for the framework packages) }
    property Image32: TImage32 read FImage;
  end;

const
  TyPixelTransparent: TTyPixel = (blue: 0; green: 0; red: 0; alpha: 0);
  TyPixelBlack: TTyPixel = (blue: 0; green: 0; red: 0; alpha: 255);

{ the pixel of these channels: BGRA(ARed, AGreen, ABlue, AAlpha) }
function TyPixel(ARed, AGreen, ABlue, AAlpha: Byte): TTyPixel; inline;

{ ---- the canvas a bitmap makes (tyControls.Raster.Image32 registers its class) ---- }

procedure TyRegisterBitmapCanvas2D(AClass: TTyBitmapCanvas2DClass);
function TyBitmapCanvas2DClass: TTyBitmapCanvas2DClass;

{ ---- codecs ---- }

{ adds ACodec, or puts it in the place of the registered codec of the same format name }
procedure TyRegisterBitmapCodec(ACodec: TTyBitmapCodecClass);
procedure TyUnregisterBitmapCodec(ACodec: TTyBitmapCodecClass);
{ the codec of that format name (any case), nil when none is registered }
function TyBitmapCodecFor(const AFormatName: string): TTyBitmapCodecClass;

{ ---- BGRABitmap's pixel arithmetic (Delphi only; what the raster blends with) ----
  Ported from BGRABitmap 11.6.6: bgrablend.pas, bgrapixel.inc, basiccolorspace.inc. The gamma
  tables are BGRA's for its default gamma 1.7, the expansion table copied from what FPC computes
  (power() differs between the two RTLs in the last bits) and the compression table built from
  it as BGRASetGamma does. }
var
  TyGammaExpansionTab: array[0..255] of Word;
  TyGammaCompressionTab: array[0..65535] of Byte;

{ ApplyOpacity: AOpacity1 * (AOpacity2 + 1) shr 8 }
function TyApplyOpacity(AOpacity1, AOpacity2: Byte): Byte; inline;
{ FastRoundDiv257 }
function TyFastRoundDiv257(AValue: Cardinal): Byte; inline;
{ GammaExpansion }
function TyGammaExpansion(const AColor: TTyPixel): TTyExpandedPixel; inline;
{ DrawPixelInlineWithAlphaCheck: AColor over ADest in gamma-expanded light }
procedure TyDrawPixel(ADest: PTyPixel; const AColor: TTyPixel);
{ the same, AColor's alpha first through ApplyOpacity(alpha, AOpacity) }
procedure TyDrawPixelOpacity(ADest: PTyPixel; AColor: TTyPixel; AOpacity: Byte);
{ DrawExpandedPixelInlineNoAlphaCheck: an expanded colour at alpha AAlpha over ADest }
procedure TyDrawExpandedPixel(ADest: PTyPixel; const AColor: TTyExpandedPixel; AAlpha: Byte);
{ FastBlendPixelInline: AColor over ADest in plain sRGB }
procedure TyFastBlendPixel(ADest: PTyPixel; const AColor: TTyPixel); inline;
{ the same, AColor's alpha first through ApplyOpacity(alpha, AOpacity) }
procedure TyFastBlendPixelOpacity(ADest: PTyPixel; AColor: TTyPixel; AOpacity: Byte);
{ MergeBGRAWithGammaCorrection (the 64-bit build's arithmetic) }
function TyMergeWithGamma(const AColor1: TTyPixel; AWeight1: Byte; const AColor2: TTyPixel;
  AWeight2: Byte): TTyPixel;

implementation

uses
  tyImg32.Fmt.BMP;

const
  { BGRA's GammaExpansionTab and GammaExpansionTabHalf for gamma 1.7, as FPC 3.2.2 x86_64
    computes them in BGRASetGamma (dumped from BGRABitmap 11.6.6) }
  CGammaExpansion: array[0..255] of Word = (
    0, 5, 17, 34, 56, 82, 112, 145, 182, 223, 266, 313, 363, 416, 472, 531, 592, 656, 723, 793, 865,
    940, 1017, 1097, 1180, 1264, 1351, 1441, 1533, 1627, 1724, 1823, 1924, 2027, 2132, 2240, 2350,
    2462, 2576, 2693, 2811, 2931, 3054, 3179, 3305, 3434, 3565, 3698, 3832, 3969, 4108, 4248, 4391,
    4535, 4682, 4830, 4981, 5133, 5287, 5443, 5600, 5760, 5921, 6085, 6250, 6417, 6585, 6756, 6928,
    7102, 7278, 7456, 7635, 7816, 7999, 8184, 8370, 8558, 8748, 8940, 9133, 9328, 9524, 9723, 9923,
    10124, 10328, 10533, 10739, 10948, 11158, 11369, 11582, 11797, 12014, 12232, 12451, 12673, 12896,
    13120, 13346, 13574, 13803, 14034, 14266, 14500, 14736, 14973, 15212, 15452, 15694, 15937, 16182,
    16428, 16676, 16925, 17176, 17429, 17683, 17938, 18195, 18454, 18714, 18976, 19239, 19503, 19769,
    20036, 20305, 20576, 20848, 21121, 21396, 21672, 21950, 22229, 22510, 22792, 23075, 23360, 23647,
    23935, 24224, 24515, 24807, 25100, 25395, 25692, 25990, 26289, 26589, 26892, 27195, 27500, 27806,
    28114, 28423, 28733, 29045, 29358, 29673, 29989, 30306, 30625, 30945, 31266, 31589, 31913, 32239,
    32566, 32894, 33224, 33555, 33887, 34221, 34556, 34892, 35230, 35569, 35909, 36251, 36594, 36938,
    37284, 37631, 37979, 38329, 38680, 39032, 39386, 39741, 40097, 40455, 40813, 41174, 41535, 41898,
    42262, 42627, 42994, 43362, 43731, 44101, 44473, 44846, 45221, 45596, 45973, 46351, 46731, 47112,
    47494, 47877, 48261, 48647, 49034, 49423, 49812, 50203, 50595, 50989, 51383, 51779, 52176, 52575,
    52974, 53375, 53777, 54181, 54585, 54991, 55398, 55806, 56216, 56627, 57039, 57452, 57866, 58282,
    58699, 59117, 59537, 59957, 60379, 60802, 61226, 61652, 62078, 62506, 62935, 63366, 63797, 64230,
    64664, 65099, 65535);
  CGammaExpansionHalf: array[0..254] of Word = (
    2, 11, 25, 45, 69, 96, 128, 163, 202, 244, 289, 338, 389, 444, 501, 561, 624, 689, 758, 829, 902,
    978, 1057, 1138, 1222, 1308, 1396, 1487, 1580, 1675, 1773, 1873, 1975, 2079, 2186, 2295, 2406,
    2519, 2634, 2752, 2871, 2993, 3116, 3242, 3370, 3499, 3631, 3765, 3900, 4038, 4178, 4319, 4463,
    4608, 4756, 4905, 5056, 5209, 5364, 5521, 5680, 5840, 6003, 6167, 6333, 6501, 6670, 6842, 7015,
    7190, 7367, 7545, 7726, 7908, 8091, 8277, 8464, 8653, 8844, 9036, 9230, 9426, 9623, 9822, 10023,
    10226, 10430, 10636, 10843, 11052, 11263, 11475, 11689, 11905, 12122, 12341, 12562, 12784, 13008,
    13233, 13460, 13688, 13918, 14150, 14383, 14618, 14854, 15092, 15332, 15573, 15815, 16059, 16305,
    16552, 16801, 17051, 17303, 17556, 17811, 18067, 18325, 18584, 18845, 19107, 19371, 19636, 19903,
    20171, 20440, 20712, 20984, 21258, 21534, 21811, 22089, 22369, 22651, 22933, 23218, 23503, 23791,
    24079, 24369, 24661, 24953, 25248, 25543, 25841, 26139, 26439, 26740, 27043, 27347, 27653, 27960,
    28268, 28578, 28889, 29201, 29515, 29831, 30147, 30465, 30785, 31105, 31428, 31751, 32076, 32402,
    32730, 33059, 33389, 33721, 34054, 34388, 34724, 35061, 35399, 35739, 36080, 36422, 36766, 37111,
    37457, 37805, 38154, 38504, 38856, 39209, 39563, 39919, 40276, 40634, 40993, 41354, 41716, 42080,
    42444, 42810, 43178, 43546, 43916, 44287, 44660, 45033, 45408, 45785, 46162, 46541, 46921, 47302,
    47685, 48069, 48454, 48841, 49228, 49617, 50008, 50399, 50792, 51186, 51581, 51978, 52375, 52774,
    53175, 53576, 53979, 54383, 54788, 55194, 55602, 56011, 56421, 56833, 57245, 57659, 58074, 58490,
    58908, 59327, 59747, 60168, 60590, 61014, 61439, 61865, 62292, 62721, 63150, 63581, 64013, 64447,
    64881, 65317);

var
  GCanvasClass: TTyBitmapCanvas2DClass = nil;
  GCodecs: array of TTyBitmapCodecClass = nil;

{ ---------------------------------------------------------------------------------------------- }
{ pixel arithmetic }

function TyPixel(ARed, AGreen, ABlue, AAlpha: Byte): TTyPixel;
begin
  Result.red := ARed;
  Result.green := AGreen;
  Result.blue := ABlue;
  Result.alpha := AAlpha;
end;

function TyApplyOpacity(AOpacity1, AOpacity2: Byte): Byte;
begin
  Result := Byte((Cardinal(AOpacity1) * (Cardinal(AOpacity2) + 1)) shr 8);
end;

function TyFastRoundDiv257(AValue: Cardinal): Byte;
begin
  Result := Byte((AValue + 127 - (AValue shr 8)) shr 8);
end;

function TyGammaExpansion(const AColor: TTyPixel): TTyExpandedPixel;
begin
  Result.red := TyGammaExpansionTab[AColor.red];
  Result.green := TyGammaExpansionTab[AColor.green];
  Result.blue := TyGammaExpansionTab[AColor.blue];
  Result.alpha := (AColor.alpha shl 8) + AColor.alpha;
end;

{ DrawPixelInlineNoAlphaCheck (bgrablend.pas) }
procedure DrawPixelNoAlphaCheck(ADest: PTyPixel; const AColor: TTyPixel);
var
  a1f, a2f, a12, a12m, alphaCorr: Cardinal;
begin
  case ADest^.alpha of
    0: ADest^ := AColor;
    255:
      begin
        alphaCorr := AColor.alpha;
        if alphaCorr >= 128 then Inc(alphaCorr);
        ADest^.red := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.red] * (256 - alphaCorr)
          + TyGammaExpansionTab[AColor.red] * alphaCorr) shr 8];
        ADest^.green := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.green] * (256 - alphaCorr)
          + TyGammaExpansionTab[AColor.green] * alphaCorr) shr 8];
        ADest^.blue := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.blue] * (256 - alphaCorr)
          + TyGammaExpansionTab[AColor.blue] * alphaCorr) shr 8];
      end;
  else
    begin
      a12 := 65025 - Cardinal(255 - ADest^.alpha) * Cardinal(255 - AColor.alpha);
      a12m := a12 shr 1;
      a1f := Cardinal(ADest^.alpha) * Cardinal(255 - AColor.alpha);
      a2f := (Cardinal(AColor.alpha) shl 8) - AColor.alpha;
      ADest^.red := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.red] * a1f
        + TyGammaExpansionTab[AColor.red] * a2f + a12m) div a12];
      ADest^.green := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.green] * a1f
        + TyGammaExpansionTab[AColor.green] * a2f + a12m) div a12];
      ADest^.blue := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.blue] * a1f
        + TyGammaExpansionTab[AColor.blue] * a2f + a12m) div a12];
      ADest^.alpha := (a12 + a12 shr 7) shr 8;
    end;
  end;
end;

procedure TyDrawPixel(ADest: PTyPixel; const AColor: TTyPixel);
begin
  case AColor.alpha of
    0: ;
    255: ADest^ := AColor;
  else
    DrawPixelNoAlphaCheck(ADest, AColor);
  end;
end;

procedure TyDrawPixelOpacity(ADest: PTyPixel; AColor: TTyPixel; AOpacity: Byte);
begin
  AColor.alpha := TyApplyOpacity(AColor.alpha, AOpacity);
  TyDrawPixel(ADest, AColor);
end;

procedure TyDrawExpandedPixel(ADest: PTyPixel; const AColor: TTyExpandedPixel; AAlpha: Byte);
var
  a1f, a2f, a12, a12m, alphaCorr: Cardinal;
begin
  case ADest^.alpha of
    0:
      begin
        ADest^.red := TyGammaCompressionTab[AColor.red];
        ADest^.green := TyGammaCompressionTab[AColor.green];
        ADest^.blue := TyGammaCompressionTab[AColor.blue];
        ADest^.alpha := AAlpha;
      end;
    255:
      begin
        alphaCorr := AAlpha;
        if alphaCorr >= 128 then Inc(alphaCorr);
        ADest^.red := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.red] * (256 - alphaCorr)
          + Cardinal(AColor.red) * alphaCorr) shr 8];
        ADest^.green := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.green] * (256 - alphaCorr)
          + Cardinal(AColor.green) * alphaCorr) shr 8];
        ADest^.blue := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.blue] * (256 - alphaCorr)
          + Cardinal(AColor.blue) * alphaCorr) shr 8];
      end;
  else
    begin
      a12 := 65025 - Cardinal(255 - ADest^.alpha) * Cardinal(255 - AAlpha);
      a12m := a12 shr 1;
      a1f := Cardinal(ADest^.alpha) * Cardinal(255 - AAlpha);
      a2f := (Cardinal(AAlpha) shl 8) - AAlpha;
      ADest^.red := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.red] * a1f
        + Cardinal(AColor.red) * a2f + a12m) div a12];
      ADest^.green := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.green] * a1f
        + Cardinal(AColor.green) * a2f + a12m) div a12];
      ADest^.blue := TyGammaCompressionTab[(TyGammaExpansionTab[ADest^.blue] * a1f
        + Cardinal(AColor.blue) * a2f + a12m) div a12];
      ADest^.alpha := (a12 + a12 shr 7) shr 8;
    end;
  end;
end;

procedure TyFastBlendPixel(ADest: PTyPixel; const AColor: TTyPixel);
var
  a1f, a2f, a12, a12m, alphaCorr: Cardinal;
begin
  case AColor.alpha of
    0: ;
    255: ADest^ := AColor;
  else
    case ADest^.alpha of
      0: ADest^ := AColor;
      255:
        begin
          alphaCorr := AColor.alpha;
          if alphaCorr >= 128 then Inc(alphaCorr);
          ADest^.red := (ADest^.red * (256 - alphaCorr) + AColor.red * (alphaCorr + 1)) shr 8;
          ADest^.green := (ADest^.green * (256 - alphaCorr) + AColor.green * (alphaCorr + 1)) shr 8;
          ADest^.blue := (ADest^.blue * (256 - alphaCorr) + AColor.blue * (alphaCorr + 1)) shr 8;
        end;
    else
      begin
        a12 := 65025 - Cardinal(255 - ADest^.alpha) * Cardinal(255 - AColor.alpha);
        a12m := a12 shr 1;
        a1f := Cardinal(ADest^.alpha) * Cardinal(255 - AColor.alpha);
        a2f := (Cardinal(AColor.alpha) shl 8) - AColor.alpha;
        ADest^.red := (ADest^.red * a1f + AColor.red * a2f + a12m) div a12;
        ADest^.green := (ADest^.green * a1f + AColor.green * a2f + a12m) div a12;
        ADest^.blue := (ADest^.blue * a1f + AColor.blue * a2f + a12m) div a12;
        ADest^.alpha := (a12 + a12 shr 7) shr 8;
      end;
    end;
  end;
end;

procedure TyFastBlendPixelOpacity(ADest: PTyPixel; AColor: TTyPixel; AOpacity: Byte);
begin
  AColor.alpha := TyApplyOpacity(AColor.alpha, AOpacity);
  TyFastBlendPixel(ADest, AColor);
end;

function TyMergeWithGamma(const AColor1: TTyPixel; AWeight1: Byte; const AColor2: TTyPixel;
  AWeight2: Byte): TTyPixel;
var
  w1, w2, f1, f2, f12, a: UInt64;
begin
  w1 := AWeight1;
  w2 := AWeight2;
  if (w1 = 0) or (AColor1.alpha = 0) then
  begin
    if (w2 = 0) or (AColor2.alpha = 0) then Result := TyPixelTransparent
    else Result := AColor2;
  end
  else if (w2 = 0) or (AColor2.alpha = 0) then
    Result := AColor1
  else
  begin
    f1 := UInt64(AColor1.alpha) * w1;
    f2 := UInt64(AColor2.alpha) * w2;
    a := (f1 + f2 + ((w1 + w2) shr 1)) div (w1 + w2);
    if a = 0 then
    begin
      Result := TyPixelTransparent;
      Exit;
    end;
    Result.alpha := Byte(a);
    f12 := f1 + f2;
    Result.red := TyGammaCompressionTab[(TyGammaExpansionTab[AColor1.red] * f1
      + TyGammaExpansionTab[AColor2.red] * f2) div f12];
    Result.green := TyGammaCompressionTab[(TyGammaExpansionTab[AColor1.green] * f1
      + TyGammaExpansionTab[AColor2.green] * f2) div f12];
    Result.blue := TyGammaCompressionTab[(TyGammaExpansionTab[AColor1.blue] * f1
      + TyGammaExpansionTab[AColor2.blue] * f2) div f12];
  end;
end;

{ BGRASetGamma's loop over the expansion tables: [previous half step, next half step) of the
  expanded range compresses to i }
procedure BuildGammaTables;
var
  i, j, prevpos, nextpos: Integer;
begin
  for i := 0 to 255 do TyGammaExpansionTab[i] := CGammaExpansion[i];
  nextpos := 0;
  for i := 0 to 255 do
  begin
    prevpos := nextpos;
    if i = 255 then nextpos := 65536
    else nextpos := CGammaExpansionHalf[i];
    for j := prevpos to nextpos - 1 do TyGammaCompressionTab[j] := Byte(i);
  end;
  TyGammaCompressionTab[0] := 0;
end;

{ one pixel of a source laid on another in a mode at an opacity: BGRA's PutPixels (bgrablend.pas;
  for tydmSet below 255, CopyPixelsWithOpacity) }
procedure PutOnePixel(ADest: PTyPixel; const ASource: TTyPixel; AMode: TTyDrawMode;
  AOpacity: Byte); inline;
begin
  case AMode of
    tydmSet:
      if AOpacity = 255 then ADest^ := ASource
      else ADest^ := TyMergeWithGamma(ASource, AOpacity, ADest^, 255 - AOpacity);
    tydmLinearBlend:
      if AOpacity = 255 then TyFastBlendPixel(ADest, ASource)
      else TyFastBlendPixelOpacity(ADest, ASource, AOpacity);
  else
    if AOpacity = 255 then TyDrawPixel(ADest, ASource)
    else TyDrawPixelOpacity(ADest, ASource, AOpacity);
  end;
end;

{ ---------------------------------------------------------------------------------------------- }
{ the canvas register }

constructor TTyBitmapCanvas2D.Create(ABitmap: TTyBitmap);
begin
  inherited Create;
  FBitmap := ABitmap;
end;

procedure TyRegisterBitmapCanvas2D(AClass: TTyBitmapCanvas2DClass);
begin
  GCanvasClass := AClass;
end;

function TyBitmapCanvas2DClass: TTyBitmapCanvas2DClass;
begin
  Result := GCanvasClass;
end;

{ ---------------------------------------------------------------------------------------------- }
{ codecs }

function CodecIndex(const AFormatName: string): Integer;
var
  i: Integer;
begin
  for i := 0 to High(GCodecs) do
    if SameText(GCodecs[i].FormatName, AFormatName) then Exit(i);
  Result := -1;
end;

procedure TyRegisterBitmapCodec(ACodec: TTyBitmapCodecClass);
var
  k: Integer;
begin
  if ACodec = nil then Exit;
  k := CodecIndex(ACodec.FormatName);
  if k < 0 then
  begin
    k := Length(GCodecs);
    SetLength(GCodecs, k + 1);
  end;
  GCodecs[k] := ACodec;
end;

procedure TyUnregisterBitmapCodec(ACodec: TTyBitmapCodecClass);
var
  i, k: Integer;
begin
  k := -1;
  for i := 0 to High(GCodecs) do
    if GCodecs[i] = ACodec then k := i;
  if k < 0 then Exit;
  for i := k to High(GCodecs) - 1 do GCodecs[i] := GCodecs[i + 1];
  SetLength(GCodecs, Length(GCodecs) - 1);
end;

function TyBitmapCodecFor(const AFormatName: string): TTyBitmapCodecClass;
var
  k: Integer;
begin
  k := CodecIndex(AFormatName);
  if k < 0 then Result := nil else Result := GCodecs[k];
end;

type
  { BMP: read by Image32 (every BMP variant it knows), written as 32-bit BI_RGB, bottom-up,
    because Image32's own writer drops alpha it cannot read back (it writes 24 bits when every
    alpha is 128 or more, and its reader takes a BI_BITFIELDS 32-bit file as opaque). Image32's
    reader takes a 32-bit file whose alphas are all 0 as opaque, as most readers do. }
  TTyBmpCodec = class(TTyBitmapCodec)
  public
    class function FormatName: string; override;
    class function Recognizes(AStream: TStream): Boolean; override;
    class procedure LoadFromStream(AStream: TStream; ABitmap: TTyBitmap); override;
    class procedure SaveToStream(ABitmap: TTyBitmap; AStream: TStream); override;
  end;

class function TTyBmpCodec.FormatName: string;
begin
  Result := 'bmp';
end;

class function TTyBmpCodec.Recognizes(AStream: TStream): Boolean;
begin
  Result := TImageFormat_BMP.IsValidImageStream(AStream);
end;

class procedure TTyBmpCodec.LoadFromStream(AStream: TStream; ABitmap: TTyBitmap);
var
  fmt: TImageFormat_BMP;
  ok: Boolean;
begin
  fmt := TImageFormat_BMP.Create;
  try
    ok := fmt.LoadFromStream(AStream, ABitmap.FImage);
  finally
    fmt.Free;
  end;
  if not ok then raise ETyBitmapCodec.Create('TTyBitmap: the BMP data could not be read');
  ABitmap.NoClip;
end;

class procedure TTyBmpCodec.SaveToStream(ABitmap: TTyBitmap; AStream: TStream);
type
  TFileHeader = packed record
    bfType: Word;
    bfSize: Cardinal;
    bfReserved1, bfReserved2: Word;
    bfOffBits: Cardinal;
  end;
  TInfoHeader = packed record
    biSize: Cardinal;
    biWidth, biHeight: Integer;
    biPlanes, biBitCount: Word;
    biCompression, biSizeImage: Cardinal;
    biXPelsPerMeter, biYPelsPerMeter: Integer;
    biClrUsed, biClrImportant: Cardinal;
  end;
var
  fh: TFileHeader;
  ih: TInfoHeader;
  y, rowBytes: Integer;
begin
  rowBytes := ABitmap.Width * 4;
  FillChar(fh, SizeOf(fh), 0);
  FillChar(ih, SizeOf(ih), 0);
  fh.bfType := $4D42;
  fh.bfOffBits := SizeOf(fh) + SizeOf(ih);
  fh.bfSize := fh.bfOffBits + Cardinal(rowBytes) * Cardinal(ABitmap.Height);
  ih.biSize := SizeOf(ih);
  ih.biWidth := ABitmap.Width;
  ih.biHeight := ABitmap.Height;
  ih.biPlanes := 1;
  ih.biBitCount := 32;
  ih.biCompression := 0;
  ih.biSizeImage := Cardinal(rowBytes) * Cardinal(ABitmap.Height);
  ih.biXPelsPerMeter := 3780;
  ih.biYPelsPerMeter := 3780;
  AStream.WriteBuffer(fh, SizeOf(fh));
  AStream.WriteBuffer(ih, SizeOf(ih));
  for y := ABitmap.Height - 1 downto 0 do
    AStream.WriteBuffer(ABitmap.ScanLine[y]^, rowBytes);
end;

{ ---------------------------------------------------------------------------------------------- }
{ TTyBitmap }

constructor TTyBitmap.Create;
begin
  inherited Create;
  FImage := TImage32.Create(0, 0);
  NoClip;
end;

constructor TTyBitmap.Create(AWidth, AHeight: Integer);
begin
  Create;
  SetSize(AWidth, AHeight);
end;

constructor TTyBitmap.Create(AWidth, AHeight: Integer; const AColor: TTyPixel);
begin
  Create;
  SetSize(AWidth, AHeight);
  Fill(AColor);
end;

constructor TTyBitmap.Create(AStream: TStream);
begin
  Create;
  LoadFromStream(AStream);
end;

constructor TTyBitmap.Create(const AFileName: string);
begin
  Create;
  LoadFromFile(AFileName);
end;

destructor TTyBitmap.Destroy;
begin
  FreeAndNil(FCanvas2D);
  FreeAndNil(FImage);
  inherited Destroy;
end;

function TTyBitmap.GetWidth: Integer;
begin
  Result := FImage.Width;
end;

function TTyBitmap.GetHeight: Integer;
begin
  Result := FImage.Height;
end;

function TTyBitmap.Row(AY: Integer): PTyPixel;
begin
  Result := PTyPixel(FImage.PixelBase) + NativeInt(AY) * FImage.Width;
end;

procedure TTyBitmap.SetSize(AWidth, AHeight: Integer);
begin
  if AWidth < 0 then AWidth := 0;
  if AHeight < 0 then AHeight := 0;
  if (AWidth = Width) and (AHeight = Height) then Exit;
  FImage.SetSize(AWidth, AHeight);
  NoClip;
end;

procedure TTyBitmap.NoClip;
begin
  FClipRect := Rect(0, 0, Width, Height);
end;

procedure TTyBitmap.SetClipRect(const AValue: TRect);
begin
  if not IntersectRect(FClipRect, AValue, Rect(0, 0, Width, Height)) then
    FClipRect := Rect(0, 0, 0, 0);
end;

function TTyBitmap.GetScanLine(AY: Integer): PTyPixel;
begin
  if (AY < 0) or (AY >= Height) then raise ERangeError.Create('Scanline: out of bounds');
  Result := Row(AY);
end;

function TTyBitmap.GetCanvas2D: TTyBitmapCanvas2D;
begin
  if FCanvas2D = nil then
  begin
    if GCanvasClass = nil then
      raise ETyBitmap.Create('TTyBitmap.Canvas2D: no canvas class is registered '
        + '(link tyControls.Raster.Image32)');
    FCanvas2D := GCanvasClass.Create(Self);
  end;
  Result := FCanvas2D;
end;

function TTyBitmap.GetPixel(AX, AY: Integer): TTyPixel;
begin
  if (AX < 0) or (AY < 0) or (AX >= Width) or (AY >= Height) then Result := TyPixelTransparent
  else Result := (Row(AY) + AX)^;
end;

procedure TTyBitmap.SetPixel(AX, AY: Integer; const AColor: TTyPixel);
begin
  if (AX < FClipRect.Left) or (AY < FClipRect.Top) or (AX >= FClipRect.Right)
    or (AY >= FClipRect.Bottom) then Exit;
  (Row(AY) + AX)^ := AColor;
end;

procedure TTyBitmap.Fill(const AColor: TTyPixel);
var
  p: PTyPixel;
  i: NativeInt;
begin
  if (Width = 0) or (Height = 0) then Exit;
  p := Row(0);
  for i := 0 to NativeInt(Width) * Height - 1 do
  begin
    p^ := AColor;
    Inc(p);
  end;
end;

procedure TTyBitmap.FillRect(ALeft, ATop, ARight, ABottom: Integer; const AColor: TTyPixel;
  AMode: TTyDrawMode);
var
  r: TRect;
  x, y: Integer;
  p: PTyPixel;
  ec: TTyExpandedPixel;
  t: Integer;
begin
  { CheckClippedRectBounds: the corners in order, then inside ClipRect }
  if ALeft > ARight then begin t := ALeft; ALeft := ARight; ARight := t; end;
  if ATop > ABottom then begin t := ATop; ATop := ABottom; ABottom := t; end;
  if not IntersectRect(r, Rect(ALeft, ATop, ARight, ABottom), FClipRect) then Exit;
  case AMode of
    tydmSet:
      for y := r.Top to r.Bottom - 1 do
      begin
        p := Row(y) + r.Left;
        for x := r.Left to r.Right - 1 do
        begin
          p^ := AColor;
          Inc(p);
        end;
      end;
    tydmLinearBlend:
      begin
        { BGRASolidBrushLinearDrawPixels at full alpha }
        if AColor.alpha = 0 then Exit;
        for y := r.Top to r.Bottom - 1 do
        begin
          p := Row(y) + r.Left;
          for x := r.Left to r.Right - 1 do
          begin
            TyFastBlendPixel(p, AColor);
            Inc(p);
          end;
        end;
      end;
  else
    begin
      { BGRASolidBrushDrawPixels at full alpha: FastRoundDiv257(alpha * 257 * 65535 shr 16)
        is the colour's own alpha }
      if AColor.alpha = 0 then Exit;
      ec := TyGammaExpansion(AColor);
      t := TyFastRoundDiv257((Cardinal(ec.alpha) * 65535) shr 16);
      for y := r.Top to r.Bottom - 1 do
      begin
        p := Row(y) + r.Left;
        for x := r.Left to r.Right - 1 do
        begin
          if t = 255 then p^ := AColor
          else TyDrawExpandedPixel(p, ec, Byte(t));
          Inc(p);
        end;
      end;
    end;
  end;
end;

procedure TTyBitmap.FillRect(const ARect: TRect; const AColor: TTyPixel; AMode: TTyDrawMode);
begin
  FillRect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom, AColor, AMode);
end;

{ ASourceRect of ASource (inside it) at (AX, AY), inside ClipRect }
procedure TTyBitmap.PutRect(AX, AY: Integer; ASource: TTyBitmap; const ASourceRect: TRect;
  AMode: TTyDrawMode; AOpacity: Byte);
var
  r: TRect;
  x, y: Integer;
  s, d: PTyPixel;
  copy: TTyBitmap;
  src: TTyBitmap;
begin
  if not IntersectRect(r, Rect(AX, AY, AX + ASourceRect.Right - ASourceRect.Left,
    AY + ASourceRect.Bottom - ASourceRect.Top), FClipRect) then Exit;
  src := ASource;
  copy := nil;
  if ASource = Self then
  begin
    copy := TTyBitmap.Create(Width, Height);
    Move(Row(0)^, copy.Row(0)^, NativeInt(Width) * Height * SizeOf(TTyPixel));
    src := copy;
  end;
  try
    for y := r.Top to r.Bottom - 1 do
    begin
      s := src.Row(ASourceRect.Top + y - AY) + (ASourceRect.Left + r.Left - AX);
      d := Row(y) + r.Left;
      if (AMode = tydmSet) and (AOpacity = 255) then
        Move(s^, d^, (r.Right - r.Left) * SizeOf(TTyPixel))
      else
        for x := r.Left to r.Right - 1 do
        begin
          PutOnePixel(d, s^, AMode, AOpacity);
          Inc(s);
          Inc(d);
        end;
    end;
  finally
    copy.Free;
  end;
end;

procedure TTyBitmap.PutImage(AX, AY: Integer; ASource: TTyBitmap; AMode: TTyDrawMode;
  AOpacity: Byte);
begin
  if (ASource = nil) or (AOpacity = 0) then Exit;
  if (ASource.Width = 0) or (ASource.Height = 0) then Exit;
  PutRect(AX, AY, ASource, Rect(0, 0, ASource.Width, ASource.Height), AMode, AOpacity);
end;

{ BGRA's TBGRACustomBitmap.PutImagePart: the source repeated from (SourceRect.Left mod width,
  SourceRect.Top mod height), drawn through a ClipRect narrowed to the destination }
procedure TTyBitmap.PutImagePart(AX, AY: Integer; ASource: TTyBitmap; const ASourceRect: TRect;
  AMode: TTyDrawMode; AOpacity: Byte);
var
  w, h, sourcex, sourcey, nx, ny, xb, yb, destx, desty: Integer;
  oldClip, newClip: TRect;

  function PositiveMod(AValue, AModulo: Integer): Integer;
  begin
    Result := AValue mod AModulo;
    if Result < 0 then Inc(Result, AModulo);
  end;

begin
  if (ASource = nil) or (AOpacity = 0) then Exit;
  w := ASourceRect.Right - ASourceRect.Left;
  h := ASourceRect.Bottom - ASourceRect.Top;
  if (w <= 0) or (h <= 0) or (ASource.Width = 0) or (ASource.Height = 0) then Exit;
  sourcex := PositiveMod(ASourceRect.Left, ASource.Width);
  sourcey := PositiveMod(ASourceRect.Top, ASource.Height);
  nx := (sourcex + w + ASource.Width - 1) div ASource.Width;
  ny := (sourcey + h + ASource.Height - 1) div ASource.Height;
  oldClip := FClipRect;
  if not IntersectRect(newClip, Rect(AX, AY, AX + w, AY + h), oldClip) then Exit;
  FClipRect := newClip;
  try
    desty := AY - sourcey;
    for yb := 0 to ny - 1 do
    begin
      destx := AX - sourcex;
      for xb := 0 to nx - 1 do
      begin
        PutImage(destx, desty, ASource, AMode, AOpacity);
        Inc(destx, ASource.Width);
      end;
      Inc(desty, ASource.Height);
    end;
  finally
    FClipRect := oldClip;
  end;
end;

{ BGRAResample.StretchPutImage (bgraresample.pas 158-445): each destination pixel takes the
  source pixel under it, mixed with its neighbour half and half (or a quarter, three quarters)
  where the scale is close to 1 or the pixel lies on a step, alpha-weighted }
procedure TTyBitmap.StretchPutImage(const ARect: TRect; ASource: TTyBitmap; AMode: TTyDrawMode;
  AOpacity: Byte);
type
  TTransitionState = (tsNone, tsPlain, tsLeft, tsMiddle, tsRight);
var
  NewWidth, NewHeight, OffsetX, OffsetY: Integer;
  x_src, y_src, y_src2, prev_y_src, prev_y_src2: Integer;
  inc_x_src, mod_x_src, acc_x_src, inc_y_src, mod_y_src, acc_y_src,
  acc_x_src2, acc_y_src2: Integer;
  x_dest, y_dest: Integer;
  PDest, PSrc1, PSrc2: PTyPixel;
  vertColors: array[1..2] of TTyPixel;
  DeltaSrcX: Integer;
  targetRect: TRect;
  tempData: array of TTyPixel;
  useTemp: Boolean;
  prevHorizTransition, horizTransition, prevVertTransition, vertTransition: TTransitionState;
  horizSlightlyDifferent, vertSlightlyDifferent: Boolean;
  src: TTyBitmap;

  procedure LinearMix(PSrc: PTyPixel; DeltaSrc: Integer; AccSrcQuarter: Boolean;
    PDst: PTyPixel; slightlyDifferent: Boolean; var transition: TTransitionState);
  var
    asum, a1, a2: Integer;
    newTransition: TTransitionState;
    q: PTyPixel;
  begin
    if DeltaSrc = 0 then
    begin
      PDst^ := PSrc^;
      transition := tsPlain;
      Exit;
    end;
    q := PSrc + DeltaSrc;
    if slightlyDifferent then
    begin
      if AccSrcQuarter then newTransition := tsRight else newTransition := tsLeft;
    end
    else
      newTransition := tsMiddle;
    if (newTransition = tsMiddle) or ((newTransition = tsRight) and (transition = tsLeft))
      or ((newTransition = tsLeft) and (transition = tsRight)) then
    begin
      transition := tsMiddle;
      asum := PSrc^.alpha + q^.alpha;
      if asum = 0 then PDst^ := TyPixelTransparent
      else if asum = 510 then
      begin
        PDst^.alpha := 255;
        PDst^.red := (PSrc^.red + q^.red + 1) shr 1;
        PDst^.green := (PSrc^.green + q^.green + 1) shr 1;
        PDst^.blue := (PSrc^.blue + q^.blue + 1) shr 1;
      end
      else
      begin
        PDst^.alpha := asum shr 1;
        a1 := PSrc^.alpha;
        a2 := q^.alpha;
        PDst^.red := (PSrc^.red * a1 + q^.red * a2 + (asum shr 1)) div asum;
        PDst^.green := (PSrc^.green * a1 + q^.green * a2 + (asum shr 1)) div asum;
        PDst^.blue := (PSrc^.blue * a1 + q^.blue * a2 + (asum shr 1)) div asum;
      end;
    end
    else if newTransition = tsRight then
    begin
      transition := tsRight;
      asum := PSrc^.alpha + q^.alpha * 3;
      if asum = 0 then PDst^ := TyPixelTransparent
      else if asum = 1020 then
      begin
        PDst^.alpha := 255;
        PDst^.red := (PSrc^.red + q^.red * 3 + 2) shr 2;
        PDst^.green := (PSrc^.green + q^.green * 3 + 2) shr 2;
        PDst^.blue := (PSrc^.blue + q^.blue * 3 + 2) shr 2;
      end
      else
      begin
        PDst^.alpha := asum shr 2;
        a1 := PSrc^.alpha;
        a2 := q^.alpha;
        PDst^.red := (PSrc^.red * a1 + q^.red * a2 * 3 + (asum shr 1)) div asum;
        PDst^.green := (PSrc^.green * a1 + q^.green * a2 * 3 + (asum shr 1)) div asum;
        PDst^.blue := (PSrc^.blue * a1 + q^.blue * a2 * 3 + (asum shr 1)) div asum;
      end;
    end
    else
    begin
      transition := tsLeft;
      asum := PSrc^.alpha * 3 + q^.alpha;
      if asum = 0 then PDst^ := TyPixelTransparent
      else if asum = 1020 then
      begin
        PDst^.alpha := 255;
        PDst^.red := (PSrc^.red * 3 + q^.red + 2) shr 2;
        PDst^.green := (PSrc^.green * 3 + q^.green + 2) shr 2;
        PDst^.blue := (PSrc^.blue * 3 + q^.blue + 2) shr 2;
      end
      else
      begin
        PDst^.alpha := asum shr 2;
        a1 := PSrc^.alpha;
        a2 := q^.alpha;
        PDst^.red := (PSrc^.red * a1 * 3 + q^.red * a2 + (asum shr 1)) div asum;
        PDst^.green := (PSrc^.green * a1 * 3 + q^.green * a2 + (asum shr 1)) div asum;
        PDst^.blue := (PSrc^.blue * a1 * 3 + q^.blue * a2 + (asum shr 1)) div asum;
      end;
    end;
  end;

  procedure PutRow(ADst: PTyPixel);
  var
    k: Integer;
    s: PTyPixel;
  begin
    s := @tempData[0];
    for k := 0 to targetRect.Right - targetRect.Left - 1 do
    begin
      PutOnePixel(ADst, s^, AMode, AOpacity);
      Inc(ADst);
      Inc(s);
    end;
  end;

begin
  if (ASource = nil) or (AOpacity = 0) then Exit;
  NewWidth := ARect.Right - ARect.Left;
  NewHeight := ARect.Bottom - ARect.Top;
  if (NewWidth = ASource.Width) and (NewHeight = ASource.Height) then
  begin
    PutImage(ARect.Left, ARect.Top, ASource, AMode, AOpacity);
    Exit;
  end;
  if (NewWidth <= 0) or (NewHeight <= 0) or (ASource.Width <= 0) or (ASource.Height <= 0) then
    Exit;
  OffsetX := ARect.Left;
  OffsetY := ARect.Top;
  targetRect := Rect(0, 0, NewWidth, NewHeight);
  if OffsetX < FClipRect.Left then targetRect.Left := FClipRect.Left - OffsetX;
  if OffsetY < FClipRect.Top then targetRect.Top := FClipRect.Top - OffsetY;
  if OffsetX + NewWidth > FClipRect.Right then targetRect.Right := FClipRect.Right - OffsetX;
  if OffsetY + NewHeight > FClipRect.Bottom then targetRect.Bottom := FClipRect.Bottom - OffsetY;
  if (targetRect.Right <= targetRect.Left) or (targetRect.Bottom <= targetRect.Top) then Exit;

  src := ASource;
  if ASource = Self then
  begin
    src := TTyBitmap.Create(Width, Height);
    Move(Row(0)^, src.Row(0)^, NativeInt(Width) * Height * SizeOf(TTyPixel));
  end;
  try
    useTemp := (AMode <> tydmSet) or (AOpacity <> 255);
    if useTemp then SetLength(tempData, targetRect.Right - targetRect.Left);

    inc_x_src := src.Width div NewWidth;
    mod_x_src := src.Width mod NewWidth;
    inc_y_src := src.Height div NewHeight;
    mod_y_src := src.Height mod NewHeight;

    prev_y_src := -1;
    prev_y_src2 := -1;

    acc_y_src := targetRect.Top * mod_y_src;
    y_src := targetRect.Top * inc_y_src + (acc_y_src div NewHeight);
    acc_y_src := acc_y_src mod NewHeight;

    y_src := y_src + (src.Height div 4) div NewHeight;
    acc_y_src := acc_y_src + (src.Height div 4) mod NewHeight;

    y_src2 := y_src + (src.Height div 2) div NewHeight;
    acc_y_src2 := acc_y_src + (src.Height div 2) mod NewHeight;
    if acc_y_src2 > NewHeight then
    begin
      Dec(acc_y_src2, NewHeight);
      Inc(y_src2);
    end;
    horizSlightlyDifferent := (NewWidth > src.Width * 2 div 3) and (NewWidth < src.Width * 4 div 3);
    prevVertTransition := tsNone;
    vertSlightlyDifferent := (NewHeight > src.Height * 2 div 3) and (NewHeight < src.Height * 4 div 3);
    for y_dest := targetRect.Top to targetRect.Bottom - 1 do
    begin
      if (y_src = prev_y_src) and (y_src2 = prev_y_src2) and not vertSlightlyDifferent then
      begin
        if not useTemp then
          Move((Row(y_dest - 1 + OffsetY) + OffsetX + targetRect.Left)^,
            (Row(y_dest + OffsetY) + OffsetX + targetRect.Left)^,
            (targetRect.Right - targetRect.Left) * SizeOf(TTyPixel))
        else
          PutRow(Row(y_dest + OffsetY) + OffsetX + targetRect.Left);
      end
      else
      begin
        if not useTemp then PDest := Row(y_dest + OffsetY) + OffsetX + targetRect.Left
        else PDest := @tempData[0];
        PSrc1 := src.Row(y_src);

        acc_x_src := targetRect.Left * mod_x_src;
        x_src := targetRect.Left * inc_x_src + (acc_x_src div NewWidth);
        acc_x_src := acc_x_src mod NewWidth;

        x_src := x_src + (src.Width div 4) div NewWidth;
        acc_x_src := acc_x_src + (src.Width div 4) mod NewWidth;

        DeltaSrcX := (src.Width div 2) div NewWidth;
        acc_x_src2 := acc_x_src + (src.Width div 2) mod NewWidth;
        if acc_x_src2 > NewWidth then
        begin
          Dec(acc_x_src2, NewWidth);
          Inc(DeltaSrcX);
        end;
        Inc(PSrc1, x_src);
        prevHorizTransition := tsNone;

        if y_src2 = y_src then
        begin
          horizTransition := prevHorizTransition;
          for x_dest := targetRect.Left to targetRect.Right - 1 do
          begin
            LinearMix(PSrc1, DeltaSrcX, acc_x_src2 >= NewWidth shr 2, PDest,
              horizSlightlyDifferent, horizTransition);
            Inc(PSrc1, inc_x_src);
            Inc(acc_x_src, mod_x_src);
            if acc_x_src >= NewWidth then
            begin
              Dec(acc_x_src, NewWidth);
              Inc(PSrc1);
              Dec(DeltaSrcX);
            end;
            Inc(acc_x_src2, mod_x_src);
            if acc_x_src2 >= NewWidth then
            begin
              Dec(acc_x_src2, NewWidth);
              Inc(DeltaSrcX);
            end;
            Inc(PDest);
          end;
          prevVertTransition := tsPlain;
        end
        else
        begin
          PSrc2 := src.Row(y_src2) + x_src;
          for x_dest := targetRect.Left to targetRect.Right - 1 do
          begin
            horizTransition := prevHorizTransition;
            LinearMix(PSrc1, DeltaSrcX, acc_x_src2 >= NewWidth shr 2, @vertColors[1],
              horizSlightlyDifferent, horizTransition);
            horizTransition := prevHorizTransition;
            LinearMix(PSrc2, DeltaSrcX, acc_x_src2 >= NewWidth shr 2, @vertColors[2],
              horizSlightlyDifferent, horizTransition);
            prevHorizTransition := horizTransition;
            vertTransition := prevVertTransition;
            LinearMix(@vertColors[1], 1, acc_y_src2 >= NewHeight shr 2, PDest,
              vertSlightlyDifferent, vertTransition);
            Inc(PSrc1, inc_x_src);
            Inc(PSrc2, inc_x_src);
            Inc(acc_x_src, mod_x_src);
            if acc_x_src >= NewWidth then
            begin
              Dec(acc_x_src, NewWidth);
              Inc(PSrc1);
              Inc(PSrc2);
              Dec(DeltaSrcX);
            end;
            Inc(acc_x_src2, mod_x_src);
            if acc_x_src2 >= NewWidth then
            begin
              Dec(acc_x_src2, NewWidth);
              Inc(DeltaSrcX);
            end;
            Inc(PDest);
          end;
          prevVertTransition := vertTransition;
        end;

        if useTemp then
          PutRow(Row(y_dest + OffsetY) + OffsetX + targetRect.Left);
      end;

      prev_y_src := y_src;
      prev_y_src2 := y_src2;

      Inc(y_src, inc_y_src);
      Inc(acc_y_src, mod_y_src);
      if acc_y_src >= NewHeight then
      begin
        Dec(acc_y_src, NewHeight);
        Inc(y_src);
      end;

      Inc(y_src2, inc_y_src);
      Inc(acc_y_src2, mod_y_src);
      if acc_y_src2 >= NewHeight then
      begin
        Dec(acc_y_src2, NewHeight);
        Inc(y_src2);
      end;
    end;
  finally
    if src <> ASource then src.Free;
  end;
end;

{ ApplyGlobalOpacity = EraseRect(ClipRect, 255 - AAlpha): BGRAEraseBrush, then
  BGRASolidBrushErasePixels at full alpha and ErasePixelInline }
procedure TTyBitmap.ApplyGlobalOpacity(AAlpha: Byte);
var
  e, eraseAlpha: Cardinal;
  x, y: Integer;
  p: PTyPixel;
  na: Byte;
begin
  e := 255 - AAlpha;
  if e = 0 then Exit;
  if e * 257 >= $FF7F then
  begin
    FillRect(FClipRect, TyPixelTransparent, tydmSet);
    Exit;
  end;
  e := TyFastRoundDiv257(e * 257);
  if e = 0 then Exit;
  eraseAlpha := (e * 65535) shr 16;
  for y := FClipRect.Top to FClipRect.Bottom - 1 do
  begin
    p := Row(y) + FClipRect.Left;
    for x := FClipRect.Left to FClipRect.Right - 1 do
    begin
      na := TyApplyOpacity(p^.alpha, Byte(255 - eraseAlpha));
      if na = 0 then p^ := TyPixelTransparent
      else p^.alpha := na;
      Inc(p);
    end;
  end;
end;

procedure TTyBitmap.InvalidateBitmap;
begin
end;

procedure TTyBitmap.LoadFromBitmapIfNeeded;
begin
end;

procedure TTyBitmap.LoadFromStream(AStream: TStream);
var
  i: Integer;
begin
  for i := 0 to High(GCodecs) do
    if GCodecs[i].Recognizes(AStream) then
    begin
      GCodecs[i].LoadFromStream(AStream, Self);
      NoClip;
      Exit;
    end;
  raise ETyBitmapCodec.Create('TTyBitmap: no registered codec recognises this image '
    + '(registered: ' + IntToStr(Length(GCodecs)) + '; PNG and JPEG come from the framework '
    + 'packages, TyRegisterBitmapCodec)');
end;

procedure TTyBitmap.LoadFromFile(const AFileName: string);
var
  fs: TFileStream;
begin
  fs := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    LoadFromStream(fs);
  finally
    fs.Free;
  end;
end;

procedure TTyBitmap.SaveToStreamAs(AStream: TStream; const AFormatName: string);
var
  c: TTyBitmapCodecClass;
begin
  c := TyBitmapCodecFor(AFormatName);
  if c = nil then
    raise ETyBitmapCodec.Create('TTyBitmap: no codec for the format "' + AFormatName
      + '" is registered (TyRegisterBitmapCodec)');
  c.SaveToStream(Self, AStream);
end;

procedure TTyBitmap.SaveToStreamAsPng(AStream: TStream);
begin
  SaveToStreamAs(AStream, 'png');
end;

initialization
  BuildGammaTables;
  TyRegisterBitmapCodec(TTyBmpCodec);

end.
