unit tyControls.Painter;

{ THE PAINTER, FOR DELPHI: TyControls' TTyPainter (591575de, source/tyControls.Painter.pas, "the
  original" below) with the members the chart and the core copy's controller use, under the same
  names, parameter order and defaults, drawing with what this folder holds instead of BGRABitmap
  and the LCL:

    shapes       tyControls.Raster: the canvas the original reaches through BGRA's Canvas2D (paths,
                 fills, strokes, clips, the state stack, shadows, blend modes). Its first
                 implementation, tyControls.Raster.Image32, is linked in by this unit.
    text         tyControls.TextSource (measure a run, draw a run as coverage),
                 tyControls.PainterText (wrapping, the ellipsis, the measurement memo) and
                 tyControls.PainterBidi (a right-to-left caption's runs, as BGRA's TBidiTextLayout
                 lays them out). A program links its platform's text source
                 (tyControls.TextSource.Gdi on Windows), or a framework package does; with none,
                 text measures 0 and draws nothing.
    the bitmap   tyControls.Bitmap's TTyBitmap, the subset of TBGRABitmap the chart uses.

  Each routine names the lines of the original it follows.

  CANVASES. The original paints on an LCL TCanvas, or with none on a bitmap. Here the canvas
  parameters are TObject. nil works as nil does in the original (the chart passes nil wherever it
  paints on its own bitmaps). A framework's canvas (VCL's or FMX's TCanvas) needs the framework's
  package, which registers a TTyCanvasTarget for it with TyRegisterCanvasTarget -- THE HOOK this
  unit leaves for phase 3. A canvas no registered target accepts raises EInvalidOperation.

  WHAT IS SIMPLER THAN THE ORIGINAL, AND WHY.
    * StrokePathKept strokes as StrokePath: what it adds in the original is a replay of BGRA's
      brush calls (the same pixels, faster). StrokePathByDistance draws the original's band by
      distance (the raster's StrokeByDistance) but keeps no bands to replay (speed only).
    * TyPinBgraRandom and TyUnpinBgraRandom do nothing: the raster's filler takes BGRA's pivots from
      the pinned sequence every time (see tyControls.Raster.Image32).
    * No clip-mask pool, no text ground read from the canvas (PrepareTextGround): they buy speed,
      or read a real canvas, and the pixels are the same without them.
    * The chrome (FillBackground, StrokeBorder, DropShadow) is drawn by a raster of its own over the
      bitmap, as BGRA's shape routines ignore the canvas' state: BGRA's round rectangles as finely
      flattened polygons, blended as BGRA blends them (gamma-aware), and BGRA's fast radial blur
      (rbFast) ported for the shadow; the cascade of four box blurs BGRA takes for a radius of 10
      and more is a cascade of plain box blurs here.
    * An image a fill names (tfkImage, tfkNineSlice) loads through TTyBitmap's codecs (BMP until a
      framework package registers more) and is resampled by StretchPutImage.
  The blend mode is process-wide and not part of the saved state, as in the original.

  CREDIT. What is named as BGRABitmap's (the SVG path grammar and SvgArcTo, the round rectangles,
  the fast blur, the fine resampler, the path bounds) is translated from BGRABitmap 11.6.6 (by
  Johann Elsass, "circular", and contributors; LGPL-3.0 with the linking exception, kept by
  this translation; see THIRD-PARTY-NOTICES.md). }

{$EXCESSPRECISION OFF}
{$POINTERMATH ON}

interface

uses
  System.SysUtils, System.Types, System.Classes, System.UITypes,
  tyControls.Types, tyControls.Bitmap, tyControls.Raster, tyControls.TextSource,
  tyControls.PainterText;

