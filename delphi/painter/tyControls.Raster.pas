unit tyControls.Raster;

{ THE RASTER A PAINTER DRAWS SHAPES WITH (Delphi only): a canvas, in the sense of the HTML canvas
  and of BGRABitmap's TBGRACanvas2D, over a TTyBitmap.

  TyControls' painter (591575de) draws every vector shape through BGRA's TBGRACanvas2D. The Delphi
  painter draws them through this class, which offers what the painter asks of that canvas:
  building a path, transforms, a stack of saved states, clipping, fills (a colour, linear and
  radial gradients, a pattern of a bitmap) by the non-zero or the even-odd rule, strokes (width,
  dashes with a phase, caps, joins, the miter limit, a pen matrix), the global alpha, the
  compositing operations, shadows, a bitmap drawn through all that, and a block of coverage (text)
  laid in a colour. The declarations here name no Image32, VCL or FMX type; the first
  implementation is tyControls.Raster.Image32. A bitmap makes its raster itself, the first time its
  Canvas2D is asked for, and keeps it (as BGRA keeps its TBGRACanvas2D): TyRasterOf(bitmap).

  COORDINATES. Path coordinates are user units, mapped by the current matrix to the bitmap's
  pixels as they are added (the canvas' and BGRA's way: a later transform does not move a path
  already built). In device space (0, 0) is the top-left CORNER of the top-left pixel and pixel
  (i, j) covers [i, i + 1) x [j, j + 1): a rect from (1, 1) to (3, 3) covers exactly four pixels.
  This is what BGRA's canvas gives the painter with pixelCenteredCoordinates off, its default: BGRA
  adds -0.5 to every point and puts pixel centres at whole coordinates, which comes to the same.
  Shadow offsets and blurs are device pixels, as the canvas' (the matrix does not apply to them).
  Line widths and dash lengths are pen units: the stroke matrix (identity unless set) maps them to
  device pixels, as BGRA's strokeMatrix does; the path matrix does not.

  BEHAVIOUR. Where the canvas specification and BGRABitmap's canvas differ, this follows BGRA,
  because the Delphi painter is compared with TyControls' (see each member). The state Save and
  Restore keep: the matrix, the stroke matrix, the clip, the fill and stroke paints, the line
  width, cap, join, miter limit and dash, the global alpha and the shadow. linearBlend and
  CompositeOperation are properties of the raster, not of the state (as BGRA's linearBlend and the
  painter's process-wide blend operation). Every drawing stays inside the bitmap's ClipRect.

  BLENDING. With linearBlend set, colours meet in plain sRGB (BGRA's dmLinearBlend, Image32's
  BlendToAlpha); without it, in BGRA's gamma-expanded light (dmDrawWithTransparency, BGRA's
  default and what the painter's chrome is drawn with). The arithmetic is BGRA's to the byte, on
  the coverage this raster's own rasteriser gives (which is where the pixels may differ: an edge
  pixel by a few levels).

  CREDIT. The arithmetic and algorithms named as BGRABitmap's are translated from BGRABitmap 11.6.6
  (by Johann Elsass, "circular", and contributors; LGPL-3.0 with the linking exception, kept by
  this translation; see THIRD-PARTY-NOTICES.md). }

{$EXCESSPRECISION OFF}
{$POINTERMATH ON}

interface

uses
  System.SysUtils, System.Types, tyControls.Bitmap;