type
  { 61-63: the winding rule, the caps and the joins of the vector path API }
  TTyFillRule = (tfrNonZero, tfrEvenOdd);
  TTyLineCap = (tlcButt, tlcRound, tlcSquare);
  TTyLineJoin = (tljMiter, tljRound, tljBevel);

  { 67: a path vertex, device px }
  TTyVecPoint = record
    X, Y: Double;
  end;

  { 71: dash on/off lengths in logical px }
  TTyDashPattern = array of Double;

  { 73-76: how many device pixels one unit of a canvas covers }
  TTyCanvasScale = record
    Scale: Integer;        // device pixels per canvas unit, 1..4
    DeviceUnits: Boolean;  // the canvas's own coordinates are device pixels (an S-times cache)
  end;

  { THE HOOK A FRAMEWORK PACKAGE FILLS (phase 3: the VCL and FMX packages). A framework's canvas
    reaches the painter as a TObject. The painter asks the registered targets, the last registered
    first, whether one Accepts it; that one then answers how many device pixels a unit of the canvas
    covers (TyCanvasDeviceScale's answer: TyControls asks the LCL control the canvas belongs to)
    and lays a bitmap on it, 1:1 with its top-left at a point or stretched into a rect (what
    TBGRABitmap.Draw does on an LCL canvas; AOpaque is its Opaque). }
  TTyCanvasTarget = class
  public
    class function Accepts(ACanvas: TObject): Boolean; virtual; abstract;
    class function DeviceScale(ACanvas: TObject): TTyCanvasScale; virtual; abstract;
    class procedure Draw(ACanvas: TObject; ABitmap: TTyBitmap; AX, AY: Integer;
      AOpaque: Boolean); overload; virtual; abstract;
    class procedure Draw(ACanvas: TObject; ABitmap: TTyBitmap; const ARect: TRect;
      AOpaque: Boolean); overload; virtual; abstract;
  end;
  TTyCanvasTargetClass = class of TTyCanvasTarget;

  TTyPainter = class
  private
    FBmp: TTyBitmap;
    FRaster: TTyRaster;          // FBmp's Canvas2D
    FCanvas: TObject;
    FTarget: TTyCanvasTargetClass;
    FRect: TRect;
    FPPI: Integer;
    FOwnsBmp: Boolean;
    FRightToLeft: Boolean;
    { 98-122: the dash in LOGICAL px and its phase, each with its own save/restore stack }
    FVecDash: TTyDashPattern;
    FVecDashStack: array of TTyDashPattern;
    FVecDashOffset: Double;
    FVecDashOffsetStack: array of Double;
    { 123-129: the path holds something since BeginPath (a circle then starts a sub-path) }
    FPathOpen: Boolean;
    FFastStrokes: Boolean;
    { 130-141: the device scale, the PPIs, the raster scope's depth }
    FScale: Integer;
    FDeviceUnits: Boolean;
    FLayoutPPI: Integer;
    FRasterDepth: Integer;
    { 142-146: a caller's surface at S > 1 keeps its canvas transforms, put back at EndPaint }
    FKeptC2D: Boolean;
    FKeptMatrix, FKeptStrokeMatrix: TTyRasterMatrix;
    function GetRasterPPI: Integer;
    procedure StartFrame(ACanvas: TObject; const ARect: TRect; APPI: Integer;
      const AScale: TTyCanvasScale; ARightToLeft: Boolean);
    procedure PresetCanvas2D;
    procedure BlitScaled(ABmp: TTyBitmap; AOpaque: Boolean);
    function RasterEnter: Boolean;
    procedure RasterLeave;
    procedure ApplyBlend;
    procedure StrokeWith(const APaint: TTyRasterPaint; AWidth: Double);
    procedure FillBackgroundAt(const ARect: TRect; const AFill: TTyFill;
      const ACorners: TTyCorners; ABehindBorder: Boolean);
    procedure StrokeBorderAt(const ARect: TRect; const ACorners: TTyCorners;
      AWidthLogical: Integer; AColor: TTyColor);
    procedure DropShadowAt(const ARect: TRect; ARadiusLogical: Integer; AColor: TTyColor;
      ABlurLogical: Integer; const AOffsetLogical: TPoint);
    procedure NineSliceAt(const ARect: TRect; const AImagePath: string; const AInsets: TRect;
      ATile: Boolean);
    procedure DrawImageFillAt(const ARect: TRect; const AImagePath: string;
      AMode: TTyImageMode; ABlurLogical: Integer);
    procedure BlitRegion(ASrc: TTyBitmap; const ASrcR, ADstR: TRect; ATile: Boolean);
    procedure DrawTextAt(const ARect: TRect; const AText, AFontName: string;
      AFontSizeLogical, AWeight: Integer; AColor: TTyColor; AHAlign: TAlignment;
      AVAlign: TTextLayout; AEllipsis: Boolean; AMnemonicPos: Integer; ASmallCrisp: Boolean;
      AMultiLine: Boolean; ALineHeightLogical: Integer);
    procedure DrawTextLine(const ARect: TRect; const AText, AFontName: string;
      AFontSizeLogical, AWeight: Integer; AColor: TTyColor; AHAlign: TAlignment;
      AVAlign: TTextLayout; AEllipsis: Boolean; AMnemonicPos: Integer; ASmallCrisp: Boolean);
    procedure DrawTextLineBidi(const ARect: TRect; const AText: string; const AFont: TTyTextFont;
      AColor: TTyColor; AHAlign: TAlignment; AVAlign: TTextLayout; AMnemonicPos: Integer);
    function LineBoxHeight(const AFontName: string; AFontSizeLogical, AWeight,
      ALineHeightLogical: Integer): Integer;
  public
    { 213-214: the whole frame dimmed at EndPaint; toward OpacityBase when that has alpha }
    Opacity: Single;
    OpacityBase: TTyColor;
    { 420, 3072-3076 }
    constructor Create;
    { 7997-8001 }
    destructor Destroy; override;
    { 234-246, 3078-3168: a frame on a new transparent layer ARect times the device scale; on a
      caller's bitmap (neither cleared nor freed); at a device scale the caller knows }
    procedure BeginPaint(ACanvas: TObject; const ARect: TRect; APPI: Integer;
      ARightToLeft: Boolean = False);
    procedure BeginPaintOn(ACanvas: TObject; const ARect: TRect; APPI: Integer;
      ABmp: TTyBitmap; ARightToLeft: Boolean = False);
    procedure BeginPaintOnScaled(ACanvas: TObject; const ARect: TRect; APPI: Integer;
      ABmp: TTyBitmap; const AScale: TTyCanvasScale; ARightToLeft: Boolean = False);
    procedure BeginPaintScaled(ACanvas: TObject; const ARect: TRect; APPI: Integer;
      const AScale: TTyCanvasScale; ARightToLeft: Boolean = False);
    property DeviceScale: Integer read FScale;
    property RasterPPI: Integer read GetRasterPPI;
    function Dev(AValue: Integer): Integer; overload;
    function Dev(const ARect: TRect): TRect; overload;
    function Dev(const APoint: TPoint): TPoint; overload;
    property RightToLeft: Boolean read FRightToLeft;
    { 260, 3332-3407 }
    procedure EndPaint;
    function Scale(ALogical: Integer): Integer;
    function Unscale(ADevice: Integer): Integer;
    { 263, 3423-3437: one line's size in layout px, on the drawing font }
    function MeasureText(const AText, AFontName: string; AFontSizeLogical, AWeight: Integer): TSize;
    { 268-272, 3471-3594 }
    procedure FillBackground(const ARect: TRect; const AFill: TTyFill; ARadiusLogical: Integer;
      ABehindBorder: Boolean = False); overload;
    procedure FillBackground(const ARect: TRect; const AFill: TTyFill; const ACorners: TTyCorners;
      ABehindBorder: Boolean = False); overload;
    { 272-274, 3739-3803 }
    procedure StrokeBorder(const ARect: TRect; ARadiusLogical, AWidthLogical: Integer;
      AColor: TTyColor); overload;
    procedure StrokeBorder(const ARect: TRect; const ACorners: TTyCorners;
      AWidthLogical: Integer; AColor: TTyColor); overload;
    { 307, 3922-4023 }
    procedure DropShadow(const ARect: TRect; ARadiusLogical: Integer; AColor: TTyColor;
      ABlurLogical: Integer; const AOffsetLogical: TPoint);
    { 318, 4099-4274 }
    procedure DrawText(const ARect: TRect; const AText, AFontName: string; AFontSizeLogical,
      AWeight: Integer; AColor: TTyColor; AHAlign: TAlignment; AVAlign: TTextLayout;
      AEllipsis: Boolean; AMnemonicPos: Integer = 0; ASmallCrisp: Boolean = False;
      AMultiLine: Boolean = False; ALineHeightLogical: Integer = 0);
    { 371-372, 4867-4932, 5345-5404 (FillBackground's image fills) }
    procedure NineSlice(const ARect: TRect; const AImagePath: string; const AInsets: TRect;
      ATile: Boolean = False);
    procedure DrawImageFill(const ARect: TRect; const AImagePath: string; AMode: TTyImageMode;
      ABlurLogical: Integer);
    { 398: the layer. Bitmap.Canvas2D is this painter's raster: its linearBlend and its matrix
      are the raster's (decision 9 of plan 2026-12-07-delphi-phase2-painter). }
    property Bitmap: TTyBitmap read FBmp;
    property PPI: Integer read FLayoutPPI;

    { ---- the vector path API (454-687, 5557-9098) ---- }
    function ScaleF(ALogical: Double): Double;
    procedure BeginPath;
    procedure ClosePath;
    procedure MoveTo(AX, AY: Double);
    procedure LineTo(AX, AY: Double);
    procedure CurveTo(AC1X, AC1Y, AC2X, AC2Y, AX, AY: Double);
    procedure QuadTo(ACX, ACY, AX, AY: Double);
    procedure ArcTo(ACX, ACY, ARadius, AStartRad, AEndRad: Double;
      AAnticlockwise: Boolean = False);
    procedure PolylineTo(const APoints: array of TTyVecPoint);
    procedure RectPath(AL, AT, AR, AB: Double);
    procedure RoundRectPath(AL, AT, AR, AB, ARadiusLogical: Double);
    procedure EllipsePath(ACX, ACY, ARX, ARY: Double);
    procedure CirclePath(ACX, ACY, AR: Double);
    procedure SvgPath(const APathData: string);
    procedure SvgPathIn(const APathData: string; const ARect: TRect;
      AKeepAspect: Boolean = True);
    procedure FillPath(AColor: TTyColor; ARule: TTyFillRule = tfrNonZero);
    procedure FillPathGradient(const AStops: array of TTyGradStop;
      AX1, AY1, AX2, AY2, ARadius: Double;
      ARule: TTyFillRule = tfrNonZero); overload;
    procedure FillPathGradient(const AStops: array of TTyGradStop;
      AX1, AY1, AX2, AY2, ARadius: Double; const AFrame: array of Double;
      ARule: TTyFillRule = tfrNonZero); overload;
    procedure FillPathPattern(AImage: TTyBitmap; const ARepetition: string;
      const AMatrix: array of Double; ARule: TTyFillRule = tfrNonZero);
    procedure FillPathWith(const AFill: TTyFill; const ABounds: TRect;
      ARule: TTyFillRule = tfrNonZero);
    procedure StrokePath(AColor: TTyColor; AWidthLogical: Double);
    procedure StrokePathKept(AColor: TTyColor; AWidthLogical: Double);
    property FastStrokes: Boolean read FFastStrokes write FFastStrokes;
    procedure StrokePathByDistance(AColor: TTyColor; AWidthLogical: Double);
    procedure StrokePathGradient(const AStops: array of TTyGradStop;
      AX1, AY1, AX2, AY2, ARadius, AWidthLogical: Double); overload;
    procedure StrokePathGradient(const AStops: array of TTyGradStop;
      AX1, AY1, AX2, AY2, ARadius, AWidthLogical: Double;
      const AFrame: array of Double); overload;
    function PathBounds(out AX, AY, AW, AH: Double): Boolean;
    procedure FillAndStrokePath(AFillColor, AStrokeColor: TTyColor;
      AWidthLogical: Double; ARule: TTyFillRule = tfrNonZero);
    function PathContains(AX, AY: Double; ARule: TTyFillRule = tfrNonZero): Boolean;
    procedure SetLineDash(const APatternLogical: array of Double); overload;
    procedure SetLineDash(const APatternLogical: array of Double;
      AOffsetLogical: Double); overload;
    procedure SetLineCap(ACap: TTyLineCap);
    procedure SetLineJoin(AJoin: TTyLineJoin; AMiterLimit: Double = 10);
    procedure SetPenMatrix(AA, AB, AC, AD: Double);
    procedure SaveState;
    procedure RestoreState;
    procedure Translate(ADX, ADY: Double);
    procedure RotateBy(AAngleRad: Double);
    procedure ScaleBy(ASX, ASY: Double);
    procedure ResetTransform;
    procedure ClipPath(ARule: TTyFillRule = tfrNonZero);
    procedure ClipRect(const ARect: TRect);
    procedure SetElementAlpha(AAlpha: Double);
    procedure SetShadow(AColor: TTyColor; ABlurLogical, AOffsetXLogical,
      AOffsetYLogical: Double);
    procedure ClearShadow;
    procedure CastShadowOf(AMask: TTyBitmap; ALeft, ATop: Integer; AColor: TTyColor;
      ABlurLogical, AOffsetXLogical, AOffsetYLogical: Double);
    procedure SetBlendMode(const AMode: string);
    function TextBaseline(const AFontName: string; AFontSizeLogical, AWeight: Integer): Double;
    procedure DrawTextRotated(const AText, AFontName: string;
      AFontSizeLogical, AWeight: Integer; AColor: TTyColor;
      AX, AY, AAngleRad: Double; AHAlign: TAlignment; AVAlign: TTextLayout);
  end;

{ ---- the hook (see TTyCanvasTarget) ---- }

{ adds ATarget; registered again, it moves to the front }
procedure TyRegisterCanvasTarget(ATarget: TTyCanvasTargetClass);
procedure TyUnregisterCanvasTarget(ATarget: TTyCanvasTargetClass);

{ ---- the device scale (463-506, 5406-5530) ---- }

var
  { 470-473: False puts every painter back at one times }
  TyDeviceScaleRendering: Boolean = True;

{ 475-477: a scale factor as a whole number of device pixels per unit, 1..4
  (tyControls.PainterMath's) }
function TyDeviceScaleOf(AFactor: Double): Integer;
{ 478-481, 5433-5464: device pixels per unit of ACanvas, asked in this order: the switch above,
  the registered raster canvases, the test seam, the canvas' target. nil = 1. A canvas no target
  accepts raises EInvalidOperation. }
function TyCanvasDeviceScale(ACanvas: TObject): TTyCanvasScale;
{ 482-486, 5466-5489 }
procedure TyRegisterRasterCanvas(ACanvas: TObject; AScale: Integer);
procedure TyUnregisterRasterCanvas(ACanvas: TObject);
{ 487-489, 5491-5501: ALayout in ACanvas's own units }
function TyCanvasRect(ACanvas: TObject; const ALayout: TRect): TRect;
{ 490-496, 5503-5516: ABmp laid over ALayout as EndPaint lays its layer; a nil canvas or bitmap:
  nothing }
procedure TyDrawRasterBitmap(ACanvas: TObject; const ALayout: TRect; ABmp: TTyBitmap;
  AOpaque: Boolean);
{ 497-499, 5518-5524 }
function TyRegisteredRasterScale(ACanvas: TObject): Integer;
{ 500-506, 5526-5532: FOR THE TESTS }
procedure TyForceDeviceScaleForTest(AScale: Integer; ADeviceUnits: Boolean;
  ANilCanvasToo: Boolean = True);

{ 507, 5539-5543 }
function TyVecPoint(AX, AY: Double): TTyVecPoint;
{ 509, 3067-3070: a TTyColor as a pixel }
function TyColorToBGRA(c: TTyColor): TTyPixel;
{ 882-883: nothing here -- the raster draws no random numbers -- kept for the callers }
function TyPinBgraRandom: LongWord;
procedure TyUnpinBgraRandom(ASaved: LongWord);
{ 1093-1105, 3394-3405: a device-px corner radius clamped to half the shorter side
  (tyControls.PainterMath's) }
function TyClampRadiusPx(ARadiusPx, AWidthPx, AHeightPx: Integer): Integer;

{ ---- the text routines of tyControls.PainterText, under the names the chart and the core
  copy's controller reach through this unit on Lazarus; each is that unit's (see there) ---- }

var
  TyFallbackFontName: string absolute tyControls.PainterText.TyFallbackFontName;
  TyFallbackFontSize: Integer absolute tyControls.PainterText.TyFallbackFontSize;
  TyTextMeasureCacheEnabled: Boolean absolute tyControls.PainterText.TyTextMeasureCacheEnabled;

function TyFontHeightPx(AFontSizeLogical, APPI: Integer): Integer;
function TyFontStylesOf(AWeight: Integer): TFontStyles;
function TyFontWeightWithStyle(AWeight: Integer; AStyle: TFontStyles): Integer;
function TyEffectiveFontName(const AName: string): string;
function TyEffectiveFontSizeLogical(AFontSizeLogical: Integer): Integer;
function TyWrapTextToWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AMaxWidthPx: Integer): string;
function TyIsCJKCodepoint(AValue: Cardinal): Boolean;
procedure TySplitTextLines(const AText: string; ALines: TStrings);
procedure TyMeasureTextBlock(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AWrapWidthPx, ALineHeightLogical: Integer;
  out AWidthPx, AHeightPx: Integer);
function TyMeasureRenderedTextWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI: Integer): Integer;
procedure TyInvalidateTextMeasureCache;
procedure TyTextMeasureCacheStats(out AHits, AMisses: Int64; out AEntries: Integer);
procedure TyResetTextMeasureCacheStats;
function TyTextMeasureGeneration: Cardinal;
function TyEllipsisPrefix(const AText: string; ACharCount: Integer): string;
function TySingleLineText(const AText: string): string;
function TyTextHasRTL(const AText: string): Boolean;

implementation

uses
  System.Math, tyControls.PainterMath, tyControls.PainterBidi, tyControls.Raster.Image32;

const
  { 6020: the thinnest dashed pen laid, in device px }
  cThinDashPx = Double(1 / 512);
  { how many canvas targets the hook keeps }
  cMaxCanvasTargets = 16;

var
  { Pi as the Double FPC for Win64 computes with: typed, so that dcc32 does not use the 80-bit
    constant }
  cPiDouble: Double = Pi;

{ ============================================================================================ }
{ the hook }

var
  GTargets: array of TTyCanvasTargetClass;

procedure TyRegisterCanvasTarget(ATarget: TTyCanvasTargetClass);
var
  i, n: Integer;
begin
  if ATarget = nil then Exit;
  TyUnregisterCanvasTarget(ATarget);
  n := Length(GTargets);
  if n >= cMaxCanvasTargets then Exit;
  SetLength(GTargets, n + 1);
  for i := n downto 1 do GTargets[i] := GTargets[i - 1];
  GTargets[0] := ATarget;
end;

procedure TyUnregisterCanvasTarget(ATarget: TTyCanvasTargetClass);
var
  i, k: Integer;
begin
  k := 0;
  for i := 0 to High(GTargets) do
    if GTargets[i] <> ATarget then
    begin
      GTargets[k] := GTargets[i];
      Inc(k);
    end;
  SetLength(GTargets, k);
end;

{ the target of a canvas: nil for nil; EInvalidOperation for a canvas no target accepts }
function CanvasTarget(ACanvas: TObject): TTyCanvasTargetClass;
var
  i: Integer;
begin
  Result := nil;
  if ACanvas = nil then Exit;
  for i := 0 to High(GTargets) do
    if GTargets[i].Accepts(ACanvas) then Exit(GTargets[i]);
  raise EInvalidOperation.CreateFmt('TTyPainter: a %s canvas cannot be drawn on here: framework '
    + 'canvases come with the VCL and FMX packages (phase 3), which register their target with '
    + 'TyRegisterCanvasTarget; paint on a bitmap (BeginPaintOn with a nil canvas) instead',
    [ACanvas.ClassName]);
end;

{ ============================================================================================ }
{ the device scale (5406-5532) }

type
  TTyRasterCanvasEntry = record
    Canvas: TObject;
    Scale: Integer;
  end;

var
  GRasterCanvases: array of TTyRasterCanvasEntry;
  GForcedScale: Integer = 0;
  GForcedDeviceUnits: Boolean = False;
  GForcedNilCanvas: Boolean = True;

function RasterCanvasIndex(ACanvas: TObject): Integer;
var
  i: Integer;
begin
  for i := 0 to High(GRasterCanvases) do
    if GRasterCanvases[i].Canvas = ACanvas then Exit(i);
  Result := -1;
end;

function TyDeviceScaleOf(AFactor: Double): Integer;
begin
  Result := tyControls.PainterMath.TyDeviceScaleOf(AFactor);
end;

function TyCanvasDeviceScale(ACanvas: TObject): TTyCanvasScale;
var
  i: Integer;
  target: TTyCanvasTargetClass;
begin
  target := CanvasTarget(ACanvas);
  Result.Scale := 1;
  Result.DeviceUnits := False;
  if not TyDeviceScaleRendering then Exit;
  if ACanvas <> nil then
  begin
    i := RasterCanvasIndex(ACanvas);
    if i >= 0 then
    begin
      Result.Scale := GRasterCanvases[i].Scale;
      Result.DeviceUnits := True;
      Exit;
    end;
  end;
  if (GForcedScale > 0) and ((ACanvas <> nil) or GForcedNilCanvas) then
  begin
    Result.Scale := GForcedScale;
    Result.DeviceUnits := GForcedDeviceUnits;
    Exit;
  end;
  if target = nil then Exit;
  Result := target.DeviceScale(ACanvas);
  Result.Scale := TyDeviceScaleOf(Result.Scale);
end;

procedure TyRegisterRasterCanvas(ACanvas: TObject; AScale: Integer);
var
  i: Integer;
begin
  if ACanvas = nil then Exit;
  i := RasterCanvasIndex(ACanvas);
  if i < 0 then
  begin
    i := Length(GRasterCanvases);
    SetLength(GRasterCanvases, i + 1);
    GRasterCanvases[i].Canvas := ACanvas;
  end;
  GRasterCanvases[i].Scale := AScale;
end;

procedure TyUnregisterRasterCanvas(ACanvas: TObject);
var
  i: Integer;
begin
  i := RasterCanvasIndex(ACanvas);
  if i < 0 then Exit;
  GRasterCanvases[i] := GRasterCanvases[High(GRasterCanvases)];
  SetLength(GRasterCanvases, Length(GRasterCanvases) - 1);
end;

function TyCanvasRect(ACanvas: TObject; const ALayout: TRect): TRect;
var
  sc: TTyCanvasScale;
begin
  sc := TyCanvasDeviceScale(ACanvas);
  if sc.DeviceUnits and (sc.Scale > 1) then
    Result := Rect(ALayout.Left * sc.Scale, ALayout.Top * sc.Scale,
      ALayout.Right * sc.Scale, ALayout.Bottom * sc.Scale)
  else
    Result := ALayout;
end;

procedure TyDrawRasterBitmap(ACanvas: TObject; const ALayout: TRect; ABmp: TTyBitmap;
  AOpaque: Boolean);
var
  sc: TTyCanvasScale;
  target: TTyCanvasTargetClass;
  r: TRect;
begin
  if (ACanvas = nil) or (ABmp = nil) then Exit;
  target := CanvasTarget(ACanvas);
  sc := TyCanvasDeviceScale(ACanvas);
  if (sc.Scale <= 1) or sc.DeviceUnits then
  begin
    r := TyCanvasRect(ACanvas, ALayout);
    target.Draw(ACanvas, ABmp, r.Left, r.Top, AOpaque);
  end
  else
    target.Draw(ACanvas, ABmp, ALayout, AOpaque);
end;

function TyRegisteredRasterScale(ACanvas: TObject): Integer;
var
  i: Integer;
begin
  i := RasterCanvasIndex(ACanvas);
  if i < 0 then Result := 0 else Result := GRasterCanvases[i].Scale;
end;

procedure TyForceDeviceScaleForTest(AScale: Integer; ADeviceUnits: Boolean;
  ANilCanvasToo: Boolean);
begin
  GForcedScale := AScale;
  GForcedDeviceUnits := ADeviceUnits;
  GForcedNilCanvas := ANilCanvasToo;
end;

{ ============================================================================================ }
{ small routines }

function TyVecPoint(AX, AY: Double): TTyVecPoint;
begin
  Result.X := AX;
  Result.Y := AY;
end;

function TyColorToBGRA(c: TTyColor): TTyPixel;
begin
  Result := TyPixel(TyRedOf(c), TyGreenOf(c), TyBlueOf(c), TyAlphaOf(c));
end;

function TyPinBgraRandom: LongWord;
begin
  Result := 0;
end;

procedure TyUnpinBgraRandom(ASaved: LongWord);
begin
end;

function TyClampRadiusPx(ARadiusPx, AWidthPx, AHeightPx: Integer): Integer;
begin
  Result := tyControls.PainterMath.TyClampRadiusPx(ARadiusPx, AWidthPx, AHeightPx);
end;

{ LCL's MulDiv (lcltype.pp 3049-3066), which TyControls' painter scales with: the product over
  the denominator rounded half away from zero; -1 for a denominator of nought }
function MulDiv(nNumber, nNumerator, nDenominator: Integer): Integer;
var
  v: Double;
begin
  if nDenominator = 0 then
    Result := -1
  else if nNumerator = nDenominator then
    Result := nNumber
  else
  begin
    v := Int64(nNumber) * Int64(nNumerator);
    v := v / nDenominator;
    if v >= 0 then
      v := v + 0.5
    else
      v := v - 0.5;
    Result := Trunc(v);
  end;
end;

{ TTyRasterFillRule for a rule (5547-5553's VecFillMode) }
function RasterRule(ARule: TTyFillRule): TTyRasterFillRule;
begin
  if ARule = tfrEvenOdd then Result := rfrEvenOdd else Result := rfrNonZero;
end;

{ the canvas' transform(a, b, c, d, e, f) as a raster matrix }
function CanvasMatrix(const AM: array of Double): TTyRasterMatrix;
begin
  Result := TyRasterMatrix(AM[0], AM[2], AM[4], AM[1], AM[3], AM[5]);
end;

function InkOf(AColor: TTyColor): TTyTextInk;
begin
  Result := TyTextInk(TyRedOf(AColor), TyGreenOf(AColor), TyBlueOf(AColor), TyAlphaOf(AColor));
end;

{ the text source's target: ABmp's pixels and its ClipRect; False for no pixels }
function BitmapTextTarget(ABmp: TTyBitmap; out ATarget: TTyTextTarget): Boolean;
begin
  Result := (ABmp <> nil) and (ABmp.Width > 0) and (ABmp.Height > 0);
  if Result then
    ATarget := TyTextTarget(ABmp.ScanLine[0], ABmp.Width * 4, ABmp.Width, ABmp.Height,
      ABmp.ClipRect);
end;

{ LCL's BidiFlipAlignment (controls.pp 2922): left and right swapped when AFlip }
function BidiFlipAlignment(AAlign: TAlignment; AFlip: Boolean): TAlignment;
begin
  Result := AAlign;
  if not AFlip then Exit;
  case AAlign of
    taLeftJustify: Result := taRightJustify;
    taRightJustify: Result := taLeftJustify;
  end;
end;

{ 4276-4318: a caption's bidi layout (BGRA's TBidiTextLayout with fbmAuto, no available width),
  placed in ARect by AHAlign (already physical) and AVAlign, as the original anchors a TextRect;
  nil for an empty caption }
function BuildLineLayout(const ARect: TRect; const AText: string; const AFont: TTyTextFont;
  AHAlign: TAlignment; AVAlign: TTextLayout): TTyBidiLayout;
var
  x, y, w, h: Integer;
begin
  Result := nil;
  if AText = '' then Exit;
  Result := TTyBidiLayout.Create(AText, AFont);
  w := Ceil(Result.UsedWidth);
  h := Ceil(Result.TotalTextHeight);
  case AHAlign of
    taCenter: x := ARect.Left + ((ARect.Right - ARect.Left) - w) div 2;
    taRightJustify: x := ARect.Right - w;
  else
    x := ARect.Left;
  end;
  case AVAlign of
    tlCenter: y := ARect.Top + ((ARect.Bottom - ARect.Top) - h) div 2;
    tlBottom: y := ARect.Bottom - h;
  else
    y := ARect.Top;
  end;
  Result.Left := x;
  Result.Top := y;
end;

{ ============================================================================================ }
{ BGRA's round rectangles as polygons (bgrapath.pas 872-927 ComputeRoundRect; bgrafillinfo.pas
  1541-1576 TFillRoundRectangleInfo, 1681-1716 TFillBorderRoundRectInfo), in device-corner
  coordinates. BGRA fills the corners as exact quarter ellipses; here each is a polygon of short
  steps (a quarter of an ellipse in steps of about a pixel). }

type
  TRoundCorners = record
    SquareTL, SquareTR, SquareBR, SquareBL: Boolean;
  end;

function SquareCorners(const ACorners: TTyCorners): TRoundCorners;
begin
  Result.SquareTL := ACorners.TL <= 0;
  Result.SquareTR := ACorners.TR <= 0;
  Result.SquareBR := ACorners.BR <= 0;
  Result.SquareBL := ACorners.BL <= 0;
end;

procedure PolyAdd(var APts: TTyRasterPath; var ACount: Integer; AX, AY: Double);
begin
  if ACount >= Length(APts) then SetLength(APts, ACount * 2 + 16);
  APts[ACount].X := AX;
  APts[ACount].Y := AY;
  Inc(ACount);
end;

{ a quarter ellipse about (ACX, ACY), from AFrom to ATo (radians, counter-clockwise on screen as
  BGRA's ComputeArc65536: x = cx + rx cos, y = cy - ry sin) }
procedure PolyQuarter(var APts: TTyRasterPath; var ACount: Integer; ACX, ACY, ARX, ARY,
  AFrom, ATo: Double);
var
  i, n: Integer;
  a: Double;
begin
  n := Ceil(Max(ARX, ARY) * cPiDouble / 2);
  if n < 2 then n := 2;
  for i := 0 to n do
  begin
    a := AFrom + (ATo - AFrom) * i / n;
    PolyAdd(APts, ACount, ACX + ARX * Cos(a), ACY - ARY * Sin(a));
  end;
end;

{ ComputeRoundRect(x1, y1, x2, y2, rx, ry, options): the outline from the right edge's middle,
  counter-clockwise; reversed when AReverse (the inner edge of a border ring) }
function RoundRectPolygon(X1, Y1, X2, Y2, RX, RY: Double; const ASquare: TRoundCorners;
  AReverse: Boolean): TTyRasterPath;
var
  n, i: Integer;
  t: Double;
  half: Double;
begin
  Result := nil;
  n := 0;
  if X1 > X2 then begin t := X1; X1 := X2; X2 := t; end;
  if Y1 > Y2 then begin t := Y1; Y1 := Y2; Y2 := t; end;
  RX := Abs(RX);
  RY := Abs(RY);
  if 2 * RX > X2 - X1 then RX := (X2 - X1) / 2;
  if 2 * RY > Y2 - Y1 then RY := (Y2 - Y1) / 2;
  half := cPiDouble / 2;
  PolyAdd(Result, n, X2, (Y1 + Y2) / 2);
  if ASquare.SquareTR or (RX <= 0) or (RY <= 0) then PolyAdd(Result, n, X2, Y1)
  else PolyQuarter(Result, n, X2 - RX, Y1 + RY, RX, RY, 0, half);
  if ASquare.SquareTL or (RX <= 0) or (RY <= 0) then PolyAdd(Result, n, X1, Y1)
  else PolyQuarter(Result, n, X1 + RX, Y1 + RY, RX, RY, half, 2 * half);
  if ASquare.SquareBL or (RX <= 0) or (RY <= 0) then PolyAdd(Result, n, X1, Y2)
  else PolyQuarter(Result, n, X1 + RX, Y2 - RY, RX, RY, 2 * half, 3 * half);
  if ASquare.SquareBR or (RX <= 0) or (RY <= 0) then PolyAdd(Result, n, X2, Y2)
  else PolyQuarter(Result, n, X2 - RX, Y2 - RY, RX, RY, 3 * half, 4 * half);
  SetLength(Result, n);
  if AReverse then
    for i := 0 to n div 2 - 1 do
    begin
      t := Result[i].X; Result[i].X := Result[n - 1 - i].X; Result[n - 1 - i].X := t;
      t := Result[i].Y; Result[i].Y := Result[n - 1 - i].Y; Result[n - 1 - i].Y := t;
    end;
end;

procedure TracePolygon(ARaster: TTyRaster; const APoly: TTyRasterPath);
var
  i: Integer;
begin
  if Length(APoly) = 0 then Exit;
  ARaster.MoveTo(APoly[0].X, APoly[0].Y);
  for i := 1 to High(APoly) do ARaster.LineTo(APoly[i].X, APoly[i].Y);
  ARaster.ClosePath;
end;

{ A RASTER FOR THE CHROME: a fresh canvas over ABmp with no clip, no transform, no shadow, no
  blend mode, linearBlend off -- what BGRA's own shape routines draw with (they ignore the
  Canvas2D's state and blend in gamma-expanded light). The caller frees it. }
function ChromeRaster(ABmp: TTyBitmap): TTyRaster;
begin
  Result := TyBitmapCanvas2DClass.Create(ABmp) as TTyRaster;
end;

{ BGRA's FillRoundRectAntialias(x1, y1, x2, y2, rx, ry, paint, options), pixel-centred
  coordinates (+ 0.5 to the raster's corners) }
procedure ChromeFillRoundRect(ABmp: TTyBitmap; X1, Y1, X2, Y2, RX, RY: Double;
  const ASquare: TRoundCorners; const APaint: TTyRasterPaint);
var
  r: TTyRaster;
begin
  if (X1 = X2) or (Y1 = Y2) then Exit;
  r := ChromeRaster(ABmp);
  try
    r.BeginPath;
    TracePolygon(r, RoundRectPolygon(X1 + 0.5, Y1 + 0.5, X2 + 0.5, Y2 + 0.5, RX, RY, ASquare,
      False));
    r.SetFillPaint(APaint);
    r.Fill(rfrNonZero);
  finally
    r.Free;
  end;
end;

{ BGRA's RectangleAntialias(x, y, x2, y2, c, w) with the default miter join and a transparent
  back: the ring between the rect grown and shrunk by half the width (a rect too small for a ring
  is filled whole) }
procedure ChromeRectBorder(ABmp: TTyBitmap; X1, Y1, X2, Y2: Double; const AColor: TTyPixel;
  AW: Double);
var
  r: TTyRaster;
  hw, t: Double;
begin
  if (AColor.alpha = 0) or (AW = 0) then Exit;
  if X1 > X2 then begin t := X1; X1 := X2; X2 := t; end;
  if Y1 > Y2 then begin t := Y1; Y1 := Y2; Y2 := t; end;
  hw := AW / 2;
  r := ChromeRaster(ABmp);
  try
    r.BeginPath;
    r.Rect(X1 - hw + 0.5, Y1 - hw + 0.5, X2 - X1 + AW, Y2 - Y1 + AW);
    if (X2 - X1 > AW) and (Y2 - Y1 > AW) then
    begin
      { the inner edge turning the other way: a hole by the non-zero rule }
      r.MoveTo(X1 + hw + 0.5, Y1 + hw + 0.5);
      r.LineTo(X1 + hw + 0.5, Y2 - hw + 0.5);
      r.LineTo(X2 - hw + 0.5, Y2 - hw + 0.5);
      r.LineTo(X2 - hw + 0.5, Y1 + hw + 0.5);
      r.ClosePath;
    end;
    r.SetFillColor(AColor);
    r.Fill(rfrNonZero);
  finally
    r.Free;
  end;
end;

{ BGRA's RoundRectAntialias(x, y, x2, y2, rx, ry, c, w, options) for a solid pen
  (BorderRoundRectangleAntialias: the outer round rect grown by w / 2 with the radii grown by
  w (sqrt 2 - 1), the inner one shrunk alike, winding the other way) }
procedure ChromeRoundRectBorder(ABmp: TTyBitmap; X1, Y1, X2, Y2, RX, RY: Double;
  const AColor: TTyPixel; AW: Double; const ASquare: TRoundCorners);
var
  r: TTyRaster;
  rdiff, irx, iry, t, hw: Double;
begin
  if AColor.alpha = 0 then Exit;
  if AW = 0 then Exit;
  if (RX = 0) or (RY = 0) then
  begin
    ChromeRectBorder(ABmp, X1, Y1, X2, Y2, AColor, AW);
    Exit;
  end;
  if Y1 > Y2 then begin t := Y1; Y1 := Y2; Y2 := t; end;
  if X1 > X2 then begin t := X1; X1 := X2; X2 := t; end;
  RX := Abs(RX);
  RY := Abs(RY);
  if 2 * RX > X2 - X1 then RX := (X2 - X1) / 2;
  if 2 * RY > Y2 - Y1 then RY := (Y2 - Y1) / 2;
  rdiff := AW * (Sqrt(2) - 1);
  hw := AW / 2;
  r := ChromeRaster(ABmp);
  try
    r.BeginPath;
    TracePolygon(r, RoundRectPolygon(X1 - hw + 0.5, Y1 - hw + 0.5, X2 + hw + 0.5, Y2 + hw + 0.5,
      RX + rdiff, RY + rdiff, ASquare, False));
    if (Abs(X2 - X1) > AW) and (Abs(Y2 - Y1) > AW) then
    begin
      irx := RX - rdiff;
      iry := RY - rdiff;
      if (irx <= 0) or (iry <= 0) then
      begin
        irx := 0;
        iry := 0;
      end;
      TracePolygon(r, RoundRectPolygon(X1 + hw + 0.5, Y1 + hw + 0.5, X2 - hw + 0.5,
        Y2 - hw + 0.5, irx, iry, ASquare, True));
    end;
    r.SetFillColor(AColor);
    r.Fill(rfrNonZero);
  finally
    r.Free;
  end;
end;

{ ============================================================================================ }
{ BGRA's fast radial blur, FilterBlurRadial(.., rbFast) (bgrafilterblur.pas 584-613, 242-388 and
  blurfast.inc): every pixel the average of the pixels around it weighted by a pyramid (a
  weight of radius + 1 - distance along each axis), their colours weighted by their alpha; only
  the pixels inside the bitmap count. With BGRA's shifts at 0 (a radius under 10, where they are)
  the integer arithmetic below is BGRA's to the byte. From a radius of 10 BGRA takes four box
  blurs (FilterBlurBox, blurbox.inc) instead; that cascade is approximated with plain box blurs
  whose outermost pixel weighs the radius' fraction. }

type
  TBlurSum = record
    Div1, SumA, DivRgb, SumR, SumG, SumB: Int64;
  end;
  TBlurSums = array of TBlurSum;

{ ASrc's image bounds (the pixels with alpha), grown by AR and kept inside the bitmap }
function BlurBounds(ASrc: TTyBitmap; AR: Integer; out ABounds: TRect): Boolean;
var
  x, y, x0, y0, x1, y1: Integer;
  p: PTyPixel;
begin
  x0 := MaxInt; y0 := MaxInt; x1 := -1; y1 := -1;
  for y := 0 to ASrc.Height - 1 do
  begin
    p := ASrc.ScanLine[y];
    for x := 0 to ASrc.Width - 1 do
    begin
      if p[x].alpha <> 0 then
      begin
        if x < x0 then x0 := x;
        if x > x1 then x1 := x;
        if y < y0 then y0 := y;
        if y > y1 then y1 := y;
      end;
    end;
  end;
  Result := x1 >= 0;
  if not Result then Exit;
  ABounds := Rect(Max(0, x0 - AR), Max(0, y0 - AR), Min(ASrc.Width, x1 + 1 + AR),
    Min(ASrc.Height, y1 + 1 + AR));
end;

{ one separable weighted average of ASrc into a new bitmap of its size: AWX, AWY the weights of
  the 2R + 1 pixels across, centre in the middle }
function BlurWeighted(ASrc: TTyBitmap; const AWX, AWY: array of Int64): TTyBitmap;
var
  rx, ry, w, h, x, y, k, xx, yy: Integer;
  bounds: TRect;
  col: TBlurSums;
  total: TBlurSum;
  p: PTyPixel;
  q: PTyPixel;
  a, wt: Int64;
  cols, bw: Integer;
begin
  w := ASrc.Width;
  h := ASrc.Height;
  Result := TTyBitmap.Create(w, h);
  rx := High(AWX) div 2;
  ry := High(AWY) div 2;
  if not BlurBounds(ASrc, Max(rx, ry), bounds) then Exit;
  bw := bounds.Right - bounds.Left;
  cols := bw + 2 * rx;
  SetLength(col, cols);
  for y := bounds.Top to bounds.Bottom - 1 do
  begin
    { the vertical sums of the columns the row's windows reach }
    for k := 0 to cols - 1 do
    begin
      FillChar(col[k], SizeOf(TBlurSum), 0);
      xx := bounds.Left - rx + k;
      if (xx < 0) or (xx >= w) then Continue;
      for yy := y - ry to y + ry do
      begin
        if (yy < 0) or (yy >= h) then Continue;
        wt := AWY[yy - y + ry];
        p := ASrc.ScanLine[yy] + xx;
        a := p^.alpha;
        Inc(col[k].Div1, wt);
        Inc(col[k].SumA, wt * a);
        Inc(col[k].DivRgb, wt * a);
        Inc(col[k].SumR, wt * a * p^.red);
        Inc(col[k].SumG, wt * a * p^.green);
        Inc(col[k].SumB, wt * a * p^.blue);
      end;
    end;
    q := Result.ScanLine[y] + bounds.Left;
    for x := 0 to bw - 1 do
    begin
      FillChar(total, SizeOf(total), 0);
      for k := 0 to 2 * rx do
      begin
        wt := AWX[k];
        Inc(total.Div1, wt * col[x + k].Div1);
        Inc(total.SumA, wt * col[x + k].SumA);
        Inc(total.DivRgb, wt * col[x + k].DivRgb);
        Inc(total.SumR, wt * col[x + k].SumR);
        Inc(total.SumG, wt * col[x + k].SumG);
        Inc(total.SumB, wt * col[x + k].SumB);
      end;
      if (total.Div1 = 0) or (total.DivRgb = 0) then
        q[x] := TyPixelTransparent
      else
      begin
        q[x].alpha := Byte(Min(Int64(255), (total.SumA + total.Div1 shr 1) div total.Div1));
        q[x].red := Byte(Min(Int64(255), (total.SumR + total.DivRgb shr 1) div total.DivRgb));
        q[x].green := Byte(Min(Int64(255), (total.SumG + total.DivRgb shr 1) div total.DivRgb));
        q[x].blue := Byte(Min(Int64(255), (total.SumB + total.DivRgb shr 1) div total.DivRgb));
      end;
    end;
  end;
end;

{ blurfast.inc's ComputeBlurRow: the pyramid's weights for a radius }
function PyramidWeights(ARadius: Single): TArray<Int64>;
var
  r, i: Integer;
  ofs: Single;
  factor: Integer;
begin
  r := Ceil(ARadius);
  if Frac(ARadius) = 0 then factor := 1 else factor := 10;
  if Frac(ARadius) = 0 then ofs := 1 else ofs := Frac(ARadius);
  SetLength(Result, 2 * r + 1);
  for i := 0 to r do
  begin
    Result[i] := Round((i + ofs) * factor);
    Result[High(Result) - i] := Result[i];
  end;
end;

{ a box of a fractional radius: 16 for the whole pixels, the fraction's sixteenths for the last }
function BoxWeights(ARadius: Single): TArray<Int64>;
var
  r, i, extra: Integer;
begin
  r := Ceil(ARadius);
  extra := Trunc(Frac(ARadius + Double(0.5) / 16) * 16);
  SetLength(Result, 2 * r + 1);
  for i := 0 to High(Result) do Result[i] := 16;
  if (extra > 0) and (r > 0) and (Frac(ARadius) <> 0) then
  begin
    Result[0] := extra;
    Result[High(Result)] := extra;
  end;
end;

function BlurBox(ASrc: TTyBitmap; ARadius: Single): TTyBitmap;
var
  wts: TArray<Int64>;
begin
  wts := BoxWeights(ARadius);
  Result := BlurWeighted(ASrc, wts, wts);
end;

{ FilterBlurRadial(ASrc, ARadius, ARadius, rbFast): a new bitmap }
function BlurFast(ASrc: TTyBitmap; ARadius: Single): TTyBitmap;
var
  wts: TArray<Int64>;
  a, b: TTyBitmap;
begin
  ARadius := Round(ARadius * 10) * Double(0.1);
  if ARadius <= 0 then
  begin
    Result := TTyBitmap.Create(ASrc.Width, ASrc.Height);
    Result.PutImage(0, 0, ASrc, tydmSet);
    Exit;
  end;
  if ARadius * ARadius >= 100 then
  begin
    a := BlurBox(ASrc, ARadius / Double(3.2));
    try
      b := BlurBox(a, ARadius / Double(2.9));
    finally
      a.Free;
    end;
    try
      a := BlurBox(b, ARadius / Double(3.2));
    finally
      b.Free;
    end;
    try
      Result := BlurBox(a, ARadius / Double(2.3));
    finally
      a.Free;
    end;
    Exit;
  end;
  wts := PyramidWeights(ARadius);
  Result := BlurWeighted(ASrc, wts, wts);
end;

{ ============================================================================================ }
{ the theme's pictures (5288-5340 GetCachedImage, GetCachedScaledImage): read once through the
  bitmap's codecs, blurred once, kept by path and blur }

var
  GImgCache: TStringList = nil;

function GetCachedImage(const APath: string; ABlurDev: Integer): TTyBitmap;
var
  key: string;
  idx: Integer;
  raw, bl: TTyBitmap;
begin
  Result := nil;
  if GImgCache = nil then
  begin
    GImgCache := TStringList.Create;
    GImgCache.OwnsObjects := True;
  end;
  key := APath + '|' + IntToStr(ABlurDev);
  idx := GImgCache.IndexOf(key);
  if idx >= 0 then
    Exit(TTyBitmap(GImgCache.Objects[idx]));
  if not FileExists(APath) then Exit;
  try
    raw := TTyBitmap.Create(APath);
  except
    Exit(nil);
  end;
  if ABlurDev > 0 then
  begin
    bl := BlurFast(raw, ABlurDev);
    raw.Free;
    raw := bl;
  end;
  GImgCache.AddObject(key, raw);
  Result := raw;
end;

{ BGRA's Resample in its default mode, rmFineResample with the bitmap's default filter rfHalfCosine
  (bgraresample.pas FineResample 1256, FineResampleLarger 926, FineResampleSmaller 1057, FineInterpolation
  752): a larger side interpolated between the source's pixel centres by a half-cosine ramp in 256ths, a
  smaller one the area average, alpha-weighted; each axis on its own when one grows and the other shrinks.
  Single where BGRA's is, one operation per statement. }
function FineInterpolationHalfCosine(T: Single): Single;
var
  u, v: Single;
begin
  if T <= 0.5 then
  begin
    u := T * T;
    Result := u * 2;
  end
  else
  begin
    u := 1 - T;
    v := u * u;
    v := v * 2;
    Result := 1 - v;
  end;
  u := Result + T;
  Result := u * 0.5;
end;

function FineResampleLarger(ASrc: TTyBitmap; AW, AH: Integer): TTyBitmap;
type
  TEntry = record
    I1, I2, F: Integer;
  end;
var
  xt, yt: array of TEntry;
  xb, yb, fUL, fUR, fLL, fLR, aUL, aUR, aLL, aLR, rs, gs, bs, asum: Integer;
  f, sf: Double;
  fr: Single;
  r1, r2, pd: PTyPixel;
  cUL, cUR, cLL, cLR: TTyPixel;
  tmp, t2: TTyBitmap;
begin
  if (AW = 0) or (AH = 0) then Exit(TTyBitmap.Create(AW, AH));
  if (ASrc.Width = 1) and (ASrc.Height = 1) then
  begin
    Result := TTyBitmap.Create(AW, AH);
    Result.Fill(ASrc.GetPixel(0, 0));
    Exit;
  end;
  if (ASrc.Width = 1) or (ASrc.Height = 1) then
  begin
    { doubled along the side of one pixel, grown, then stretched along it (SimpleStretch) }
    if ASrc.Width = 1 then tmp := TTyBitmap.Create(2, ASrc.Height)
    else tmp := TTyBitmap.Create(ASrc.Width, 2);
    try
      tmp.PutImage(0, 0, ASrc, tydmSet);
      if ASrc.Width = 1 then tmp.PutImage(1, 0, ASrc, tydmSet) else tmp.PutImage(0, 1, ASrc, tydmSet);
      if ASrc.Width = 1 then t2 := FineResampleLarger(tmp, 2, AH) else t2 := FineResampleLarger(tmp, AW, 2);
    finally
      tmp.Free;
    end;
    try
      if (t2.Width = AW) and (t2.Height = AH) then
        Exit(t2);
      Result := TTyBitmap.Create(AW, AH);
      Result.StretchPutImage(Rect(0, 0, AW, AH), t2, tydmSet);
    finally
      if Result <> t2 then t2.Free;
    end;
    Exit;
  end;
  Result := TTyBitmap.Create(AW, AH);
  SetLength(yt, AH);
  f := (ASrc.Height - 1) / (AH - 1);
  for yb := 0 to AH - 1 do
  begin
    sf := yb * f;
    fr := Frac(sf);
    yt[yb].I1 := Floor(sf);
    yt[yb].I2 := Min(ASrc.Height - 1, Ceil(sf));
    fr := FineInterpolationHalfCosine(fr);
    fr := fr * 256;
    yt[yb].F := Round(fr);
  end;
  SetLength(xt, AW);
  f := (ASrc.Width - 1) / (AW - 1);
  for xb := 0 to AW - 1 do
  begin
    sf := xb * f;
    fr := Frac(sf);
    xt[xb].I1 := Floor(sf);
    xt[xb].I2 := Min(ASrc.Width - 1, Ceil(sf));
    fr := FineInterpolationHalfCosine(fr);
    fr := fr * 256;
    xt[xb].F := Round(fr);
  end;
  for yb := 0 to AH - 1 do
  begin
    pd := Result.ScanLine[yb];
    r1 := ASrc.ScanLine[yt[yb].I1];
    r2 := ASrc.ScanLine[yt[yb].I2];
    for xb := 0 to AW - 1 do
    begin
      cUL := r1[xt[xb].I1];
      cUR := r1[xt[xb].I2];
      cLL := r2[xt[xb].I1];
      cLR := r2[xt[xb].I2];
      fLR := (xt[xb].F * yt[yb].F + 128) shr 8;
      fLL := yt[yb].F - fLR;
      fUR := xt[xb].F - fLR;
      fUL := (256 - xt[xb].F) - fLL;
      aUL := fUL * cUL.alpha;
      aUR := fUR * cUR.alpha;
      aLL := fLL * cLL.alpha;
      aLR := fLR * cLR.alpha;
      rs := cUL.red * aUL + cUR.red * aUR + cLL.red * aLL + cLR.red * aLR;
      gs := cUL.green * aUL + cUR.green * aUR + cLL.green * aLL + cLR.green * aLR;
      bs := cUL.blue * aUL + cUR.blue * aUR + cLL.blue * aLL + cLR.blue * aLR;
      asum := cUL.alpha * fUL + cUR.alpha * fUR + cLL.alpha * fLL + cLR.alpha * fLR;
      if asum = 0 then
        pd^ := TyPixelTransparent
      else
        pd^ := TyPixel((rs + asum shr 1) div asum, (gs + asum shr 1) div asum, (bs + asum shr 1) div asum,
          (asum + 128) shr 8);
      Inc(pd);
    end;
  end;
end;

function FineResampleSmaller(ASrc: TTyBitmap; AW, AH: Integer): TTyBitmap;
var
  xb, yb, xb2, yb2, ix1, ix2, iy1, iy2, ix1p1, ix2m1, iy1p1, iy2m1: Integer;
  xs1, ys1, xs2, ys2, xf, yf, rs, gs, bs, asum: Double;
  fh1, fh2, fv1, fv2, sum, fUL, fUR, fLL, fLR, aUL, aUR, aLL, aLR, t: Single;
  c, cUL, cUR, cLL, cLR: TTyPixel;
  pd: PTyPixel;

  procedure AddPixel(const AC: TTyPixel; AF: Single);
  var
    s: Single;
  begin
    s := AC.red * AC.alpha * AF;
    rs := rs + s;
    s := AC.green * AC.alpha * AF;
    gs := gs + s;
    s := AC.blue * AC.alpha * AF;
    bs := bs + s;
    s := AC.alpha * AF;
    asum := asum + s;
    sum := sum + AF;
  end;

begin
  Result := TTyBitmap.Create(AW, AH);
  if (AW = 0) or (AH = 0) or (ASrc.Width = 0) or (ASrc.Height = 0) then Exit;
  yf := ASrc.Height / AH;
  xf := ASrc.Width / AW;
  for yb := 0 to AH - 1 do
  begin
    pd := Result.ScanLine[yb];
    ys1 := yb * yf;
    ys2 := (yb + 1) * yf;
    iy1 := Trunc(ys1);
    if (Int(ys2) = Int(ys1)) or (ys2 = iy1 + 1) then
    begin
      iy2 := iy1;
      fv1 := 1;
      fv2 := 0;
    end
    else
    begin
      iy2 := Trunc(ys2);
      fv1 := 1 - Frac(ys1);
      fv2 := Frac(ys2);
    end;
    for xb := 0 to AW - 1 do
    begin
      xs1 := xb * xf;
      xs2 := (xb + 1) * xf;
      ix1 := Trunc(xs1);
      if (Int(xs2) = Int(xs1)) or (xs2 = ix1 + 1) then
      begin
        ix2 := ix1;
        fh1 := 1;
        fh2 := 0;
      end
      else
      begin
        ix2 := Trunc(xs2);
        fh1 := 1 - Frac(xs1);
        fh2 := Frac(xs2);
      end;
      cUL := ASrc.GetPixel(ix1, iy1);
      cUR := ASrc.GetPixel(ix2, iy1);
      cLL := ASrc.GetPixel(ix1, iy2);
      cLR := ASrc.GetPixel(ix2, iy2);
      fUL := fh1 * fv1;
      fUR := fh2 * fv1;
      fLL := fh1 * fv2;
      fLR := fh2 * fv2;
      aUL := fUL * cUL.alpha;
      aUR := fUR * cUR.alpha;
      aLL := fLL * cLL.alpha;
      aLR := fLR * cLR.alpha;
      sum := fUL + fUR;
      sum := sum + fLL;
      sum := sum + fLR;
      t := cUL.red * aUL;
      rs := t;
      t := cUR.red * aUR;
      rs := Single(rs + t);
      t := cLL.red * aLL;
      rs := Single(rs + t);
      t := cLR.red * aLR;
      rs := Single(rs + t);
      t := cUL.green * aUL;
      gs := t;
      t := cUR.green * aUR;
      gs := Single(gs + t);
      t := cLL.green * aLL;
      gs := Single(gs + t);
      t := cLR.green * aLR;
      gs := Single(gs + t);
      t := cUL.blue * aUL;
      bs := t;
      t := cUR.blue * aUR;
      bs := Single(bs + t);
      t := cLL.blue * aLL;
      bs := Single(bs + t);
      t := cLR.blue * aLR;
      bs := Single(bs + t);
      t := cUL.alpha * fUL;
      asum := t;
      t := cUR.alpha * fUR;
      asum := Single(asum + t);
      t := cLL.alpha * fLL;
      asum := Single(asum + t);
      t := cLR.alpha * fLR;
      asum := Single(asum + t);
      ix1p1 := ix1 + 1;
      ix2m1 := ix2 - 1;
      iy1p1 := iy1 + 1;
      iy2m1 := iy2 - 1;
      if ix2m1 >= ix1p1 then
      begin
        for xb2 := ix1p1 to ix2m1 do AddPixel(ASrc.GetPixel(xb2, iy1), fv1);
        if (fv2 <> 0) and (iy2 < ASrc.Height) then
          for xb2 := ix1p1 to ix2m1 do AddPixel(ASrc.GetPixel(xb2, iy2), fv2);
      end;
      if iy2m1 >= iy1p1 then
      begin
        for yb2 := iy1p1 to iy2m1 do AddPixel(ASrc.GetPixel(ix1, yb2), fh1);
        if (fh2 <> 0) and (ix2 < ASrc.Width) then
          for yb2 := iy1p1 to iy2m1 do AddPixel(ASrc.GetPixel(ix2, yb2), fh2);
      end;
      if (ix2m1 >= ix1p1) and (iy2m1 >= iy1p1) then
        for yb2 := iy1p1 to iy2m1 do
          for xb2 := ix1p1 to ix2m1 do
          begin
            c := ASrc.GetPixel(xb2, yb2);
            rs := rs + c.red * c.alpha;
            gs := gs + c.green * c.alpha;
            bs := bs + c.blue * c.alpha;
            asum := asum + c.alpha;
            sum := sum + 1;
          end;
      if asum = 0 then
        pd^ := TyPixelTransparent
      else
        pd^ := TyPixel(Round(rs / asum), Round(gs / asum), Round(bs / asum), Round(asum / sum));
      Inc(pd);
    end;
  end;
end;

function FineResampled(ASrc: TTyBitmap; AW, AH: Integer): TTyBitmap;
var
  tmp, nt: TTyBitmap;
begin
  if (AW = ASrc.Width) and (AH = ASrc.Height) then
  begin
    Result := TTyBitmap.Create(AW, AH);
    Result.PutImage(0, 0, ASrc, tydmSet);
    Exit;
  end;
  if (AW >= ASrc.Width) and (AH >= ASrc.Height) then Exit(FineResampleLarger(ASrc, AW, AH));
  if (AW <= ASrc.Width) and (AH <= ASrc.Height) then Exit(FineResampleSmaller(ASrc, AW, AH));
  tmp := ASrc;
  if AW < ASrc.Width then
  begin
    nt := FineResampleSmaller(tmp, AW, tmp.Height);
    if tmp <> ASrc then tmp.Free;
    tmp := nt;
  end;
  if AH < ASrc.Height then
  begin
    nt := FineResampleSmaller(tmp, tmp.Width, AH);
    if tmp <> ASrc then tmp.Free;
    tmp := nt;
  end;
  if AW > ASrc.Width then
  begin
    nt := FineResampleLarger(tmp, AW, tmp.Height);
    if tmp <> ASrc then tmp.Free;
    tmp := nt;
  end;
  if AH > ASrc.Height then
  begin
    nt := FineResampleLarger(tmp, tmp.Width, AH);
    if tmp <> ASrc then tmp.Free;
    tmp := nt;
  end;
  Result := tmp;
end;

{ APicture stretched to AWidth x AHeight as BGRA's Resample(.., rmSimpleStretch) does: SimpleStretch is
  StretchPutImage on a new bitmap }
function ResampledImage(APicture: TTyBitmap; AWidth, AHeight: Integer): TTyBitmap;
begin
  Result := TTyBitmap.Create(AWidth, AHeight);
  Result.StretchPutImage(Rect(0, 0, AWidth, AHeight), APicture, tydmSet);
end;

function GetCachedScaledImage(const APath: string; APicture: TTyBitmap;
  AScale: Integer): TTyBitmap;
var
  key: string;
  idx: Integer;
begin
  key := APath + '|x' + IntToStr(AScale);
  idx := GImgCache.IndexOf(key);
  if idx >= 0 then
    Exit(TTyBitmap(GImgCache.Objects[idx]));
  Result := ResampledImage(APicture, APicture.Width * AScale, APicture.Height * AScale);
  GImgCache.AddObject(key, Result);
end;

{ ============================================================================================ }
{ THE SVG PATH GRAMMAR (bgrapath.pas 2230-2416 TBGRAPath.addPath, 974-1016 SvgArcTo, 2771-3095
  the TBGRAPath elements it makes, 3097-3135 copyTo; bgracanvas2d.pas 2527-2544 addPath): the
  path data parsed into TBGRAPath's elements, which then go to the raster as BGRA's canvas
  receives them, or give the path's bounds (1647-1708 GetBounds). }

type
  TSvgKind = (skMove, skLine, skClose, skQuad, skCubic, skArc);
  TSvgEl = record
    Kind: TSvgKind;
    X, Y: Double;               // the point: move, line, close (the sub-path's start); the end
    SX, SY: Double;             // quad, cubic: the start
    C1X, C1Y, C2X, C2Y: Double; // quad: C1; cubic: C1, C2
    CX, CY, RX, RY, XAngle, StartAngle, EndAngle: Double;  // arc (TArcDef)
    Anticlockwise: Boolean;
  end;
  TSvgEls = array of TSvgEl;

  TSvgPt = record
    X, Y: Double;
    Defined: Boolean;
  end;

  { TBGRAPath with an identity matrix, as SetSvgString builds it }
  TSvgBuilder = record
    Els: TSvgEls;
    Count: Integer;
    Last, SubStart, Expected: TSvgPt;
    LastKind: Integer;          // -1 none, else Ord(TSvgKind)
    procedure Init;
    procedure Add(const AEl: TSvgEl);
    procedure MoveTo(AX, AY: Double);
    procedure LineTo(AX, AY: Double);
    procedure ClosePath;
    procedure QuadFrom(AC1X, AC1Y, AX, AY: Double);
    procedure QuadTo(AC1X, AC1Y, AX, AY: Double);
    procedure CubicFrom(AC1X, AC1Y, AC2X, AC2Y, AX, AY: Double);
    procedure CubicTo(AC1X, AC1Y, AC2X, AC2Y, AX, AY: Double);
    procedure SmoothCubicTo(AC2X, AC2Y, AX, AY: Double);
    procedure SmoothQuadTo(AX, AY: Double);
    procedure ArcDef(ACX, ACY, ARX, ARY, AXAngle, AStart, AEnd: Double; AAnticlockwise: Boolean);
    procedure SvgArcTo(ARX, ARY, AXAngle: Double; ALargeArc, AAnticlockwise: Boolean;
      AX, AY: Double);
  end;

function SvgPt(AX, AY: Double): TSvgPt;
begin
  Result.X := AX;
  Result.Y := AY;
  Result.Defined := True;
end;

function SvgNoPt: TSvgPt;
begin
  Result.X := 0;
  Result.Y := 0;
  Result.Defined := False;
end;

procedure TSvgBuilder.Init;
begin
  Els := nil;
  Count := 0;
  Last := SvgNoPt;
  SubStart := SvgNoPt;
  Expected := SvgNoPt;
  LastKind := -1;
end;

procedure TSvgBuilder.Add(const AEl: TSvgEl);
begin
  if Count >= Length(Els) then SetLength(Els, Count * 2 + 8);
  Els[Count] := AEl;
  Inc(Count);
  LastKind := Ord(AEl.Kind);
end;

procedure TSvgBuilder.MoveTo(AX, AY: Double);
var
  el: TSvgEl;
begin
  if LastKind = Ord(skMove) then
  begin
    Els[Count - 1].X := AX;
    Els[Count - 1].Y := AY;
  end
  else
  begin
    el := Default(TSvgEl);
    el.Kind := skMove;
    el.X := AX;
    el.Y := AY;
    Add(el);
  end;
  Last := SvgPt(AX, AY);
  SubStart := Last;
end;

procedure TSvgBuilder.LineTo(AX, AY: Double);
var
  el: TSvgEl;
begin
  if not Last.Defined then
  begin
    MoveTo(AX, AY);
    Exit;
  end;
  if (AX <> Last.X) or (AY <> Last.Y) then
  begin
    el := Default(TSvgEl);
    el.Kind := skLine;
    el.X := AX;
    el.Y := AY;
    Add(el);
  end;
  Last := SvgPt(AX, AY);
end;

procedure TSvgBuilder.ClosePath;
var
  el: TSvgEl;
begin
  if (LastKind = -1) or (LastKind = Ord(skClose)) then Exit;
  el := Default(TSvgEl);
  el.Kind := skClose;
  el.X := SubStart.X;
  el.Y := SubStart.Y;
  Add(el);
  Last := SubStart;
end;

{ QuadraticCurveFromTransformed }
procedure TSvgBuilder.QuadFrom(AC1X, AC1Y, AX, AY: Double);
var
  el: TSvgEl;
begin
  el := Default(TSvgEl);
  el.Kind := skQuad;
  el.SX := Last.X;
  el.SY := Last.Y;
  el.C1X := AC1X;
  el.C1Y := AC1Y;
  el.X := AX;
  el.Y := AY;
  Add(el);
  Last := SvgPt(AX, AY);
  Expected := SvgPt(AX + (AX - AC1X), AY + (AY - AC1Y));
end;

procedure TSvgBuilder.QuadTo(AC1X, AC1Y, AX, AY: Double);
begin
  if Last.Defined then
    QuadFrom(AC1X, AC1Y, AX, AY)
  else
  begin
    LineTo(AX, AY);
    Expected := SvgPt(AX + (AX - AC1X), AY + (AY - AC1Y));
  end;
end;

{ BezierCurveFromTransformed }
procedure TSvgBuilder.CubicFrom(AC1X, AC1Y, AC2X, AC2Y, AX, AY: Double);
var
  el: TSvgEl;
begin
  el := Default(TSvgEl);
  el.Kind := skCubic;
  el.SX := Last.X;
  el.SY := Last.Y;
  el.C1X := AC1X;
  el.C1Y := AC1Y;
  el.C2X := AC2X;
  el.C2Y := AC2Y;
  el.X := AX;
  el.Y := AY;
  Add(el);
  Last := SvgPt(AX, AY);
  Expected := SvgPt(AX + (AX - AC2X), AY + (AY - AC2Y));
end;

procedure TSvgBuilder.CubicTo(AC1X, AC1Y, AC2X, AC2Y, AX, AY: Double);
begin
  if not Last.Defined then MoveTo(AC1X, AC1Y);
  CubicFrom(AC1X, AC1Y, AC2X, AC2Y, AX, AY);
end;

procedure TSvgBuilder.SmoothCubicTo(AC2X, AC2Y, AX, AY: Double);
begin
  if (LastKind = Ord(skCubic)) and Expected.Defined then
    CubicFrom(Expected.X, Expected.Y, AC2X, AC2Y, AX, AY)
  else if Last.Defined then
    CubicFrom(Last.X, Last.Y, AC2X, AC2Y, AX, AY)
  else
    CubicTo(AC2X, AC2Y, AC2X, AC2Y, AX, AY);
end;

procedure TSvgBuilder.SmoothQuadTo(AX, AY: Double);
begin
  if (LastKind = Ord(skQuad)) and Expected.Defined then
    QuadFrom(Expected.X, Expected.Y, AX, AY)
  else if Last.Defined then
    QuadFrom(Last.X, Last.Y, AX, AY)
  else
    QuadTo(AX, AY, AX, AY);
end;

{ ArcStartPoint / ArcEndPoint (1018-1028): the ellipse's point at AAngle (clockwise radians) }
procedure ArcPoint(ACX, ACY, ARX, ARY, AXAngle, AAngle: Double; out AX, AY: Double);
var
  ux, uy: Double;
begin
  ux := Cos(AAngle) * ARX;
  uy := Sin(AAngle) * ARY;
  AX := Cos(AXAngle) * ux - Sin(AXAngle) * uy + ACX;
  AY := Sin(AXAngle) * ux + Cos(AXAngle) * uy + ACY;
end;

{ TBGRAPath.arc(TArcDef) (3054-3074) }
procedure TSvgBuilder.ArcDef(ACX, ACY, ARX, ARY, AXAngle, AStart, AEnd: Double;
  AAnticlockwise: Boolean);
var
  el: TSvgEl;
  x, y: Double;
begin
  if (ARX = 0) and (ARY = 0) then
  begin
    LineTo(ACX, ACY);
    Exit;
  end;
  if not Last.Defined then
  begin
    ArcPoint(ACX, ACY, ARX, ARY, AXAngle, AStart, x, y);
    MoveTo(x, y);
  end;
  el := Default(TSvgEl);
  el.Kind := skArc;
  el.CX := ACX;
  el.CY := ACY;
  el.RX := ARX;
  el.RY := ARY;
  el.XAngle := AXAngle;
  el.StartAngle := AStart;
  el.EndAngle := AEnd;
  el.Anticlockwise := AAnticlockwise;
  ArcPoint(ACX, ACY, ARX, ARY, AXAngle, AEnd, x, y);
  el.X := x;
  el.Y := y;
  Add(el);
  Last := SvgPt(x, y);
end;

{ TBGRAPath.arcTo(rx, ry, xAngleRadCW, largeArc, anticlockwise, x, y) (3088-3095) with
  SvgArcTo (974-1016) }
procedure TSvgBuilder.SvgArcTo(ARX, ARY, AXAngle: Double; ALargeArc, AAnticlockwise: Boolean;
  AX, AY: Double);
var
  hx, hy, px, py, lambda, cross1, cross2, k, cpx, cpy, cx, cy, sa, ea: Double;
begin
  if not Last.Defined then
  begin
    MoveTo(AX, AY);
    Exit;
  end;
  if (ARX = 0) or (ARY = 0) or ((Last.X = AX) and (Last.Y = AY)) then
  begin
    ArcDef(AX, AY, 0, 0, 0, 0, 0, False);
    Exit;
  end;
  { p0p := AffineMatrixRotationRad(xAngle) * ((p0 - p1) * 0.5) }
  hx := (Last.X - AX) * 0.5;
  hy := (Last.Y - AY) * 0.5;
  px := Cos(AXAngle) * hx + Sin(AXAngle) * hy;
  py := -Sin(AXAngle) * hx + Cos(AXAngle) * hy;
  lambda := Sqr(px / ARX) + Sqr(py / ARY);
  if lambda > 1 then
  begin
    lambda := Sqrt(lambda);
    ARX := ARX * lambda;
    ARY := ARY * lambda;
  end;
  cross2 := Sqr(ARX * py) + Sqr(ARY * px);
  cross1 := Sqr(ARX * ARY);
  if cross1 <= cross2 then
  begin
    cpx := 0;
    cpy := 0;
  end
  else
  begin
    k := Sqrt((cross1 - cross2) / cross2);
    cpx := k * (ARX * py / ARY);
    cpy := k * (-ARY * px / ARX);
  end;
  if ALargeArc <> AAnticlockwise then
  begin
    cpx := -cpx;
    cpy := -cpy;
  end;
  { centre := AffineMatrixRotationRad(-xAngle) * cp + (p0 + p1) * 0.5 }
  cx := Cos(AXAngle) * cpx - Sin(AXAngle) * cpy + (Last.X + AX) * 0.5;
  cy := Sin(AXAngle) * cpx + Cos(AXAngle) * cpy + (Last.Y + AY) * 0.5;
  sa := ArcTan2((py - cpy) / ARY, (px - cpx) / ARX);
  ea := ArcTan2((-py - cpy) / ARY, (-px - cpx) / ARX);
  ArcDef(cx, cy, ARX, ARY, AXAngle, sa, ea, AAnticlockwise);
end;

{ TBGRAPath.addPath(string) (2230-2416) }
function ParseSvgPath(const AData: string): TSvgEls;
var
  b: TSvgBuilder;
  p: Integer;
  numberError: Boolean;
  lastCoord, startCoord: TSvgPt;
  command, implicitCommand, up: Char;
  relative, largeArc, anticlockwise: Boolean;
  c1, c2, p1: TSvgPt;
  rx, ry, xAngle: Double;

  function IsSpace(C: Char): Boolean;
  begin
    Result := (Ord(C) <= 32) or (C = ',');
  end;

  function IsDigit(C: Char): Boolean;
  begin
    Result := (C >= '0') and (C <= '9');
  end;

  procedure ParseFloatInternal(var ADecimal: Boolean);
  begin
    if (p <= Length(AData)) and ((AData[p] = '+') or (AData[p] = '-')) then Inc(p);
    ADecimal := False;
    while (p <= Length(AData)) and (IsDigit(AData[p]) or (AData[p] = '.')) do
    begin
      if AData[p] = '.' then
      begin
        if ADecimal then Break;
        ADecimal := True;
      end;
      Inc(p);
    end;
  end;

  function ParseFloat: Double;
  var
    numberStart: Integer;
    decimal: Boolean;
    s: string;
    v: Double;
    fs: TFormatSettings;
    sg: Single;
  begin
    while (p <= Length(AData)) and IsSpace(AData[p]) do Inc(p);
    numberStart := p;
    ParseFloatInternal(decimal);
    if (p <= Length(AData)) and ((AData[p] = 'e') or (AData[p] = 'E')) then
    begin
      Inc(p);
      ParseFloatInternal(decimal);
    end;
    s := Copy(AData, numberStart, p - numberStart);
    fs := TFormatSettings.Invariant;
    if (s = '') or not TryStrToFloat(s, v, fs) then
    begin
      numberError := True;
      v := 0;
    end;
    { BGRA reads a number into a Single }
    sg := v;
    Result := sg;
  end;

  function ParseCoord(ARelative: Boolean): TSvgPt;
  begin
    Result.X := ParseFloat;
    Result.Y := ParseFloat;
    Result.Defined := True;
    if ARelative and lastCoord.Defined then
    begin
      Result.X := Result.X + lastCoord.X;
      Result.Y := Result.Y + lastCoord.Y;
    end;
    if not lastCoord.Defined then startCoord := Result;
  end;

begin
  b.Init;
  lastCoord := SvgNoPt;
  startCoord := SvgNoPt;
  p := 1;
  implicitCommand := #0;
  while p <= Length(AData) do
  begin
    command := AData[p];
    if (IsDigit(command) or (command = '.') or (command = '+') or (command = '-'))
      and (implicitCommand <> #0) then
      command := implicitCommand
    else
      Inc(p);
    relative := (command >= 'a') and (command <= 'z');
    up := UpCase(command);
    numberError := False;
    if (up = 'L') or (up = 'H') or (up = 'V') or (up = 'C') or (up = 'S') or (up = 'Q')
      or (up = 'T') or (up = 'A') then
      implicitCommand := command;
    case up of
      'Z':
        begin
          b.ClosePath;
          implicitCommand := #0;
          lastCoord := startCoord;
        end;
      'M':
        begin
          p1 := ParseCoord(relative);
          if not numberError then
          begin
            b.MoveTo(p1.X, p1.Y);
            lastCoord := p1;
            startCoord := p1;
          end;
          if relative then implicitCommand := 'l' else implicitCommand := 'L';
        end;
      'L':
        begin
          p1 := ParseCoord(relative);
          if not numberError then
          begin
            b.LineTo(p1.X, p1.Y);
            lastCoord := p1;
          end;
        end;
      'H', 'V':
        begin
          if lastCoord.Defined then
          begin
            p1 := lastCoord;
            if up = 'H' then
            begin
              if relative then p1.X := p1.X + ParseFloat else p1.X := ParseFloat;
            end
            else if relative then p1.Y := p1.Y + ParseFloat
            else p1.Y := ParseFloat;
          end
          else
          begin
            if up = 'H' then p1 := SvgPt(ParseFloat, 0) else p1 := SvgPt(0, ParseFloat);
            lastCoord := p1;
            startCoord := p1;
          end;
          if not numberError then
          begin
            b.LineTo(p1.X, p1.Y);
            lastCoord := p1;
          end;
        end;
      'C':
        begin
          c1 := ParseCoord(relative);
          c2 := ParseCoord(relative);
          p1 := ParseCoord(relative);
          if not numberError then
          begin
            b.CubicTo(c1.X, c1.Y, c2.X, c2.Y, p1.X, p1.Y);
            lastCoord := p1;
          end;
        end;
      'S':
        begin
          c2 := ParseCoord(relative);
          p1 := ParseCoord(relative);
          if not numberError then
          begin
            b.SmoothCubicTo(c2.X, c2.Y, p1.X, p1.Y);
            lastCoord := p1;
          end;
        end;
      'Q':
        begin
          c1 := ParseCoord(relative);
          p1 := ParseCoord(relative);
          if not numberError then
          begin
            b.QuadTo(c1.X, c1.Y, p1.X, p1.Y);
            lastCoord := p1;
          end;
        end;
      'T':
        begin
          p1 := ParseCoord(relative);
          if not numberError then
          begin
            b.SmoothQuadTo(p1.X, p1.Y);
            lastCoord := p1;
          end;
        end;
      'A':
        begin
          rx := ParseFloat;
          ry := ParseFloat;
          xAngle := ParseFloat * cPiDouble / 180;
          largeArc := ParseFloat <> 0;
          anticlockwise := ParseFloat = 0;
          p1 := ParseCoord(relative);
          if not numberError then
          begin
            b.SvgArcTo(rx, ry, xAngle, largeArc, anticlockwise, p1.X, p1.Y);
            lastCoord := p1;
          end;
        end;
    end;
  end;
  Result := Copy(b.Els, 0, b.Count);
end;

{ the elements onto the raster (copyTo, as BGRA's canvas receives them) }
procedure EmitSvgPath(ARaster: TTyRaster; const AEls: TSvgEls);
var
  i: Integer;
  e: TSvgEl;
begin
  for i := 0 to High(AEls) do
  begin
    e := AEls[i];
    case e.Kind of
      skMove: ARaster.MoveTo(e.X, e.Y);
      skLine: ARaster.LineTo(e.X, e.Y);
      skClose: ARaster.ClosePath;
      skQuad: ARaster.QuadraticCurveTo(e.C1X, e.C1Y, e.X, e.Y);
      skCubic: ARaster.BezierCurveTo(e.C1X, e.C1Y, e.C2X, e.C2Y, e.X, e.Y);
      skArc: ARaster.ArcEllipse(e.CX, e.CY, e.RX, e.RY, e.XAngle, e.StartAngle, e.EndAngle,
        e.Anticlockwise);
    end;
  end;
end;

procedure BoundsInclude(var AEmpty: Boolean; var AX0, AY0, AX1, AY1: Double; AX, AY: Double);
begin
  if AEmpty then
  begin
    AX0 := AX; AX1 := AX; AY0 := AY; AY1 := AY;
    AEmpty := False;
    Exit;
  end;
  if AX < AX0 then AX0 := AX;
  if AX > AX1 then AX1 := AX;
  if AY < AY0 then AY0 := AY;
  if AY > AY1 then AY1 := AY;
end;

{ the extremes of one coordinate of a cubic curve (BGRA's TCubicBezierCurve.GetBounds): the ends
  and where the derivative is nought }
procedure CubicExtremes(A, B, C, D: Double; var ALo, AHi: Double);
var
  qa, qb, qc, disc, t, s: Double;
  k: Integer;

  procedure Take(AT: Double);
  var
    u, v: Double;
  begin
    if (AT <= 0) or (AT >= 1) then Exit;
    u := 1 - AT;
    v := u * u * u * A + 3 * u * u * AT * B + 3 * u * AT * AT * C + AT * AT * AT * D;
    if v < ALo then ALo := v;
    if v > AHi then AHi := v;
  end;

begin
  qa := -A + 3 * B - 3 * C + D;
  qb := 2 * (A - 2 * B + C);
  qc := B - A;
  if Abs(qa) < 1E-12 then
  begin
    if Abs(qb) > 1E-12 then Take(-qc / qb);
    Exit;
  end;
  disc := qb * qb - 4 * qa * qc;
  if disc < 0 then Exit;
  s := Sqrt(disc);
  for k := 0 to 1 do
  begin
    if k = 0 then t := (-qb + s) / (2 * qa) else t := (-qb - s) / (2 * qa);
    Take(t);
  end;
end;

procedure QuadExtremes(A, B, C: Double; var ALo, AHi: Double);
var
  den, t, u, v: Double;
begin
  den := A - 2 * B + C;
  if Abs(den) < 1E-12 then Exit;
  t := (A - B) / den;
  if (t <= 0) or (t >= 1) then Exit;
  u := 1 - t;
  v := u * u * A + 2 * u * t * B + t * t * C;
  if v < ALo then ALo := v;
  if v > AHi then AHi := v;
end;

{ GetBounds: the points, the curves' extremes, the arcs' flattened points }
function SvgBounds(const AEls: TSvgEls; out AX0, AY0, AX1, AY1: Double): Boolean;
var
  i, k, n: Integer;
  empty: Boolean;
  lo, hi, sweep, a, ax, ay: Double;
  e: TSvgEl;
begin
  empty := True;
  AX0 := 0; AY0 := 0; AX1 := 0; AY1 := 0;
  for i := 0 to High(AEls) do
  begin
    e := AEls[i];
    case e.Kind of
      skMove, skLine, skClose:
        BoundsInclude(empty, AX0, AY0, AX1, AY1, e.X, e.Y);
      skQuad, skCubic:
        begin
          BoundsInclude(empty, AX0, AY0, AX1, AY1, e.SX, e.SY);
          BoundsInclude(empty, AX0, AY0, AX1, AY1, e.X, e.Y);
          lo := AX0; hi := AX1;
          if e.Kind = skCubic then CubicExtremes(e.SX, e.C1X, e.C2X, e.X, lo, hi)
          else QuadExtremes(e.SX, e.C1X, e.X, lo, hi);
          AX0 := lo; AX1 := hi;
          lo := AY0; hi := AY1;
          if e.Kind = skCubic then CubicExtremes(e.SY, e.C1Y, e.C2Y, e.Y, lo, hi)
          else QuadExtremes(e.SY, e.C1Y, e.Y, lo, hi);
          AY0 := lo; AY1 := hi;
        end;
      skArc:
        begin
          { the swept angle, clockwise from StartAngle (anticlockwise: back from it); equal
            angles the whole ellipse, as BGRA's ComputeArc65536 }
          if e.Anticlockwise then sweep := e.StartAngle - e.EndAngle
          else sweep := e.EndAngle - e.StartAngle;
          sweep := sweep - Floor(sweep / (2 * cPiDouble)) * 2 * cPiDouble;
          if sweep = 0 then sweep := 2 * cPiDouble;
          if e.Anticlockwise then sweep := -sweep;
          n := 256;
          for k := 0 to n do
          begin
            a := e.StartAngle + sweep * k / n;
            ArcPoint(e.CX, e.CY, e.RX, e.RY, e.XAngle, a, ax, ay);
            BoundsInclude(empty, AX0, AY0, AX1, AY1, ax, ay);
          end;
        end;
    end;
  end;
  Result := not empty;
end;

{ ============================================================================================ }
{ TTyPainter }

constructor TTyPainter.Create;
begin
  inherited Create;
  FScale := 1;
end;

destructor TTyPainter.Destroy;
begin
  inherited Destroy;
end;

{ 3084-3115 BeginPaintScaled and 3123-3168 BeginPaintOnScaled: what both do before the bitmap }
procedure TTyPainter.StartFrame(ACanvas: TObject; const ARect: TRect; APPI: Integer;
  const AScale: TTyCanvasScale; ARightToLeft: Boolean);
begin
  FTarget := CanvasTarget(ACanvas);
  FVecDash := nil;
  FVecDashStack := nil;
  FVecDashOffset := 0;
  FVecDashOffsetStack := nil;
  FPathOpen := False;
  FCanvas := ACanvas;
  FRect := ARect;
  FRightToLeft := ARightToLeft;
  if APPI <= 0 then FPPI := 96 else FPPI := APPI;
  FLayoutPPI := FPPI;
  FScale := AScale.Scale;
  if FScale < 1 then FScale := 1;
  FDeviceUnits := AScale.DeviceUnits;
  FRasterDepth := 0;
  Opacity := 1.0;
  OpacityBase := 0;
end;

procedure TTyPainter.BeginPaint(ACanvas: TObject; const ARect: TRect; APPI: Integer;
  ARightToLeft: Boolean);
begin
  BeginPaintScaled(ACanvas, ARect, APPI, TyCanvasDeviceScale(ACanvas), ARightToLeft);
end;

procedure TTyPainter.BeginPaintScaled(ACanvas: TObject; const ARect: TRect; APPI: Integer;
  const AScale: TTyCanvasScale; ARightToLeft: Boolean);
begin
  StartFrame(ACanvas, ARect, APPI, AScale, ARightToLeft);
  FBmp := TTyBitmap.Create((ARect.Right - ARect.Left) * FScale,
    (ARect.Bottom - ARect.Top) * FScale);
  FOwnsBmp := True;
  FKeptC2D := False;
  FBmp.Fill(TyPixelTransparent);
  FRaster := TyRasterOf(FBmp);
  if FScale > 1 then PresetCanvas2D;
end;

procedure TTyPainter.BeginPaintOn(ACanvas: TObject; const ARect: TRect; APPI: Integer;
  ABmp: TTyBitmap; ARightToLeft: Boolean);
begin
  BeginPaintOnScaled(ACanvas, ARect, APPI, ABmp, TyCanvasDeviceScale(ACanvas), ARightToLeft);
end;

procedure TTyPainter.BeginPaintOnScaled(ACanvas: TObject; const ARect: TRect; APPI: Integer;
  ABmp: TTyBitmap; const AScale: TTyCanvasScale; ARightToLeft: Boolean);
var
  w, h: Integer;
begin
  StartFrame(ACanvas, ARect, APPI, AScale, ARightToLeft);
  FBmp := ABmp;
  { not cleared: the last frame's pixels are what is reused; a bitmap smaller than the raster
    rect grows, a larger one keeps its size and its pixels }
  w := (ARect.Right - ARect.Left) * FScale;
  h := (ARect.Bottom - ARect.Top) * FScale;
  if (FBmp <> nil) and ((FBmp.Width < w) or (FBmp.Height < h)) then
    FBmp.SetSize(Max(FBmp.Width, w), Max(FBmp.Height, h));
  FOwnsBmp := False;
  FRaster := TyRasterOf(FBmp);
  { the surface outlives the frame and its canvas keeps its transforms: note them for EndPaint }
  FKeptC2D := (FBmp <> nil) and (FScale > 1);
  if FKeptC2D then
  begin
    FKeptMatrix := FRaster.CurrentMatrix;
    FKeptStrokeMatrix := FRaster.StrokeMatrix;
    PresetCanvas2D;
  end;
end;

{ 3170-3179 }
procedure TTyPainter.PresetCanvas2D;
begin
  FRaster.ResetTransform;
  FRaster.Scale(FScale, FScale);
  FRaster.StrokeResetTransform;
  FRaster.StrokeScale(FScale, FScale);
end;

{ 3181-3187 }
procedure TTyPainter.BlitScaled(ABmp: TTyBitmap; AOpaque: Boolean);
begin
  if FDeviceUnits then
    FTarget.Draw(FCanvas, ABmp, FRect.Left * FScale, FRect.Top * FScale, AOpaque)
  else
    FTarget.Draw(FCanvas, ABmp, FRect, AOpaque);
end;

function TTyPainter.GetRasterPPI: Integer;
begin
  Result := FLayoutPPI * FScale;
end;

function TTyPainter.Dev(AValue: Integer): Integer;
begin
  Result := AValue * FScale;
end;

function TTyPainter.Dev(const ARect: TRect): TRect;
begin
  Result := Rect(ARect.Left * FScale, ARect.Top * FScale, ARect.Right * FScale,
    ARect.Bottom * FScale);
end;

function TTyPainter.Dev(const APoint: TPoint): TPoint;
begin
  Result := Point(APoint.X * FScale, APoint.Y * FScale);
end;

{ 3209-3224 }
function TTyPainter.RasterEnter: Boolean;
begin
  Inc(FRasterDepth);
  Result := (FRasterDepth = 1) and (FScale > 1);
  if Result then FPPI := FLayoutPPI * FScale;
end;

procedure TTyPainter.RasterLeave;
begin
  Dec(FRasterDepth);
  if FRasterDepth <= 0 then
  begin
    FRasterDepth := 0;
    FPPI := FLayoutPPI;
  end;
end;

procedure TTyPainter.EndPaint;
var
  baseBmp, layer: TTyBitmap;
  c: TTyPixel;
  rw, rh: Integer;
  partOnly: Boolean;
begin
  if FKeptC2D then
  begin
    FKeptC2D := False;
    if FRaster <> nil then
    begin
      FRaster.CurrentMatrix := FKeptMatrix;
      FRaster.StrokeMatrix := FKeptStrokeMatrix;
    end;
  end;
  if Assigned(FBmp) then
  begin
    layer := FBmp;
    rw := (FRect.Right - FRect.Left) * FScale;
    rh := (FRect.Bottom - FRect.Top) * FScale;
    partOnly := Assigned(FCanvas) and (not FOwnsBmp) and ((FBmp.Width > rw) or (FBmp.Height > rh));
    if partOnly then
    begin
      layer := TTyBitmap.Create(rw, rh);
      layer.PutImage(0, 0, FBmp, tydmSet);
    end;
    try
      if Assigned(FCanvas) then
      begin
        if (Opacity < 1.0) and (TyAlphaOf(OpacityBase) > 0) then
        begin
          { dim toward an opaque base colour (3363-3389) }
          c := TyColorToBGRA(OpacityBase);
          c.alpha := 255;
          baseBmp := TTyBitmap.Create(layer.Width, layer.Height, c);
          try
            if FScale = 1 then
              FTarget.Draw(FCanvas, baseBmp, FRect.Left, FRect.Top, True)
            else
              BlitScaled(baseBmp, True);
          finally
            baseBmp.Free;
          end;
          layer.ApplyGlobalOpacity(Round(Opacity * 255));
          if FScale = 1 then
            FTarget.Draw(FCanvas, layer, FRect.Left, FRect.Top, False)
          else
            BlitScaled(layer, False);
          if FOwnsBmp then FreeAndNil(FBmp) else FBmp := nil;
          FRaster := nil;
          FScale := 1;
          Exit;
        end;
        if Opacity < 1.0 then
          layer.ApplyGlobalOpacity(Round(Opacity * 255));
        if FScale = 1 then
          FTarget.Draw(FCanvas, layer, FRect.Left, FRect.Top, False)
        else
          BlitScaled(layer, False);
      end;
    finally
      if partOnly then layer.Free;
    end;
    if FOwnsBmp then FreeAndNil(FBmp) else FBmp := nil;
  end;
  FRaster := nil;
  FScale := 1;
end;

function TTyPainter.Scale(ALogical: Integer): Integer;
begin
  Result := MulDiv(ALogical, FPPI, 96);
end;

function TTyPainter.Unscale(ADevice: Integer): Integer;
begin
  Result := MulDiv(ADevice, 96, FPPI);
end;

function TTyPainter.MeasureText(const AText, AFontName: string; AFontSizeLogical,
  AWeight: Integer): TSize;
begin
  Result := TSize.Create(0, 0);
  if FBmp = nil then Exit;
  Result := TyTextSize(TyTextFontOf(AFontName, AFontSizeLogical, AWeight, FPPI), AText);
end;

{ 3439-3455: the two ends of a themed gradient across ARect at an angle, in Single as the original }
procedure GradientEndpoints(const ARect: TRect; AAngleDeg: Single; out AX1, AY1, AX2,
  AY2: Single);
var
  rad, dx, dy, cx, cy, hw, hh, t: Single;
begin
  rad := AAngleDeg * cPiDouble / 180;
  dx := Cos(rad);
  dy := Sin(rad);
  cx := (ARect.Left + ARect.Right) / 2;
  cy := (ARect.Top + ARect.Bottom) / 2;
  hw := (ARect.Right - ARect.Left) / 2;
  hh := (ARect.Bottom - ARect.Top) / 2;
  t := Abs(dx) * hw + Abs(dy) * hh;
  AX1 := cx - dx * t;
  AY1 := cy - dy * t;
  AX2 := cx + dx * t;
  AY2 := cy + dy * t;
end;

procedure TTyPainter.FillBackground(const ARect: TRect; const AFill: TTyFill;
  ARadiusLogical: Integer; ABehindBorder: Boolean);
begin
  FillBackground(ARect, AFill, TyUniformCorners(ARadiusLogical), ABehindBorder);
end;

procedure TTyPainter.FillBackground(const ARect: TRect; const AFill: TTyFill;
  const ACorners: TTyCorners; ABehindBorder: Boolean);
var
  R: TRect;
begin
  if RasterEnter then R := Dev(ARect) else R := ARect;
  try
    FillBackgroundAt(R, AFill, ACorners, ABehindBorder);
  finally
    RasterLeave;
  end;
end;

{ 3490-3594 }
procedure TTyPainter.FillBackgroundAt(const ARect: TRect; const AFill: TTyFill;
  const ACorners: TTyCorners; ABehindBorder: Boolean);
var
  r, i: Integer;
  fl, ft, fr, fb, fr2: Single;
  sq: TRoundCorners;
  px: TTyPixel;
  gx1, gy1, gx2, gy2: Single;
  stops: array of TTyRasterStop;
  chrome: TTyRaster;
  paint: TTyRasterPaint;
begin
  if FBmp = nil then Exit;
  r := ACorners.TL;
  if ACorners.TR > r then r := ACorners.TR;
  if ACorners.BR > r then r := ACorners.BR;
  if ACorners.BL > r then r := ACorners.BL;
  r := Scale(r);
  r := TyClampRadiusPx(r, ARect.Right - ARect.Left, ARect.Bottom - ARect.Top);
  sq := SquareCorners(ACorners);
  { BGRA's pixel-centred coordinates }
  if ABehindBorder then
  begin
    fl := ARect.Left;  ft := ARect.Top;  fr := ARect.Right - 1;  fb := ARect.Bottom - 1;
    fr2 := r - 0.5;
    if fr2 < 0 then fr2 := 0;
  end
  else
  begin
    fl := ARect.Left - 0.5;  ft := ARect.Top - 0.5;  fr := ARect.Right - 0.5;
    fb := ARect.Bottom - 0.5;
    fr2 := r;
  end;
  case AFill.Kind of
    tfkSolid:
      begin
        px := TyColorToBGRA(AFill.Color);
        if r <= 0 then
          FBmp.FillRect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom, px,
            tydmDrawWithTransparency)
        else
          ChromeFillRoundRect(FBmp, fl, ft, fr, fb, fr2, fr2, sq, FRaster.Color(px));
      end;
    tfkNone: ;
    tfkLinearGradient:
      begin
        GradientEndpoints(ARect, AFill.GradAngleDeg, gx1, gy1, gx2, gy2);
        { plain sRGB both ways; the scanner's coordinates are pixel-centred (+ 0.5) }
        if TyGradientNeedsStops(AFill) then
        begin
          SetLength(stops, Length(AFill.GradStops));
          for i := 0 to High(AFill.GradStops) do
            stops[i] := TyRasterStop(AFill.GradStops[i].Pos,
              TyColorToBGRA(AFill.GradStops[i].Color));
        end
        else
        begin
          SetLength(stops, 2);
          stops[0] := TyRasterStop(0, TyColorToBGRA(AFill.GradFrom));
          stops[1] := TyRasterStop(1, TyColorToBGRA(AFill.GradTo));
        end;
        chrome := ChromeRaster(FBmp);
        try
          paint := chrome.LinearGradient(gx1 + 0.5, gy1 + 0.5, gx2 + 0.5, gy2 + 0.5, stops);
          if r <= 0 then
          begin
            chrome.BeginPath;
            chrome.Rect(ARect.Left, ARect.Top, ARect.Right - ARect.Left,
              ARect.Bottom - ARect.Top);
            chrome.SetFillPaint(paint);
            chrome.Fill(rfrNonZero);
          end;
        finally
          chrome.Free;
        end;
        if r > 0 then
          ChromeFillRoundRect(FBmp, fl, ft, fr, fb, fr2, fr2, sq, paint);
      end;
    tfkNineSlice: NineSlice(ARect, AFill.ImagePath, AFill.SliceInsets, AFill.SliceRepeat);
    tfkImage: DrawImageFill(ARect, AFill.ImagePath, AFill.ImageMode, AFill.Blur);
  end;
end;

procedure TTyPainter.StrokeBorder(const ARect: TRect; ARadiusLogical, AWidthLogical: Integer;
  AColor: TTyColor);
begin
  StrokeBorder(ARect, TyUniformCorners(ARadiusLogical), AWidthLogical, AColor);
end;

procedure TTyPainter.StrokeBorder(const ARect: TRect; const ACorners: TTyCorners;
  AWidthLogical: Integer; AColor: TTyColor);
var
  R: TRect;
begin
  if RasterEnter then R := Dev(ARect) else R := ARect;
  try
    StrokeBorderAt(R, ACorners, AWidthLogical, AColor);
  finally
    RasterLeave;
  end;
end;

{ 3756-3803 }
procedure TTyPainter.StrokeBorderAt(const ARect: TRect; const ACorners: TTyCorners;
  AWidthLogical: Integer; AColor: TTyColor);
var
  w, r: Integer;
  sq: TRoundCorners;
  half, rc: Single;
  px: TTyPixel;
  l, t, rr, b: Single;
begin
  if FBmp = nil then Exit;
  w := Scale(AWidthLogical);
  if w <= 0 then Exit;
  r := ACorners.TL;
  if ACorners.TR > r then r := ACorners.TR;
  if ACorners.BR > r then r := ACorners.BR;
  if ACorners.BL > r then r := ACorners.BL;
  r := Scale(r);
  sq := SquareCorners(ACorners);
  px := TyColorToBGRA(AColor);
  half := (w - 1) / 2;
  l := ARect.Left + half;
  t := ARect.Top + half;
  rr := ARect.Right - 1 - half;
  b := ARect.Bottom - 1 - half;
  r := TyClampRadiusPx(r, ARect.Right - ARect.Left, ARect.Bottom - ARect.Top);
  rc := r - w / 2;
  if r <= 0 then
  begin
    FBmp.FillRect(ARect.Left, ARect.Top, ARect.Right, ARect.Top + w, px, tydmDrawWithTransparency);
    FBmp.FillRect(ARect.Left, ARect.Bottom - w, ARect.Right, ARect.Bottom, px,
      tydmDrawWithTransparency);
    FBmp.FillRect(ARect.Left, ARect.Top + w, ARect.Left + w, ARect.Bottom - w, px,
      tydmDrawWithTransparency);
    FBmp.FillRect(ARect.Right - w, ARect.Top + w, ARect.Right, ARect.Bottom - w, px,
      tydmDrawWithTransparency);
  end
  else if rc <= 0 then
    ChromeRectBorder(FBmp, l, t, rr, b, px, w)
  else
    ChromeRoundRectBorder(FBmp, l, t, rr, b, rc, rc, px, w, sq);
end;

procedure TTyPainter.DropShadow(const ARect: TRect; ARadiusLogical: Integer; AColor: TTyColor;
  ABlurLogical: Integer; const AOffsetLogical: TPoint);
var
  R: TRect;
begin
  if RasterEnter then R := Dev(ARect) else R := ARect;
  try
    DropShadowAt(R, ARadiusLogical, AColor, ABlurLogical, AOffsetLogical);
  finally
    RasterLeave;
  end;
end;

{ 3934-4023, without the cache (the same bytes) }
{ 3922-4023. The original draws the shape on a bitmap the size of the layer and blurs all of it; here
  the bitmap is the part of the layer the blur can reach from the shape (the shape grown by three times
  the blur, kept inside the layer): every pixel the blur gives ink to has its whole window inside it, so
  the pixels are the same, and the work is the shadow's, not the layer's. Kept as the original keeps it
  (GShadowCache: by the layer's size, the rect, the radius, the blur and the colour, the ink part only;
  emptied whole past ShadowCacheMaxPixels). }
type
  TTyShadowEntry = class
    Bmp: TTyBitmap;
    Origin: TPoint;
    destructor Destroy; override;
  end;

destructor TTyShadowEntry.Destroy;
begin
  Bmp.Free;
  inherited Destroy;
end;

const
  ShadowCacheMaxPixels = 4 * 1024 * 1024;

var
  GShadowCache: TStringList = nil;
  GShadowCachePixels: Int64 = 0;

procedure ClearShadowCache;
begin
  if GShadowCache <> nil then GShadowCache.Clear;
  GShadowCachePixels := 0;
end;

{ the bounds of the pixels with alpha (BGRA's GetImageBounds); empty when none }
function InkBounds(ABmp: TTyBitmap): TRect;
var
  x, y, x0, y0, x1, y1: Integer;
  p: PTyPixel;
begin
  x0 := MaxInt; y0 := MaxInt; x1 := -1; y1 := -1;
  for y := 0 to ABmp.Height - 1 do
  begin
    p := ABmp.ScanLine[y];
    for x := 0 to ABmp.Width - 1 do
      if p[x].alpha <> 0 then
      begin
        if x < x0 then x0 := x;
        if x > x1 then x1 := x;
        if y < y0 then y0 := y;
        if y > y1 then y1 := y;
      end;
  end;
  if x1 < 0 then Result := Rect(0, 0, 0, 0) else Result := Rect(x0, y0, x1 + 1, y1 + 1);
end;

procedure TTyPainter.DropShadowAt(const ARect: TRect; ARadiusLogical: Integer; AColor: TTyColor;
  ABlurLogical: Integer; const AOffsetLogical: TPoint);
var
  r, blur, ox, oy, idx, reach: Integer;
  shadow, blurred: TTyBitmap;
  px: TTyPixel;
  sq: TRoundCorners;
  key: string;
  useCache: Boolean;
  entry: TTyShadowEntry;
  ink, area: TRect;
  sq2, cost: Int64;
begin
  if FBmp = nil then Exit;
  sq2 := Int64(FScale) * FScale;
  r := Scale(ARadiusLogical);
  r := TyClampRadiusPx(r, ARect.Right - ARect.Left, ARect.Bottom - ARect.Top);
  blur := Scale(ABlurLogical);
  ox := Scale(AOffsetLogical.X);
  oy := Scale(AOffsetLogical.Y);
  px := TyColorToBGRA(AColor);
  useCache := (TThread.CurrentThread.ThreadID = MainThreadID)
    and (Int64(FBmp.Width) * FBmp.Height <= ShadowCacheMaxPixels * sq2);
  key := '';
  if useCache then
  begin
    key := Format('%d,%d|%d,%d,%d,%d|%d|%d|%.2x%.2x%.2x%.2x', [FBmp.Width, FBmp.Height,
      ARect.Left, ARect.Top, ARect.Right, ARect.Bottom, r, blur,
      px.red, px.green, px.blue, px.alpha]);
    if GShadowCache <> nil then
    begin
      idx := GShadowCache.IndexOf(key);
      if idx >= 0 then
      begin
        entry := TTyShadowEntry(GShadowCache.Objects[idx]);
        if entry.Bmp <> nil then
          FBmp.PutImage(ox + entry.Origin.X, oy + entry.Origin.Y, entry.Bmp, tydmDrawWithTransparency);
        Exit;
      end;
    end;
  end;
  { the part of the layer the blur reaches from the shape: every pixel a pass of BlurFast computes lies
    within the sum of the passes' radii of the shape (the pyramid's: the blur; the four boxes': at most
    1.4 times it and 4) and its window within that again: twice the sum, which three times the blur and
    ten pixels is past }
  if blur > 0 then reach := 3 * blur + 10 else reach := 1;
  area := Rect(Max(0, ARect.Left - reach), Max(0, ARect.Top - reach),
    Min(FBmp.Width, ARect.Right + reach), Min(FBmp.Height, ARect.Bottom + reach));
  if (area.Right <= area.Left) or (area.Bottom <= area.Top) then Exit;
  shadow := TTyBitmap.Create(area.Right - area.Left, area.Bottom - area.Top, TyPixelTransparent);
  blurred := nil;
  try
    if r <= 0 then
      shadow.FillRect(ARect.Left - area.Left, ARect.Top - area.Top, ARect.Right - area.Left,
        ARect.Bottom - area.Top, px, tydmSet)
    else
    begin
      sq.SquareTL := False; sq.SquareTR := False; sq.SquareBR := False; sq.SquareBL := False;
      ChromeFillRoundRect(shadow, ARect.Left - area.Left, ARect.Top - area.Top, ARect.Right - 1 - area.Left,
        ARect.Bottom - 1 - area.Top, r, r, sq, FRaster.Color(px));
    end;
    if blur > 0 then
    begin
      blurred := BlurFast(shadow, blur);
      FBmp.PutImage(ox + area.Left, oy + area.Top, blurred, tydmDrawWithTransparency);
    end
    else
      FBmp.PutImage(ox + area.Left, oy + area.Top, shadow, tydmDrawWithTransparency);
    if useCache then
    begin
      if blurred = nil then
      begin
        blurred := shadow;
        shadow := nil;
      end;
      entry := TTyShadowEntry.Create;
      ink := InkBounds(blurred);
      if not IsRectEmpty(ink) then
      begin
        entry.Bmp := TTyBitmap.Create(ink.Right - ink.Left, ink.Bottom - ink.Top);
        entry.Bmp.PutImage(-ink.Left, -ink.Top, blurred, tydmSet);
        entry.Origin := Point(ink.Left + area.Left, ink.Top + area.Top);
      end;
      if GShadowCache = nil then
      begin
        GShadowCache := TStringList.Create;
        GShadowCache.Sorted := True;
        GShadowCache.Duplicates := dupError;
        GShadowCache.OwnsObjects := True;
      end;
      if entry.Bmp <> nil then
      begin
        cost := Int64(entry.Bmp.Width) * entry.Bmp.Height div sq2;
        if GShadowCachePixels + cost > ShadowCacheMaxPixels then
          ClearShadowCache;
        Inc(GShadowCachePixels, cost);
      end;
      GShadowCache.AddObject(key, entry);
    end;
  finally
    shadow.Free;
    blurred.Free;
  end;
end;

procedure TTyPainter.NineSlice(const ARect: TRect; const AImagePath: string;
  const AInsets: TRect; ATile: Boolean);
var
  R: TRect;
begin
  if RasterEnter then R := Dev(ARect) else R := ARect;
  try
    NineSliceAt(R, AImagePath, AInsets, ATile);
  finally
    RasterLeave;
  end;
end;

{ 4820-4861 }
procedure TTyPainter.BlitRegion(ASrc: TTyBitmap; const ASrcR, ADstR: TRect; ATile: Boolean);
var
  part: TTyBitmap;
  x, y: Integer;
  oldClip: TRect;
begin
  if (ASrcR.Right <= ASrcR.Left) or (ASrcR.Bottom <= ASrcR.Top) then Exit;
  if (ADstR.Right <= ADstR.Left) or (ADstR.Bottom <= ADstR.Top) then Exit;
  part := TTyBitmap.Create(ASrcR.Right - ASrcR.Left, ASrcR.Bottom - ASrcR.Top);
  try
    part.PutImagePart(0, 0, ASrc, ASrcR, tydmSet);
    if ATile and (part.Width > 0) and (part.Height > 0)
       and ((ADstR.Right - ADstR.Left > part.Width) or (ADstR.Bottom - ADstR.Top > part.Height)) then
    begin
      oldClip := FBmp.ClipRect;
      FBmp.ClipRect := ADstR;
      try
        y := ADstR.Top;
        while y < ADstR.Bottom do
        begin
          x := ADstR.Left;
          while x < ADstR.Right do
          begin
            FBmp.PutImage(x, y, part, tydmDrawWithTransparency);
            Inc(x, part.Width);
          end;
          Inc(y, part.Height);
        end;
      finally
        FBmp.ClipRect := oldClip;
      end;
    end
    else
      FBmp.StretchPutImage(ADstR, part, tydmDrawWithTransparency);
  finally
    part.Free;
  end;
end;

{ 4879-4932 }
procedure TTyPainter.NineSliceAt(const ARect: TRect; const AImagePath: string;
  const AInsets: TRect; ATile: Boolean);
var
  src: TTyBitmap;
  iw, ih, sl, st, sr, sb, dl, dt, dr, db, sxL, sxR, syT, syB: Integer;
begin
  if FBmp = nil then Exit;
  src := GetCachedImage(AImagePath, 0);
  if src = nil then Exit;
  sl := AInsets.Left;
  st := AInsets.Top;
  sr := AInsets.Right;
  sb := AInsets.Bottom;
  if FScale > 1 then
  begin
    src := GetCachedScaledImage(AImagePath, src, FScale);
    sl := sl * FScale;
    st := st * FScale;
    sr := sr * FScale;
    sb := sb * FScale;
  end;
  iw := src.Width;
  ih := src.Height;
  sxL := sl;
  sxR := iw - sr;
  syT := st;
  syB := ih - sb;
  dl := ARect.Left;
  dt := ARect.Top;
  dr := ARect.Right;
  db := ARect.Bottom;
  BlitRegion(src, Rect(0, 0, sxL, syT), Rect(dl, dt, dl + sl, dt + st), False);
  BlitRegion(src, Rect(sxL, 0, sxR, syT), Rect(dl + sl, dt, dr - sr, dt + st), ATile);
  BlitRegion(src, Rect(sxR, 0, iw, syT), Rect(dr - sr, dt, dr, dt + st), False);
  BlitRegion(src, Rect(0, syT, sxL, syB), Rect(dl, dt + st, dl + sl, db - sb), ATile);
  BlitRegion(src, Rect(sxL, syT, sxR, syB), Rect(dl + sl, dt + st, dr - sr, db - sb), ATile);
  BlitRegion(src, Rect(sxR, syT, iw, syB), Rect(dr - sr, dt + st, dr, db - sb), ATile);
  BlitRegion(src, Rect(0, syB, sxL, ih), Rect(dl, db - sb, dl + sl, db), False);
  BlitRegion(src, Rect(sxL, syB, sxR, ih), Rect(dl + sl, db - sb, dr - sr, db), ATile);
  BlitRegion(src, Rect(sxR, syB, iw, ih), Rect(dr - sr, db - sb, dr, db), False);
end;

procedure TTyPainter.DrawImageFill(const ARect: TRect; const AImagePath: string;
  AMode: TTyImageMode; ABlurLogical: Integer);
var
  R: TRect;
begin
  if RasterEnter then R := Dev(ARect) else R := ARect;
  try
    DrawImageFillAt(R, AImagePath, AMode, ABlurLogical);
  finally
    RasterLeave;
  end;
end;

{ 5359-5404 }
procedure TTyPainter.DrawImageFillAt(const ARect: TRect; const AImagePath: string;
  AMode: TTyImageMode; ABlurLogical: Integer);
var
  src: TTyBitmap;
  iw, ih, dw, dh, sw, sh, ox, oy: Integer;
  sc, scW, scH: Double;
  oldClip: TRect;
begin
  if FBmp = nil then Exit;
  src := GetCachedImage(AImagePath, MulDiv(ABlurLogical, FLayoutPPI, 96));
  if src = nil then Exit;
  iw := src.Width * FScale;
  ih := src.Height * FScale;
  dw := ARect.Right - ARect.Left;
  dh := ARect.Bottom - ARect.Top;
  if (iw <= 0) or (ih <= 0) or (dw <= 0) or (dh <= 0) then Exit;
  oldClip := FBmp.ClipRect;
  FBmp.ClipRect := ARect;
  try
    case AMode of
      timStretch:
        FBmp.StretchPutImage(ARect, src, tydmDrawWithTransparency);
      timCenter:
        if FScale = 1 then
          FBmp.PutImage(ARect.Left + (dw - iw) div 2, ARect.Top + (dh - ih) div 2, src,
            tydmDrawWithTransparency)
        else
          FBmp.StretchPutImage(Bounds(ARect.Left + (dw - iw) div 2,
            ARect.Top + (dh - ih) div 2, iw, ih), src, tydmDrawWithTransparency);
      timCover:
        begin
          scW := dw / iw;
          scH := dh / ih;
          if scW > scH then sc := scW else sc := scH;
          sw := Round(iw * sc);
          sh := Round(ih * sc);
          ox := ARect.Left + (dw - sw) div 2;
          oy := ARect.Top + (dh - sh) div 2;
          FBmp.StretchPutImage(Rect(ox, oy, ox + sw, oy + sh), src, tydmDrawWithTransparency);
        end;
    end;
  finally
    FBmp.ClipRect := oldClip;
  end;
end;

{ ---- text ---- }

{ 4080-4089 }
function TTyPainter.LineBoxHeight(const AFontName: string; AFontSizeLogical, AWeight,
  ALineHeightLogical: Integer): Integer;
begin
  if ALineHeightLogical > 0 then
    Result := Scale(ALineHeightLogical)
  else if FBmp <> nil then
    Result := TyTextSize(TyTextFontOf(AFontName, AFontSizeLogical, AWeight, FPPI), 'Ag').cy
  else
    Result := 0;
  if Result < 1 then Result := 1;
end;

procedure TTyPainter.DrawText(const ARect: TRect; const AText, AFontName: string;
  AFontSizeLogical, AWeight: Integer; AColor: TTyColor; AHAlign: TAlignment;
  AVAlign: TTextLayout; AEllipsis: Boolean; AMnemonicPos: Integer; ASmallCrisp: Boolean;
  AMultiLine: Boolean; ALineHeightLogical: Integer);
var
  R: TRect;
begin
  if RasterEnter then R := Dev(ARect) else R := ARect;
  try
    DrawTextAt(R, AText, AFontName, AFontSizeLogical, AWeight, AColor, AHAlign, AVAlign,
      AEllipsis, AMnemonicPos, ASmallCrisp, AMultiLine, ALineHeightLogical);
  finally
    RasterLeave;
  end;
end;

{ 4118-4181 }
procedure TTyPainter.DrawTextAt(const ARect: TRect; const AText, AFontName: string;
  AFontSizeLogical, AWeight: Integer; AColor: TTyColor; AHAlign: TAlignment;
  AVAlign: TTextLayout; AEllipsis: Boolean; AMnemonicPos: Integer; ASmallCrisp: Boolean;
  AMultiLine: Boolean; ALineHeightLogical: Integer);
var
  lines: TStringList;
  i, lineH, blockH, yOff, boxH: Integer;
  lineRect: TRect;
begin
  if FBmp = nil then Exit;
  if not AMultiLine then
  begin
    DrawTextLine(ARect, AText, AFontName, AFontSizeLogical, AWeight, AColor, AHAlign, AVAlign,
      AEllipsis, AMnemonicPos, ASmallCrisp);
    Exit;
  end;
  lines := TStringList.Create;
  try
    TySplitTextLines(AText, lines);
    if lines.Count <= 1 then
    begin
      DrawTextLine(ARect, AText, AFontName, AFontSizeLogical, AWeight, AColor, AHAlign, AVAlign,
        AEllipsis, AMnemonicPos, ASmallCrisp);
      Exit;
    end;
    lineH := LineBoxHeight(AFontName, AFontSizeLogical, AWeight, ALineHeightLogical);
    blockH := lines.Count * lineH;
    boxH := ARect.Bottom - ARect.Top;
    case AVAlign of
      tlCenter: yOff := (boxH - blockH) div 2;
      tlBottom: yOff := boxH - blockH;
    else
      yOff := 0;
    end;
    if yOff < 0 then yOff := 0;
    for i := 0 to lines.Count - 1 do
    begin
      lineRect := Rect(ARect.Left, ARect.Top + yOff + i * lineH,
        ARect.Right, ARect.Top + yOff + (i + 1) * lineH);
      if lineRect.Top >= ARect.Bottom then Break;
      DrawTextLine(lineRect, lines[i], AFontName, AFontSizeLogical, AWeight, AColor,
        AHAlign, tlCenter, AEllipsis, 0, ASmallCrisp);
    end;
  finally
    lines.Free;
  end;
end;

{ 4183-4274 }
procedure TTyPainter.DrawTextLine(const ARect: TRect; const AText, AFontName: string;
  AFontSizeLogical, AWeight: Integer; AColor: TTyColor; AHAlign: TAlignment;
  AVAlign: TTextLayout; AEllipsis: Boolean; AMnemonicPos: Integer; ASmallCrisp: Boolean);
var
  style: TTyTextStyle;
  s: string;
  full: TSize;
  px: TTyPixel;
  beforeW, charW, ux, uy, uth: Integer;
  rtl: Boolean;
  font: TTyTextFont;
  target: TTyTextTarget;
begin
  if FBmp = nil then Exit;
  AHAlign := BidiFlipAlignment(AHAlign, FRightToLeft);
  rtl := TyTextHasRTL(AText);
  px := TyColorToBGRA(AColor);
  font := TyTextFontOf(AFontName, AFontSizeLogical, AWeight, FPPI);
  s := AText;
  if AEllipsis then
    s := TyEllipsisFit(font, AText, ARect.Right - ARect.Left);
  if rtl then
  begin
    if s = AText then
      DrawTextLineBidi(ARect, s, font, AColor, AHAlign, AVAlign, AMnemonicPos)
    else
      DrawTextLineBidi(ARect, s, font, AColor, AHAlign, AVAlign, 0);
    Exit;
  end;
  if not BitmapTextTarget(FBmp, target) then Exit;
  style := TyTextStyle(AHAlign, TTyTextLayout(Ord(AVAlign)), True);
  TyTextRect(target, ARect, ARect.Left, ARect.Top, s, font, InkOf(AColor), style);
  if (AMnemonicPos >= 1) and (AMnemonicPos <= Length(s)) and (s = AText) then
  begin
    full := TyTextSize(font, s);
    beforeW := TyTextSize(font, Copy(s, 1, AMnemonicPos - 1)).cx;
    charW := TyTextSize(font, Copy(s, AMnemonicPos, 1)).cx;
    case AHAlign of
      taCenter: ux := ARect.Left + ((ARect.Right - ARect.Left) - full.cx) div 2;
      taRightJustify: ux := ARect.Right - full.cx;
    else
      ux := ARect.Left;
    end;
    Inc(ux, beforeW);
    case AVAlign of
      tlTop: uy := ARect.Top + full.cy;
      tlBottom: uy := ARect.Bottom;
    else
      uy := ARect.Top + ((ARect.Bottom - ARect.Top) + full.cy) div 2;
    end;
    uth := Scale(1);
    if uth < 1 then uth := 1;
    Dec(uy, uth);
    FBmp.FillRect(ux, uy, ux + charW, uy + uth, px, tydmDrawWithTransparency);
  end;
end;

{ 4361-4405: the parts of the caption's bidi layout, within ARect; the mnemonic underline under
  the code point the layout put it on (BidiCharSpan 4329-4359, in TTyBidiLayout.CharSpan) }
procedure TTyPainter.DrawTextLineBidi(const ARect: TRect; const AText: string;
  const AFont: TTyTextFont; AColor: TTyColor; AHAlign: TAlignment; AVAlign: TTextLayout;
  AMnemonicPos: Integer);
var
  lay: TTyBidiLayout;
  target: TTyTextTarget;
  oldClip: TRect;
  ux, uy, uth, uw, cp: Integer;
  x1, x2, bottom, t: Single;
begin
  lay := BuildLineLayout(ARect, AText, AFont, AHAlign, AVAlign);
  if lay = nil then Exit;
  try
    oldClip := FBmp.ClipRect;
    FBmp.ClipRect := TRect.Intersect(oldClip, ARect);
    try
      if BitmapTextTarget(FBmp, target) then
        lay.DrawText(target, InkOf(AColor));
      if (AMnemonicPos >= 1) and (AMnemonicPos <= Length(AText)) then
      begin
        cp := TTyBidiLayout.CodePointCount(AText, AMnemonicPos - 1);
        if lay.CharSpan(cp, x1, x2, bottom) then
        begin
          ux := Round(x1);
          t := x2 - x1;
          uw := Round(t);
          uth := Scale(1);
          if uth < 1 then uth := 1;
          uy := Round(bottom) - uth;
          if uw > 0 then
            FBmp.FillRect(ux, uy, ux + uw, uy + uth, TyColorToBGRA(AColor),
              tydmDrawWithTransparency);
        end;
      end;
    finally
      FBmp.ClipRect := oldClip;
    end;
  finally
    lay.Free;
  end;
end;

{ 9018-9043 }
function TTyPainter.TextBaseline(const AFontName: string; AFontSizeLogical,
  AWeight: Integer): Double;
var
  m: TTyFontPixelMetric;
  raster: Boolean;
  font: TTyTextFont;
begin
  Result := 0;
  if FBmp = nil then Exit;
  raster := RasterEnter;
  try
    font := TyTextFontOf(AFontName, AFontSizeLogical, AWeight, FPPI);
    m := TyFontPixelMetric(font);
    if m.Defined then Result := m.Baseline
    else Result := TyTextSize(font, 'Hg').cy * Double(0.8);
    if raster then Result := Result / FScale;
  finally
    RasterLeave;
  end;
end;

{ 9045-9098 }
procedure TTyPainter.DrawTextRotated(const AText, AFontName: string;
  AFontSizeLogical, AWeight: Integer; AColor: TTyColor;
  AX, AY, AAngleRad: Double; AHAlign: TAlignment; AVAlign: TTextLayout);
var
  sz: TSize;
  ca, sa, ox, oy, rx, ry, anchorX, anchorY, tenths: Double;
  font: TTyTextFont;
  target: TTyTextTarget;
begin
  if (FBmp = nil) or (AText = '') then Exit;
  if RasterEnter then
  begin
    anchorX := AX * FScale;
    anchorY := AY * FScale;
  end
  else
  begin
    anchorX := AX;
    anchorY := AY;
  end;
  try
    font := TyTextFontOf(AFontName, AFontSizeLogical, AWeight, FPPI);
    sz := TyTextSize(font, AText);
    case AHAlign of
      taCenter: ox := -sz.cx / 2;
      taRightJustify: ox := -sz.cx;
    else
      ox := 0;
    end;
    case AVAlign of
      tlCenter: oy := -sz.cy / 2;
      tlBottom: oy := -sz.cy;
    else
      oy := 0;
    end;
    ca := Cos(AAngleRad);
    sa := Sin(AAngleRad);
    rx := ox * ca + oy * sa;
    ry := -ox * sa + oy * ca;
    tenths := AAngleRad * 1800;
    tenths := tenths / cPiDouble;
    if BitmapTextTarget(FBmp, target) then
      TyTextOutAngle(target, anchorX + rx, anchorY + ry, Round(tenths), AText, font,
        InkOf(AColor), taLeftJustify, FRightToLeft);
  finally
    RasterLeave;
  end;
end;

{ ---- the vector path API ---- }

function TTyPainter.ScaleF(ALogical: Double): Double;
begin
  if FPPI <= 0 then Exit(ALogical);
  Result := ALogical * FPPI / 96;
end;

procedure TTyPainter.BeginPath;
begin
  if FBmp = nil then Exit;
  FRaster.BeginPath;
  FPathOpen := False;
end;

procedure TTyPainter.ClosePath;
begin
  if FBmp = nil then Exit;
  FRaster.ClosePath;
end;

procedure TTyPainter.MoveTo(AX, AY: Double);
begin
  if FBmp = nil then Exit;
  FRaster.MoveTo(AX, AY);
  FPathOpen := True;
end;

procedure TTyPainter.LineTo(AX, AY: Double);
begin
  if FBmp = nil then Exit;
  FRaster.LineTo(AX, AY);
  FPathOpen := True;
end;

procedure TTyPainter.CurveTo(AC1X, AC1Y, AC2X, AC2Y, AX, AY: Double);
begin
  if FBmp = nil then Exit;
  FRaster.BezierCurveTo(AC1X, AC1Y, AC2X, AC2Y, AX, AY);
  FPathOpen := True;
end;

procedure TTyPainter.QuadTo(ACX, ACY, AX, AY: Double);
begin
  if FBmp = nil then Exit;
  FRaster.QuadraticCurveTo(ACX, ACY, AX, AY);
  FPathOpen := True;
end;

procedure TTyPainter.ArcTo(ACX, ACY, ARadius, AStartRad, AEndRad: Double;
  AAnticlockwise: Boolean);
begin
  if FBmp = nil then Exit;
  FRaster.Arc(ACX, ACY, ARadius, AStartRad, AEndRad, AAnticlockwise);
  FPathOpen := True;
end;

procedure TTyPainter.PolylineTo(const APoints: array of TTyVecPoint);
var
  i: Integer;
begin
  if (FBmp = nil) or (Length(APoints) = 0) then Exit;
  for i := 0 to High(APoints) do
    FRaster.LineTo(APoints[i].X, APoints[i].Y);
  FPathOpen := True;
end;

procedure TTyPainter.RectPath(AL, AT, AR, AB: Double);
begin
  if FBmp = nil then Exit;
  FRaster.Rect(AL, AT, AR - AL, AB - AT);
  FPathOpen := True;
end;

procedure TTyPainter.RoundRectPath(AL, AT, AR, AB, ARadiusLogical: Double);
begin
  if FBmp = nil then Exit;
  FRaster.RoundRect(AL, AT, AR - AL, AB - AT, ScaleF(ARadiusLogical));
  FPathOpen := True;
end;

procedure TTyPainter.EllipsePath(ACX, ACY, ARX, ARY: Double);
begin
  if FBmp = nil then Exit;
  if FPathOpen then FRaster.MoveTo(ACX + ARX, ACY);
  FRaster.Ellipse(ACX, ACY, ARX, ARY);
  FPathOpen := True;
end;

procedure TTyPainter.CirclePath(ACX, ACY, AR: Double);
begin
  if FBmp = nil then Exit;
  if FPathOpen then FRaster.MoveTo(ACX + AR, ACY);
  FRaster.Circle(ACX, ACY, AR);
  FPathOpen := True;
end;

procedure TTyPainter.SvgPath(const APathData: string);
begin
  if (FBmp = nil) or (APathData = '') then Exit;
  EmitSvgPath(FRaster, ParseSvgPath(APathData));
  FPathOpen := True;
end;

{ 5672-5718. An empty path data -- nothing drawable -- draws nothing, where TBGRAPath.GetBounds
  raises. }
procedure TTyPainter.SvgPathIn(const APathData: string; const ARect: TRect;
  AKeepAspect: Boolean);
var
  els: TSvgEls;
  bx0, by0, bx1, by1, w, h, sx, sy, sc, ox, oy: Double;
begin
  if (FBmp = nil) or (APathData = '') then Exit;
  els := ParseSvgPath(APathData);
  if not SvgBounds(els, bx0, by0, bx1, by1) then Exit;
  w := bx1 - bx0;
  h := by1 - by0;
  if (w <= 0) and (h <= 0) then Exit;
  if w <= 0 then w := 1;
  if h <= 0 then h := 1;
  sx := (ARect.Right - ARect.Left) / w;
  sy := (ARect.Bottom - ARect.Top) / h;
  if AKeepAspect then
  begin
    if sx < sy then sc := sx else sc := sy;
    sx := sc;
    sy := sc;
  end;
  ox := (ARect.Left + ARect.Right) / 2 - (bx0 + bx1) / 2 * sx;
  oy := (ARect.Top + ARect.Bottom) / 2 - (by0 + by1) / 2 * sy;
  FRaster.Save;
  try
    FRaster.Translate(ox, oy);
    FRaster.Scale(sx, sy);
    EmitSvgPath(FRaster, els);
    FPathOpen := True;
  finally
    FRaster.Restore;
  end;
end;

{ the blend mode on this raster, none elsewhere (1179-1187: GBlendCtx, BlendActive) }
var
  GBlendRaster: TTyRaster = nil;
  GBlendOp: Integer = 0;

procedure TTyPainter.ApplyBlend;
begin
  if (GBlendOp <> 0) and (FRaster = GBlendRaster) then
    FRaster.CompositeOperation := GBlendOp
  else
    FRaster.CompositeOperation := 0;
end;

{ 5923-5932 }
procedure TTyPainter.FillPath(AColor: TTyColor; ARule: TTyFillRule);
begin
  if FBmp = nil then Exit;
  FRaster.SetFillColor(TyColorToBGRA(AColor));
  ApplyBlend;
  FRaster.Fill(RasterRule(ARule));
end;

{ 5723-5766 BuildGradient: the ramp, made in AFrame on top of the current transform; a stop of
  no alpha borrows its neighbour's colour (the raster does it) }
function BuildGradient(ARaster: TTyRaster; const AStops: array of TTyGradStop;
  AX1, AY1, AX2, AY2, ARadius: Double; const AFrame: array of Double): TTyRasterPaint;
var
  stops: array of TTyRasterStop;
  i: Integer;
begin
  SetLength(stops, Length(AStops));
  for i := 0 to High(AStops) do
    stops[i] := TyRasterStop(AStops[i].Pos, TyColorToBGRA(AStops[i].Color));
  if Length(AFrame) = 6 then
  begin
    ARaster.Save;
    ARaster.Transform(CanvasMatrix(AFrame));
  end;
  try
    if ARadius > 0 then
      Result := ARaster.RadialGradient(AX1, AY1, 0, AX2, AY2, ARadius, stops)
    else
      Result := ARaster.LinearGradient(AX1, AY1, AX2, AY2, stops);
  finally
    if Length(AFrame) = 6 then ARaster.Restore;
  end;
end;

procedure TTyPainter.FillPathGradient(const AStops: array of TTyGradStop;
  AX1, AY1, AX2, AY2, ARadius: Double; ARule: TTyFillRule);
var
  none: array of Double;
begin
  none := nil;
  FillPathGradient(AStops, AX1, AY1, AX2, AY2, ARadius, none, ARule);
end;

{ 5778-5790 }
procedure TTyPainter.FillPathGradient(const AStops: array of TTyGradStop;
  AX1, AY1, AX2, AY2, ARadius: Double; const AFrame: array of Double; ARule: TTyFillRule);
begin
  if FBmp = nil then Exit;
  if Length(AStops) = 0 then Exit;
  FRaster.SetFillPaint(BuildGradient(FRaster, AStops, AX1, AY1, AX2, AY2, ARadius, AFrame));
  ApplyBlend;
  FRaster.Fill(RasterRule(ARule));
end;

{ 5792-5852: the image to device through AMatrix and the device scale, made under no transform
  (the raster's pattern takes pixel corners to device px, sampled at pixel centres: the
  original's half-pixel correction is in it) }
procedure TTyPainter.FillPathPattern(AImage: TTyBitmap; const ARepetition: string;
  const AMatrix: array of Double; ARule: TTyFillRule);
var
  rx, ry: Boolean;
  rep: string;
  paint: TTyRasterPaint;
begin
  if (FBmp = nil) or (AImage = nil) or (Length(AMatrix) < 6) then Exit;
  if (AImage.Width <= 0) or (AImage.Height <= 0) then Exit;
  rx := True;
  ry := True;
  rep := LowerCase(Trim(ARepetition));
  if rep = 'repeat-x' then ry := False
  else if rep = 'repeat-y' then rx := False
  else if rep = 'no-repeat' then
  begin
    rx := False;
    ry := False;
  end;
  FRaster.Save;
  try
    FRaster.ResetTransform;
    paint := FRaster.Pattern(AImage, rx, ry, TyRasterMultiply(TyRasterScaling(FScale, FScale),
      CanvasMatrix(AMatrix)));
  finally
    FRaster.Restore;
  end;
  FRaster.SetFillPaint(paint);
  ApplyBlend;
  FRaster.Fill(RasterRule(ARule));
end;

{ BGRA's createPattern(image, ..): its pixel centres 0 and w - 1 at 0 and w (bgracanvas2d.pas
  2478-2497, bgratransform.pas 1685): Scale(w / (w - 1), h / (h - 1)) * Translate(-0.5, -0.5) on
  the raster's pixel corners }
function CanvasPatternFit(AImage: TTyBitmap): TTyRasterMatrix;
var
  fx, fy: Double;
begin
  if AImage.Width > 1 then fx := AImage.Width / (AImage.Width - 1) else fx := 1;
  if AImage.Height > 1 then fy := AImage.Height / (AImage.Height - 1) else fy := 1;
  Result := TyRasterMultiply(TyRasterScaling(fx, fy), TyRasterTranslation(-0.5, -0.5));
end;

{ 5934-6029 }
procedure TTyPainter.FillPathWith(const AFill: TTyFill; const ABounds: TRect;
  ARule: TTyFillRule);
var
  gx1, gy1, gx2, gy2: Single;
  i, bw, bh: Integer;
  img, scaled: TTyBitmap;
  stops: array of TTyRasterStop;
  paint: TTyRasterPaint;
begin
  if (FBmp = nil) or (AFill.Kind = tfkNone) then Exit;
  scaled := nil;
  try
    case AFill.Kind of
      tfkLinearGradient:
        begin
          GradientEndpoints(ABounds, AFill.GradAngleDeg, gx1, gy1, gx2, gy2);
          if Length(AFill.GradStops) > 1 then
          begin
            SetLength(stops, Length(AFill.GradStops));
            for i := 0 to High(AFill.GradStops) do
              stops[i] := TyRasterStop(AFill.GradStops[i].Pos,
                TyColorToBGRA(AFill.GradStops[i].Color));
          end
          else
          begin
            SetLength(stops, 2);
            stops[0] := TyRasterStop(0, TyColorToBGRA(AFill.GradFrom));
            stops[1] := TyRasterStop(1, TyColorToBGRA(AFill.GradTo));
          end;
          FRaster.SetFillPaint(FRaster.LinearGradient(gx1, gy1, gx2, gy2, stops));
        end;
      tfkImage, tfkNineSlice:
        begin
          img := GetCachedImage(AFill.ImagePath, Scale(AFill.Blur));
          if img = nil then
            FRaster.SetFillColor(TyColorToBGRA(AFill.Color))
          else
          begin
            bw := ABounds.Right - ABounds.Left;
            bh := ABounds.Bottom - ABounds.Top;
            FRaster.Save;
            try
              FRaster.Translate(ABounds.Left, ABounds.Top);
              if (AFill.ImageMode = timStretch) and (bw > 0) and (bh > 0)
                and (img.Width > 0) and (img.Height > 0) then
              begin
                scaled := FineResampled(img, bw * FScale, bh * FScale);
                if FScale > 1 then FRaster.Scale(1 / FScale, 1 / FScale);
                paint := FRaster.Pattern(scaled, False, False, CanvasPatternFit(scaled));
              end
              else
                paint := FRaster.Pattern(img, True, True, CanvasPatternFit(img));
            finally
              FRaster.Restore;
            end;
            FRaster.SetFillPaint(paint);
          end;
        end;
    else
      FRaster.SetFillColor(TyColorToBGRA(AFill.Color));
    end;
    ApplyBlend;
    FRaster.Fill(RasterRule(ARule));
  finally
    { after the fill: the pattern refers to the bitmap }
    scaled.Free;
  end;
end;

{ the stroke of the current path with APaint at a pen width (pen units), the dash as the
  original's StrokePath hands it to the canvas: BGRA's pen dashing for no phase and no zero
  entry, else StrokeDashPhased's dashes (6048-6259) }
procedure TTyPainter.StrokeWith(const APaint: TTyRasterPaint; AWidth: Double);
var
  devDash: array of Single;
  pat: array of Double;
  i, n: Integer;
  period, phase, pos: Double;
  hasZero, valid: Boolean;
begin
  FRaster.LineWidth := AWidth;
  n := Length(FVecDash);
  SetLength(pat, n);
  for i := 0 to n - 1 do pat[i] := ScaleF(FVecDash[i]);
  { StrokeDashPhased's decision, in the width multiples and the Single pattern it works on }
  SetLength(devDash, n);
  for i := 0 to n - 1 do devDash[i] := ScaleF(FVecDash[i]) / AWidth;
  valid := n > 0;
  hasZero := False;
  for i := 0 to n - 1 do
  begin
    if IsNan(devDash[i]) or IsInfinite(devDash[i]) or (devDash[i] < 0) then valid := False;
    if devDash[i] = 0 then hasZero := True;
  end;
  pos := 0;
  if valid then
  begin
    period := 0;
    for i := 0 to n - 1 do period := period + devDash[i];
    if Odd(n) then period := period * 2;
    if not (period > 0) then valid := False
    else
    begin
      phase := ScaleF(FVecDashOffset) / AWidth;
      if IsNan(phase) or IsInfinite(phase) then phase := 0;
      pos := phase - Floor(phase / period) * period;
      if (pos >= period) or (pos < 0) then pos := 0;
    end;
  end;
  if valid and ((pos <> 0) or hasZero) then
    FRaster.SetLineDash(pat, ScaleF(FVecDashOffset), rdcEachDash)
  else
    FRaster.SetLineDash(pat, 0, rdcPathEnds);
  FRaster.SetStrokePaint(APaint);
  ApplyBlend;
  if FFastStrokes and FRaster.StrokeHairline then Exit;
  FRaster.Stroke;
end;

{ 6261-6292 }
procedure TTyPainter.StrokePath(AColor: TTyColor; AWidthLogical: Double);
var
  w: Double;
begin
  if FBmp = nil then Exit;
  w := ScaleF(AWidthLogical);
  if w <= 0 then Exit;
  if (Length(FVecDash) > 0) and (w < cThinDashPx) then Exit;
  StrokeWith(FRaster.Color(TyColorToBGRA(AColor)), w);
end;

{ 6870-7020: StrokePath here (see the unit's header) }
procedure TTyPainter.StrokePathKept(AColor: TTyColor; AWidthLogical: Double);
begin
  StrokePath(AColor, AWidthLogical);
end;

{ 7845-7955: the band by distance (the raster's StrokeByDistance); a dash, or a pen the band does not
  draw, strokes as StrokePathKept. The kept bands (a path met again replays its coverage) are not
  ported: speed only. }
procedure TTyPainter.StrokePathByDistance(AColor: TTyColor; AWidthLogical: Double);
var
  w: Double;
begin
  if FBmp = nil then Exit;
  w := ScaleF(AWidthLogical);
  if w <= 0 then Exit;
  if Length(FVecDash) > 0 then
  begin
    StrokePathKept(AColor, AWidthLogical);
    Exit;
  end;
  FRaster.LineWidth := w;
  FRaster.SetLineDash([], 0, rdcPathEnds);
  FRaster.SetStrokePaint(FRaster.Color(TyColorToBGRA(AColor)));
  ApplyBlend;
  if not FRaster.StrokeByDistance then
    StrokePathKept(AColor, AWidthLogical);
end;

procedure TTyPainter.StrokePathGradient(const AStops: array of TTyGradStop;
  AX1, AY1, AX2, AY2, ARadius, AWidthLogical: Double);
var
  none: array of Double;
begin
  none := nil;
  StrokePathGradient(AStops, AX1, AY1, AX2, AY2, ARadius, AWidthLogical, none);
end;

{ 5863-5882: the canvas' dash left as it stands, as the original leaves the canvas' pen style }
procedure TTyPainter.StrokePathGradient(const AStops: array of TTyGradStop;
  AX1, AY1, AX2, AY2, ARadius, AWidthLogical: Double; const AFrame: array of Double);
var
  w: Double;
begin
  if FBmp = nil then Exit;
  if Length(AStops) = 0 then Exit;
  w := ScaleF(AWidthLogical);
  if w <= 0 then Exit;
  FRaster.SetStrokePaint(BuildGradient(FRaster, AStops, AX1, AY1, AX2, AY2, ARadius, AFrame));
  FRaster.LineWidth := w;
  ApplyBlend;
  FRaster.Stroke;
end;

{ 5884-5921. The original takes BGRA's canvas points back through the inverse of its matrix: those
  points are the device corners less half a pixel (BGRA's canvas offset, with pixelCenteredCoordinates
  off) and the matrix does not hold that offset, so the box comes out half a raster pixel up and left of
  the path's own, and everything is Single: the matrix, its inverse (AffineMatrixInverse), the points
  and the products (bgratransform.pas). The same here, one Single operation per statement. }
function TTyPainter.PathBounds(out AX, AY, AW, AH: Double): Boolean;
const
  COne: Single = 1;
var
  paths: TTyRasterPaths;
  m: TTyRasterMatrix;
  s11, s12, s13, s21, s22, s23, det, f, t, u, l11, l12, l21, l22, r13, r23, px, py, qx, qy: Single;
  i, k: Integer;
  x0, y0, x1, y1: Double;
begin
  Result := False;
  AX := 0; AY := 0; AW := 0; AH := 0;
  if FBmp = nil then Exit;
  paths := FRaster.CurrentPath;
  if Length(paths) = 0 then Exit;
  m := FRaster.CurrentMatrix;
  s11 := m[1, 1]; s12 := m[1, 2]; s13 := m[1, 3];
  s21 := m[2, 1]; s22 := m[2, 2]; s23 := m[2, 3];
  t := s11 * s22;
  u := s12 * s21;
  det := t - u;
  if det = 0 then Exit;
  f := COne / det;
  l11 := s22 * f;
  t := -s12;
  l12 := t * f;
  t := -s21;
  l21 := t * f;
  l22 := s11 * f;
  { linearInverse * AffineMatrixTranslation(-M[1,3], -M[2,3]) }
  t := -s13;
  u := -s23;
  t := l11 * t;
  u := l12 * u;
  r13 := t + u;
  t := -s13;
  u := -s23;
  t := l21 * t;
  u := l22 * u;
  r23 := t + u;
  x0 := 0; y0 := 0; x1 := 0; y1 := 0;
  for k := 0 to High(paths) do
    for i := 0 to High(paths[k]) do
    begin
      px := paths[k][i].X - 0.5;
      py := paths[k][i].Y - 0.5;
      t := px * l11;
      u := py * l12;
      qx := t + u;
      qx := qx + r13;
      t := px * l21;
      u := py * l22;
      qy := t + u;
      qy := qy + r23;
      if not Result then
      begin
        x0 := qx; x1 := qx; y0 := qy; y1 := qy;
        Result := True;
      end
      else
      begin
        if qx < x0 then x0 := qx;
        if qx > x1 then x1 := qx;
        if qy < y0 then y0 := qy;
        if qy > y1 then y1 := qy;
      end;
    end;
  if not Result then Exit;
  AX := x0;
  AY := y0;
  AW := x1 - x0;
  AH := y1 - y0;
end;

procedure TTyPainter.FillAndStrokePath(AFillColor, AStrokeColor: TTyColor;
  AWidthLogical: Double; ARule: TTyFillRule);
begin
  if FBmp = nil then Exit;
  FillPath(AFillColor, ARule);
  StrokePath(AStrokeColor, AWidthLogical);
end;

{ 6302-6316 }
function TTyPainter.PathContains(AX, AY: Double; ARule: TTyFillRule): Boolean;
begin
  if FBmp = nil then Exit(False);
  Result := FRaster.IsPointInPath(AX * FScale, AY * FScale, RasterRule(ARule));
end;

{ 6321-6342 }
procedure TTyPainter.SetLineDash(const APatternLogical: array of Double);
var
  i: Integer;
begin
  SetLength(FVecDash, Length(APatternLogical));
  for i := 0 to High(APatternLogical) do
    FVecDash[i] := APatternLogical[i];
  FVecDashOffset := 0;
end;

procedure TTyPainter.SetLineDash(const APatternLogical: array of Double; AOffsetLogical: Double);
begin
  SetLineDash(APatternLogical);
  if not (IsNan(AOffsetLogical) or IsInfinite(AOffsetLogical)) then
    FVecDashOffset := AOffsetLogical;
end;

procedure TTyPainter.SetLineCap(ACap: TTyLineCap);
begin
  if FBmp = nil then Exit;
  case ACap of
    tlcRound: FRaster.LineCap := rlcRound;
    tlcSquare: FRaster.LineCap := rlcSquare;
  else
    FRaster.LineCap := rlcButt;
  end;
end;

procedure TTyPainter.SetPenMatrix(AA, AB, AC, AD: Double);
begin
  if FBmp = nil then Exit;
  FRaster.StrokeTransform(TyRasterMatrix(AA, AC, 0, AB, AD, 0));
end;

procedure TTyPainter.SetLineJoin(AJoin: TTyLineJoin; AMiterLimit: Double);
begin
  if FBmp = nil then Exit;
  case AJoin of
    tljRound: FRaster.LineJoin := rljRound;
    tljBevel: FRaster.LineJoin := rljBevel;
  else
    FRaster.LineJoin := rljMiter;
  end;
  if AMiterLimit > 0 then
    FRaster.MiterLimit := AMiterLimit;
end;

{ 6377-6411 }
procedure TTyPainter.SaveState;
var
  n, i: Integer;
begin
  if FBmp = nil then Exit;
  FRaster.Save;
  n := Length(FVecDashStack);
  SetLength(FVecDashStack, n + 1);
  SetLength(FVecDashStack[n], Length(FVecDash));
  for i := 0 to High(FVecDash) do
    FVecDashStack[n][i] := FVecDash[i];
  SetLength(FVecDashOffsetStack, n + 1);
  FVecDashOffsetStack[n] := FVecDashOffset;
end;

procedure TTyPainter.RestoreState;
var
  n, i: Integer;
begin
  if FBmp = nil then Exit;
  FRaster.Restore;
  n := Length(FVecDashStack);
  if n = 0 then Exit;
  SetLength(FVecDash, Length(FVecDashStack[n - 1]));
  for i := 0 to High(FVecDash) do
    FVecDash[i] := FVecDashStack[n - 1][i];
  SetLength(FVecDashStack, n - 1);
  if n <= Length(FVecDashOffsetStack) then
  begin
    FVecDashOffset := FVecDashOffsetStack[n - 1];
    SetLength(FVecDashOffsetStack, n - 1);
  end;
end;

procedure TTyPainter.Translate(ADX, ADY: Double);
begin
  if FBmp = nil then Exit;
  FRaster.Translate(ADX, ADY);
end;

procedure TTyPainter.RotateBy(AAngleRad: Double);
begin
  if FBmp = nil then Exit;
  FRaster.Rotate(AAngleRad);
end;

procedure TTyPainter.ScaleBy(ASX, ASY: Double);
begin
  if FBmp = nil then Exit;
  FRaster.Scale(ASX, ASY);
end;

{ 6431-6438: back to the device scale's preset; the stroke matrix is left alone }
procedure TTyPainter.ResetTransform;
begin
  if FBmp = nil then Exit;
  FRaster.ResetTransform;
  if FScale > 1 then FRaster.Scale(FScale, FScale);
end;

{ 6440-6448: BGRA's canvas clips by the non-zero rule whatever the rule asked }
procedure TTyPainter.ClipPath(ARule: TTyFillRule);
begin
  if FBmp = nil then Exit;
  FRaster.Clip(rfrNonZero);
end;

{ 8003-8078, without the mask pool }
procedure TTyPainter.ClipRect(const ARect: TRect);
begin
  if FBmp = nil then Exit;
  FRaster.BeginPath;
  FRaster.Rect(ARect.Left, ARect.Top, ARect.Right - ARect.Left, ARect.Bottom - ARect.Top);
  FRaster.Clip(rfrNonZero);
  FRaster.BeginPath;
  FPathOpen := False;
end;

procedure TTyPainter.SetElementAlpha(AAlpha: Double);
begin
  if FBmp = nil then Exit;
  if AAlpha < 0 then AAlpha := 0;
  if AAlpha > 1 then AAlpha := 1;
  FRaster.GlobalAlpha := AAlpha;
end;

{ 8939-8952 }
procedure TTyPainter.SetShadow(AColor: TTyColor; ABlurLogical, AOffsetXLogical,
  AOffsetYLogical: Double);
begin
  if FBmp = nil then Exit;
  if IsNan(ABlurLogical) or IsInfinite(ABlurLogical) or (ABlurLogical < 0) then ABlurLogical := 0;
  if IsNan(AOffsetXLogical) or IsInfinite(AOffsetXLogical) then AOffsetXLogical := 0;
  if IsNan(AOffsetYLogical) or IsInfinite(AOffsetYLogical) then AOffsetYLogical := 0;
  FRaster.SetShadow(TyColorToBGRA(AColor), ScaleF(ABlurLogical) * FScale,
    ScaleF(AOffsetXLogical) * FScale, ScaleF(AOffsetYLogical) * FScale);
end;

{ 8954-8960 }
procedure TTyPainter.SetBlendMode(const AMode: string);
begin
  if FBmp = nil then Exit;
  GBlendOp := BlendOpOf(AMode);
  if GBlendOp = 0 then GBlendRaster := nil
  else GBlendRaster := FRaster;
end;

{ 8962-8971 }
procedure TTyPainter.ClearShadow;
begin
  if FBmp = nil then Exit;
  FRaster.ClearShadow;
end;

{ 8973-9014 }
procedure TTyPainter.CastShadowOf(AMask: TTyBitmap; ALeft, ATop: Integer; AColor: TTyColor;
  ABlurLogical, AOffsetXLogical, AOffsetYLogical: Double);
var
  colour: TTyPixel;
begin
  if (FBmp = nil) or (AMask = nil) or (AMask.Width <= 0) or (AMask.Height <= 0) then Exit;
  colour := TyColorToBGRA(AColor);
  if colour.alpha = 0 then Exit;
  if IsNan(ABlurLogical) or IsInfinite(ABlurLogical) or (ABlurLogical < 0) then ABlurLogical := 0;
  if IsNan(AOffsetXLogical) or IsInfinite(AOffsetXLogical) then AOffsetXLogical := 0;
  if IsNan(AOffsetYLogical) or IsInfinite(AOffsetYLogical) then AOffsetYLogical := 0;
  if (ABlurLogical = 0) and (AOffsetXLogical = 0) and (AOffsetYLogical = 0) then Exit;
  FRaster.ShadowOfAlpha(AMask, ALeft, ATop, colour, ScaleF(ABlurLogical) * FScale,
    Round(ScaleF(AOffsetXLogical) * FScale), Round(ScaleF(AOffsetYLogical) * FScale));
end;

{ ============================================================================================ }
{ the text routines, PainterText's }

function TyFontHeightPx(AFontSizeLogical, APPI: Integer): Integer;
begin
  Result := tyControls.PainterText.TyFontHeightPx(AFontSizeLogical, APPI);
end;

function TyFontStylesOf(AWeight: Integer): TFontStyles;
begin
  Result := tyControls.PainterText.TyFontStylesOf(AWeight);
end;

function TyFontWeightWithStyle(AWeight: Integer; AStyle: TFontStyles): Integer;
begin
  Result := tyControls.PainterText.TyFontWeightWithStyle(AWeight, AStyle);
end;

function TyEffectiveFontName(const AName: string): string;
begin
  Result := tyControls.PainterText.TyEffectiveFontName(AName);
end;

function TyEffectiveFontSizeLogical(AFontSizeLogical: Integer): Integer;
begin
  Result := tyControls.PainterText.TyEffectiveFontSizeLogical(AFontSizeLogical);
end;

function TyWrapTextToWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AMaxWidthPx: Integer): string;
begin
  Result := tyControls.PainterText.TyWrapTextToWidth(AText, AFontName, AFontSizeLogical, AWeight,
    APPI, AMaxWidthPx);
end;

function TyIsCJKCodepoint(AValue: Cardinal): Boolean;
begin
  Result := tyControls.PainterMath.TyIsCJKCodepoint(AValue);
end;

procedure TySplitTextLines(const AText: string; ALines: TStrings);
begin
  tyControls.PainterMath.TySplitTextLines(AText, ALines);
end;

procedure TyMeasureTextBlock(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AWrapWidthPx, ALineHeightLogical: Integer;
  out AWidthPx, AHeightPx: Integer);
begin
  tyControls.PainterText.TyMeasureTextBlock(AText, AFontName, AFontSizeLogical, AWeight, APPI,
    AWrapWidthPx, ALineHeightLogical, AWidthPx, AHeightPx);
end;

function TyMeasureRenderedTextWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI: Integer): Integer;
begin
  Result := tyControls.PainterText.TyMeasureRenderedTextWidth(AText, AFontName, AFontSizeLogical,
    AWeight, APPI);
end;

procedure TyInvalidateTextMeasureCache;
begin
  tyControls.PainterText.TyInvalidateTextMeasureCache;
end;

procedure TyTextMeasureCacheStats(out AHits, AMisses: Int64; out AEntries: Integer);
begin
  tyControls.PainterText.TyTextMeasureCacheStats(AHits, AMisses, AEntries);
end;

procedure TyResetTextMeasureCacheStats;
begin
  tyControls.PainterText.TyResetTextMeasureCacheStats;
end;

function TyTextMeasureGeneration: Cardinal;
begin
  Result := tyControls.PainterText.TyTextMeasureGeneration;
end;

function TyEllipsisPrefix(const AText: string; ACharCount: Integer): string;
begin
  Result := tyControls.PainterText.TyEllipsisPrefix(AText, ACharCount);
end;

function TySingleLineText(const AText: string): string;
begin
  Result := tyControls.PainterText.TySingleLineText(AText);
end;

function TyTextHasRTL(const AText: string): Boolean;
begin
  Result := tyControls.PainterText.TyTextHasRTL(AText);
end;

initialization

finalization
  FreeAndNil(GImgCache);
  FreeAndNil(GShadowCache);
  GTargets := nil;
  GRasterCanvases := nil;

end.