type
  { An affine map in BGRA's TAffineMatrix order: x' = [1,1] x + [1,2] y + [1,3],
    y' = [2,1] x + [2,2] y + [2,3] (the canvas' a = [1,1], b = [2,1], c = [1,2], d = [2,2],
    e = [1,3], f = [2,3]). }
  TTyRasterMatrix = array[1..2, 1..3] of Double;

  TTyRasterPoint = record
    X, Y: Double;
  end;
  TTyRasterPath = array of TTyRasterPoint;
  TTyRasterPaths = array of TTyRasterPath;

  TTyRasterFillRule = (rfrNonZero, rfrEvenOdd);
  TTyRasterLineCap = (rlcButt, rlcRound, rlcSquare);
  { rljBevel is BGRA's pjsBevel: the outer corner cut square at half the width from the vertex
    (a squared join; the canvas' bevel cuts along the chord) }
  TTyRasterLineJoin = (rljMiter, rljRound, rljBevel);
  { rdcEachDash: every dash a sub-path with its own caps (the canvas; the painter's
    StrokeDashPhased). rdcPathEnds: dashes cut square out of the stroke, the caps only at the
    path's two ends (BGRA's pen styles, what the painter gets for a dash with no phase) }
  TTyRasterDashCaps = (rdcEachDash, rdcPathEnds);

  TTyRasterStop = record
    Pos: Double;
    Color: TTyPixel;
  end;
  TTyRasterStops = array of TTyRasterStop;

  TTyRasterPaintKind = (rpkColor, rpkLinear, rpkRadial, rpkPattern);

  { WHAT A FILL OR A STROKE PAINTS. Made by the raster's Color, LinearGradient, RadialGradient
    and Pattern, which take the current matrix into it: a gradient or a pattern keeps the
    transform it was made under (the canvas' rule), so a painter may make one under a
    temporary frame and set it after Restore. Matrix maps the paint's own space to device
    pixels. A pattern keeps a reference to its bitmap, which must outlive its use. }
  TTyRasterPaint = record
    Kind: TTyRasterPaintKind;
    Color: TTyPixel;                 // rpkColor
    X0, Y0, R0, X1, Y1, R1: Double;  // gradients: linear from (X0, Y0) to (X1, Y1); radial from
                                     // the circle (X0, Y0, R0) to the circle (X1, Y1, R1)
    Stops: TTyRasterStops;           // gradients, in order of Pos
    Image: TTyBitmap;                // rpkPattern
    RepeatX, RepeatY: Boolean;       // rpkPattern
    Matrix: TTyRasterMatrix;
  end;

  TTyRaster = class(TTyBitmapCanvas2D)
  protected
    function GetCurrentMatrix: TTyRasterMatrix; virtual; abstract;
    procedure SetCurrentMatrix(const AValue: TTyRasterMatrix); virtual; abstract;
    function GetStrokeMatrix: TTyRasterMatrix; virtual; abstract;
    procedure SetStrokeMatrix(const AValue: TTyRasterMatrix); virtual; abstract;
    function GetLineWidth: Double; virtual; abstract;
    procedure SetLineWidth(AValue: Double); virtual; abstract;
    function GetLineCap: TTyRasterLineCap; virtual; abstract;
    procedure SetLineCap(AValue: TTyRasterLineCap); virtual; abstract;
    function GetLineJoin: TTyRasterLineJoin; virtual; abstract;
    procedure SetLineJoin(AValue: TTyRasterLineJoin); virtual; abstract;
    function GetMiterLimit: Double; virtual; abstract;
    procedure SetMiterLimit(AValue: Double); virtual; abstract;
    function GetGlobalAlpha: Double; virtual; abstract;
    procedure SetGlobalAlpha(AValue: Double); virtual; abstract;
    function GetCompositeOperation: Integer; virtual; abstract;
    procedure SetCompositeOperation(AValue: Integer); virtual; abstract;
    function GetMatrixEntry(ARow, ACol: Integer): Single; override;
  public
    { ---- path (user units, mapped by the current matrix as they are added) ---- }

    { an empty path }
    procedure BeginPath; virtual; abstract;
    { BGRA's closePath: the sub-path's first point added again (a later LineTo goes on in the
      same sub-path, from there). A sub-path whose last point equals its first is stroked as a
      closed one -- joined there, no caps -- however it came back (BGRA's auto-cycle). }
    procedure ClosePath; virtual; abstract;
    { a new sub-path at (AX, AY) }
    procedure MoveTo(AX, AY: Double); virtual; abstract;
    { a line to (AX, AY); with no current point, the first point of a sub-path }
    procedure LineTo(AX, AY: Double); virtual; abstract;
    { BGRA's bezierCurveTo and quadraticCurveTo: the curve from the current point (the control
      point when there is none), flattened in device space to BGRA's deviation (0.1 px) }
    procedure BezierCurveTo(AC1X, AC1Y, AC2X, AC2Y, AX, AY: Double); virtual; abstract;
    procedure QuadraticCurveTo(ACX, ACY, AX, AY: Double); virtual; abstract;
    { BGRA's arc: angles in radians clockwise from the x axis (y down), the points from
      AStartRad to AEndRad clockwise, or anticlockwise, joined to the current point by a line.
      As BGRA and unlike the canvas: the angles count modulo 2 pi, and equal angles give the
      whole circle. Flattened as BGRA flattens (a point count from the device radii). }
    procedure Arc(ACX, ACY, ARadius, AStartRad, AEndRad: Double;
      AAnticlockwise: Boolean); virtual; abstract;
    { BGRA's arc of an ellipse (TArcDef): radii ARX, ARY, the ellipse turned by AXAngleRad
      clockwise; ARX = ARY = 0 is a line to the centre }
    procedure ArcEllipse(ACX, ACY, ARX, ARY, AXAngleRad, AStartRad, AEndRad: Double;
      AAnticlockwise: Boolean); virtual; abstract;
    { BGRA's rect: MoveTo, three LineTo, ClosePath }
    procedure Rect(AX, AY, AW, AH: Double);
    { BGRA's roundRect: nothing when AW or AH <= 0; a rect when ARadius <= 0; the radius
      clamped to half of each side; four quarter arcs from (AX + r, AY) clockwise, closed }
    procedure RoundRect(AX, AY, AW, AH, ARadius: Double);
    { BGRA's circle and ellipse: a whole arc (no move: joined to the current point) }
    procedure Circle(ACX, ACY, AR: Double);
    procedure Ellipse(ACX, ACY, ARX, ARY: Double);
    { the path built so far, in device space, one array per sub-path }
    function CurrentPath: TTyRasterPaths; virtual; abstract;
    { whether the device point (AX, AY) is inside the path by ARule (BGRA's isPointInPath; the
      point is not mapped by the matrix) }
    function IsPointInPath(AX, AY: Double; ARule: TTyRasterFillRule): Boolean; virtual; abstract;

    { ---- transforms ---- }

    procedure Translate(ADX, ADY: Double);
    { turned by AAngleRad clockwise (y down), as the canvas' rotate }
    procedure Rotate(AAngleRad: Double);
    procedure Scale(ASX, ASY: Double);
    { the current matrix times AMatrix (AMatrix applied first) }
    procedure Transform(const AMatrix: TTyRasterMatrix);
    procedure ResetTransform;
    property CurrentMatrix: TTyRasterMatrix read GetCurrentMatrix write SetCurrentMatrix;
    { the pen's matrix: maps line widths and dash lengths to device pixels (its translation
      unused). BGRA's strokeMatrix: the stroke of a non-uniform pen is computed in the pen's
      space, its zoom taken out. }
    property StrokeMatrix: TTyRasterMatrix read GetStrokeMatrix write SetStrokeMatrix;
    procedure StrokeScale(ASX, ASY: Double);
    { the stroke matrix times AMatrix }
    procedure StrokeTransform(const AMatrix: TTyRasterMatrix);
    procedure StrokeResetTransform;

    { ---- the state stack ---- }

    procedure Save; virtual; abstract;
    { the last saved state back; nothing when none is saved }
    procedure Restore; virtual; abstract;

    { ---- paints ---- }

    function Color(const AColor: TTyPixel): TTyRasterPaint;
    { a linear gradient from (AX0, AY0) to (AX1, AY1) in user units under the current matrix.
      A stop of alpha 0 takes the colour of the stop before it (of the one after, when first),
      as the painter does for every gradient it builds: straight-alpha interpolation toward a
      transparent stop then fades instead of darkening. Pos outside 0..1 pads with the end
      colours. Interpolation in plain sRGB, BGRA's arithmetic (its two-stop ramp when there are
      two stops at 0 and 1, its multi-stop ramp otherwise). }
    function LinearGradient(AX0, AY0, AX1, AY1: Double;
      const AStops: array of TTyRasterStop): TTyRasterPaint;
    { a radial gradient from the circle (AX0, AY0, AR0) to the circle (AX1, AY1, AR1), the
      canvas' two-circle gradient; outside the cone it spans, transparent }
    function RadialGradient(AX0, AY0, AR0, AX1, AY1, AR1: Double;
      const AStops: array of TTyRasterStop): TTyRasterPaint;
    { AImage as a pattern: AImageToUser maps the image's pixel corners (pixel (i, j) covers
      [i, i + 1) x [j, j + 1)) to user units, under the current matrix; sampled at device pixel
      centres, bilinear, the image repeated across x, y, both or neither (outside it,
      transparent; BGRA's TBGRAAffineBitmapTransform with rfLinear) }
    function Pattern(AImage: TTyBitmap; ARepeatX, ARepeatY: Boolean;
      const AImageToUser: TTyRasterMatrix): TTyRasterPaint;
    procedure SetFillColor(const AColor: TTyPixel);
    procedure SetFillPaint(const APaint: TTyRasterPaint); virtual; abstract;
    procedure SetStrokeColor(const AColor: TTyPixel);
    procedure SetStrokePaint(const APaint: TTyRasterPaint); virtual; abstract;

    { ---- line style ---- }

    { pen units; 0 or less draws nothing (BGRA: 0; the painter never passes less) }
    property LineWidth: Double read GetLineWidth write SetLineWidth;
    property LineCap: TTyRasterLineCap read GetLineCap write SetLineCap;
    property LineJoin: TTyRasterLineJoin read GetLineJoin write SetLineJoin;
    { BGRA's: the miter drawn while the miter length is at most MiterLimit times half the width
      from the vertex (the canvas' ratio); beyond it the corner is cut square at that distance
      (BGRA; the canvas bevels). A limit under 1.001 cuts at half the width. Default 10. }
    property MiterLimit: Double read GetMiterLimit write SetMiterLimit;
    { the dash pattern, lengths in pen units (an odd count said twice, as the canvas does),
      starting APhase along every sub-path, dashes capped as ACaps says. An empty pattern is a
      solid line; a pattern with a negative or non-finite entry, or of no length, is solid too. }
    procedure SetLineDash(const APattern: array of Double; APhase: Double;
      ACaps: TTyRasterDashCaps); virtual; abstract;

    { ---- compositing ---- }

    { 0..1, kept as BGRA keeps it: Round(alpha * 255) }
    property GlobalAlpha: Double read GetGlobalAlpha write SetGlobalAlpha;
    { the operation fills and strokes are composited with: PainterMath's BlendOpOf numbers
      (0 source-over, 1 lighter, 2..12 the separable blend modes, 13..16 the non-separable
      ones, 21..29 Porter-Duff). Not part of the saved state. Anything but 0 composites the
      whole ink once, as the painter's BlendCanvasOp; the five operators that keep nothing of
      the backdrop where there is no ink clear the whole clip. }
    property CompositeOperation: Integer read GetCompositeOperation write SetCompositeOperation;
    { the shadow every fill and stroke casts under itself: AColor, a blur (the canvas'
      shadowBlur, a Gaussian of deviation ABlur / 2), an offset; device pixels. Cast only when
      the colour's alpha times the global alpha is not 0 and the blur or an offset is not. }
    procedure SetShadow(const AColor: TTyPixel; ABlur, AOffsetX, AOffsetY: Double);
      virtual; abstract;
    procedure ClearShadow; virtual; abstract;
    function HasShadow: Boolean; virtual; abstract;
    { THE SHADOW OF A BITMAP'S ALPHA (the painter's CastShadowOf): AMask's alpha with its top-left
      at device pixel (ALeft, ATop), moved by (AOffsetX, AOffsetY), blurred (deviation ABlur / 2)
      and laid in AColor through the clip, under nothing (BGRA's dmLinearBlend or
      dmDrawWithTransparency by linearBlend). Not through the global alpha, as the painter's. }
    procedure ShadowOfAlpha(AMask: TTyBitmap; ALeft, ATop: Integer; const AColor: TTyPixel;
      ABlur: Double; AOffsetX, AOffsetY: Integer); virtual; abstract;

    { ---- drawing ---- }

    { the path filled with the fill paint by ARule }
    procedure Fill(ARule: TTyRasterFillRule); virtual; abstract;
    { the path stroked with the stroke paint and the line style }
    procedure Stroke; virtual; abstract;
    { the clip narrowed to the path by ARule (antialiased; an empty path clips everything). An
      axis-aligned rectangle on whole device pixels is kept as a rectangle. Note BGRA's canvas
      clips by the non-zero rule whatever its fillMode. }
    procedure Clip(ARule: TTyRasterFillRule); virtual; abstract;
    { the painter's hairline stroke (StrokeHairline, PainterMath's HairSegment): a solid pen
      under one device pixel laid by the area it covers, the clip, the global alpha. False, with
      nothing drawn, when the pen is not one: a paint that is not a colour, a shadow, a
      compositing operation, a dash, a non-uniform pen matrix, or a width of 1 px or more. }
    function StrokeHairline: Boolean; virtual; abstract;
    { the painter's StrokePathByDistance: every pixel whose centre lies within half the width (and half a
      pixel) of the path takes the coverage a straight band that wide gives it, the pen's joins (a
      miter within its limit, else round) and caps, laid once with the stroke colour through the clip
      and the global alpha. False, with nothing drawn, when the pen is not one it draws (a paint that is
      not a colour, a shadow, a compositing operation, a dash, a pen matrix that is no uniform scale and
      turn) or the box is too large; True with nothing drawn when the path is empty. }
    function StrokeByDistance: Boolean; virtual; abstract;
    { AImage drawn through the clip, the global alpha, the compositing operation and the
      shadow: the rectangle of its pixels mapped by AImageToUser under the current matrix,
      filled with it as a pattern (no repeat) }
    procedure DrawImage(AImage: TTyBitmap; const AImageToUser: TTyRasterMatrix); virtual; abstract;
    { A BLOCK OF COVERAGE LAID IN A COLOUR (text): AWidth x AHeight samples from ACoverage, a row
      AStride bytes after the one before, the top-left one on device pixel (AX, AY).
      ABytesPerPixel 1: one coverage a pixel; the colour at its alpha times the coverage, laid
      in plain sRGB (FastBlendPixel). ABytesPerPixel 3: red, green and blue coverage (sub-pixel
      text); on an opaque pixel each channel moves toward the colour by its own coverage, on
      any other the mean of the three is laid as with one -- TyControls' GDI text renderer's
      arithmetic. Inside the bitmap's ClipRect; through the clip and the global alpha too when
      AClipped. }
    procedure BlendCoverage(AX, AY, AWidth, AHeight: Integer; ACoverage: PByte;
      AStride, ABytesPerPixel: Integer; const AColor: TTyPixel; AClipped: Boolean);
      virtual; abstract;
  end;

{ the raster of a bitmap (its Canvas2D) }
function TyRasterOf(ABitmap: TTyBitmap): TTyRaster;

{ ---- matrices ---- }

function TyRasterIdentity: TTyRasterMatrix;
{ BGRA's AffineMatrix argument order: the first row, then the second }
function TyRasterMatrix(A11, A12, A13, A21, A22, A23: Double): TTyRasterMatrix;
function TyRasterTranslation(ADX, ADY: Double): TTyRasterMatrix;
function TyRasterScaling(ASX, ASY: Double): TTyRasterMatrix;
{ turned by AAngleRad clockwise (y down) }
function TyRasterRotation(AAngleRad: Double): TTyRasterMatrix;
{ A times B: B applied first }
function TyRasterMultiply(const A, B: TTyRasterMatrix): TTyRasterMatrix;
{ False when AMatrix cannot be inverted (AInverse is then the identity) }
function TyRasterInverse(const AMatrix: TTyRasterMatrix; out AInverse: TTyRasterMatrix): Boolean;
function TyRasterApply(const AMatrix: TTyRasterMatrix; AX, AY: Double): TTyRasterPoint;
function TyRasterPoint(AX, AY: Double): TTyRasterPoint;
function TyRasterStop(APos: Double; const AColor: TTyPixel): TTyRasterStop;

implementation

uses
  System.Math;

function TyRasterOf(ABitmap: TTyBitmap): TTyRaster;
begin
  if ABitmap = nil then Exit(nil);
  Result := ABitmap.Canvas2D as TTyRaster;
end;

function TyRasterIdentity: TTyRasterMatrix;
begin
  Result := TyRasterMatrix(1, 0, 0, 0, 1, 0);
end;

function TyRasterMatrix(A11, A12, A13, A21, A22, A23: Double): TTyRasterMatrix;
begin
  Result[1, 1] := A11;
  Result[1, 2] := A12;
  Result[1, 3] := A13;
  Result[2, 1] := A21;
  Result[2, 2] := A22;
  Result[2, 3] := A23;
end;

function TyRasterTranslation(ADX, ADY: Double): TTyRasterMatrix;
begin
  Result := TyRasterMatrix(1, 0, ADX, 0, 1, ADY);
end;

function TyRasterScaling(ASX, ASY: Double): TTyRasterMatrix;
begin
  Result := TyRasterMatrix(ASX, 0, 0, 0, ASY, 0);
end;

{ BGRA's rotate(angleRadCW) is AffineMatrixRotationRad(-angle): (cos a, -sin a; sin a, cos a)
  for a clockwise turn on a y-down raster }
function TyRasterRotation(AAngleRad: Double): TTyRasterMatrix;
var
  c, s: Double;
begin
  c := Cos(AAngleRad);
  s := Sin(AAngleRad);
  Result := TyRasterMatrix(c, -s, 0, s, c, 0);
end;

function TyRasterMultiply(const A, B: TTyRasterMatrix): TTyRasterMatrix;
begin
  Result[1, 1] := A[1, 1] * B[1, 1] + A[1, 2] * B[2, 1];
  Result[1, 2] := A[1, 1] * B[1, 2] + A[1, 2] * B[2, 2];
  Result[1, 3] := A[1, 1] * B[1, 3] + A[1, 2] * B[2, 3] + A[1, 3];
  Result[2, 1] := A[2, 1] * B[1, 1] + A[2, 2] * B[2, 1];
  Result[2, 2] := A[2, 1] * B[1, 2] + A[2, 2] * B[2, 2];
  Result[2, 3] := A[2, 1] * B[1, 3] + A[2, 2] * B[2, 3] + A[2, 3];
end;

function TyRasterInverse(const AMatrix: TTyRasterMatrix; out AInverse: TTyRasterMatrix): Boolean;
var
  det: Double;
begin
  det := AMatrix[1, 1] * AMatrix[2, 2] - AMatrix[2, 1] * AMatrix[1, 2];
  Result := (det <> 0) and not IsNan(det) and not IsInfinite(det);
  if not Result then
  begin
    AInverse := TyRasterIdentity;
    Exit;
  end;
  AInverse[1, 1] := AMatrix[2, 2] / det;
  AInverse[1, 2] := -AMatrix[1, 2] / det;
  AInverse[2, 1] := -AMatrix[2, 1] / det;
  AInverse[2, 2] := AMatrix[1, 1] / det;
  AInverse[1, 3] := -(AInverse[1, 1] * AMatrix[1, 3] + AInverse[1, 2] * AMatrix[2, 3]);
  AInverse[2, 3] := -(AInverse[2, 1] * AMatrix[1, 3] + AInverse[2, 2] * AMatrix[2, 3]);
end;

function TyRasterApply(const AMatrix: TTyRasterMatrix; AX, AY: Double): TTyRasterPoint;
begin
  Result.X := AMatrix[1, 1] * AX + AMatrix[1, 2] * AY + AMatrix[1, 3];
  Result.Y := AMatrix[2, 1] * AX + AMatrix[2, 2] * AY + AMatrix[2, 3];
end;

function TyRasterPoint(AX, AY: Double): TTyRasterPoint;
begin
  Result.X := AX;
  Result.Y := AY;
end;

function TyRasterStop(APos: Double; const AColor: TTyPixel): TTyRasterStop;
begin
  Result.Pos := APos;
  Result.Color := AColor;
end;

{ TTyRaster }

function TTyRaster.GetMatrixEntry(ARow, ACol: Integer): Single;
var
  m: TTyRasterMatrix;
begin
  m := GetCurrentMatrix;
  Result := m[ARow, ACol];
end;

procedure TTyRaster.Rect(AX, AY, AW, AH: Double);
begin
  MoveTo(AX, AY);
  LineTo(AX + AW, AY);
  LineTo(AX + AW, AY + AH);
  LineTo(AX, AY + AH);
  ClosePath;
end;

{ BGRA's roundRect: moveTo(x + r, y) and arcTo round each corner, which for a rectangle comes to
  four quarter arcs clockwise, each from the angle Html5ArcTo finds for it }
procedure TTyRaster.RoundRect(AX, AY, AW, AH, ARadius: Double);
begin
  if ARadius <= 0 then
  begin
    Rect(AX, AY, AW, AH);
    Exit;
  end;
  if (AW <= 0) or (AH <= 0) then Exit;
  if ARadius * 2 > AW then ARadius := AW / 2;
  if ARadius * 2 > AH then ARadius := AH / 2;
  MoveTo(AX + ARadius, AY);
  Arc(AX + AW - ARadius, AY + ARadius, ARadius, -Pi / 2, 0, False);
  Arc(AX + AW - ARadius, AY + AH - ARadius, ARadius, 0, Pi / 2, False);
  Arc(AX + ARadius, AY + AH - ARadius, ARadius, Pi / 2, Pi, False);
  Arc(AX + ARadius, AY + ARadius, ARadius, Pi, -Pi / 2, False);
  ClosePath;
end;

procedure TTyRaster.Circle(ACX, ACY, AR: Double);
begin
  Arc(ACX, ACY, AR, 0, 0, False);
end;

procedure TTyRaster.Ellipse(ACX, ACY, ARX, ARY: Double);
begin
  ArcEllipse(ACX, ACY, ARX, ARY, 0, 0, 0, False);
end;

procedure TTyRaster.Translate(ADX, ADY: Double);
begin
  if (ADX = 0) and (ADY = 0) then Exit;
  Transform(TyRasterTranslation(ADX, ADY));
end;

procedure TTyRaster.Rotate(AAngleRad: Double);
begin
  Transform(TyRasterRotation(AAngleRad));
end;

procedure TTyRaster.Scale(ASX, ASY: Double);
begin
  if (ASX = 1) and (ASY = 1) then Exit;
  Transform(TyRasterScaling(ASX, ASY));
end;

procedure TTyRaster.Transform(const AMatrix: TTyRasterMatrix);
begin
  SetCurrentMatrix(TyRasterMultiply(GetCurrentMatrix, AMatrix));
end;

procedure TTyRaster.ResetTransform;
begin
  SetCurrentMatrix(TyRasterIdentity);
end;

procedure TTyRaster.StrokeScale(ASX, ASY: Double);
begin
  StrokeTransform(TyRasterScaling(ASX, ASY));
end;

procedure TTyRaster.StrokeTransform(const AMatrix: TTyRasterMatrix);
begin
  SetStrokeMatrix(TyRasterMultiply(GetStrokeMatrix, AMatrix));
end;

procedure TTyRaster.StrokeResetTransform;
begin
  SetStrokeMatrix(TyRasterIdentity);
end;

function TTyRaster.Color(const AColor: TTyPixel): TTyRasterPaint;
begin
  Result := Default(TTyRasterPaint);
  Result.Kind := rpkColor;
  Result.Color := AColor;
  Result.Matrix := TyRasterIdentity;
end;

{ the stops in order, a transparent one taking its neighbour's colour (the painter's BuildGradient,
  TyControls 591575de Painter.pas 5753) }
procedure PrepareStops(const AStops: array of TTyRasterStop; var APaint: TTyRasterPaint);
var
  i, j, n: Integer;
  t: TTyRasterStop;
  sorted: TTyRasterStops;
begin
  n := Length(AStops);
  SetLength(APaint.Stops, n);
  for i := 0 to n - 1 do APaint.Stops[i] := AStops[i];
  { a stable insertion sort by Pos: stops come in order from every caller, this only guards }
  for i := 1 to n - 1 do
  begin
    t := APaint.Stops[i];
    j := i - 1;
    while (j >= 0) and (APaint.Stops[j].Pos > t.Pos) do
    begin
      APaint.Stops[j + 1] := APaint.Stops[j];
      Dec(j);
    end;
    APaint.Stops[j + 1] := t;
  end;
  sorted := Copy(APaint.Stops);
  if n > 1 then
    for i := 0 to n - 1 do
      if sorted[i].Color.alpha = 0 then
      begin
        if i > 0 then APaint.Stops[i].Color := sorted[i - 1].Color
        else APaint.Stops[i].Color := sorted[i + 1].Color;
        APaint.Stops[i].Color.alpha := 0;
      end;
end;

function TTyRaster.LinearGradient(AX0, AY0, AX1, AY1: Double;
  const AStops: array of TTyRasterStop): TTyRasterPaint;
begin
  Result := Default(TTyRasterPaint);
  Result.Kind := rpkLinear;
  Result.X0 := AX0;
  Result.Y0 := AY0;
  Result.X1 := AX1;
  Result.Y1 := AY1;
  PrepareStops(AStops, Result);
  Result.Matrix := GetCurrentMatrix;
end;

function TTyRaster.RadialGradient(AX0, AY0, AR0, AX1, AY1, AR1: Double;
  const AStops: array of TTyRasterStop): TTyRasterPaint;
begin
  Result := Default(TTyRasterPaint);
  Result.Kind := rpkRadial;
  Result.X0 := AX0;
  Result.Y0 := AY0;
  Result.R0 := Abs(AR0);
  Result.X1 := AX1;
  Result.Y1 := AY1;
  Result.R1 := Abs(AR1);
  PrepareStops(AStops, Result);
  Result.Matrix := GetCurrentMatrix;
end;

function TTyRaster.Pattern(AImage: TTyBitmap; ARepeatX, ARepeatY: Boolean;
  const AImageToUser: TTyRasterMatrix): TTyRasterPaint;
begin
  Result := Default(TTyRasterPaint);
  Result.Kind := rpkPattern;
  Result.Image := AImage;
  Result.RepeatX := ARepeatX;
  Result.RepeatY := ARepeatY;
  Result.Matrix := TyRasterMultiply(GetCurrentMatrix, AImageToUser);
end;

procedure TTyRaster.SetFillColor(const AColor: TTyPixel);
begin
  SetFillPaint(Color(AColor));
end;

procedure TTyRaster.SetStrokeColor(const AColor: TTyPixel);
begin
  SetStrokePaint(Color(AColor));
end;

end.
