unit tyControls.Raster.Image32;

{ THE RASTER ON IMAGE32 (Delphi only): tyControls.Raster's canvas, implemented with Image32's polygon
  rasteriser (delphi/image32, ty-prefixed) and BGRABitmap's arithmetic. The class registers itself as
  every TTyBitmap's Canvas2D when this unit is linked in.

  HOW A SHAPE IS DRAWN. A fill takes the path's sub-paths as polygons; a stroke takes the outline of
  the pen around them, a port of BGRA's ComputeWidePolylinePoints and ApplyPenStyle (bgrapen.pas)
  filled by the non-zero rule, as BGRA's canvas does. The polygons' coverage is collected into a mask
  the size of the shape's box by Image32's scanline rasteriser (Rasterize, unweighted), copied into
  this unit -- see "Image32's traps". Then one loop of this unit lays the mask on the bitmap: the
  clip, the global alpha, the paint (a colour, a gradient, a pattern) and BGRA's blend -- the
  arithmetic BGRA's brushes use, case by case (a colour or a texture, clipped or not, linear or
  gamma). A shape under a compositing operation goes instead through the painter's BlendCanvasOp,
  ported, with PainterMath's BlendChannel, BlendNonSeparable, PorterDuffOf and BlendClearsOutside; a
  shadow through the painter's CastCanvasShadow and ShadowComposite with PainterMath's ShadowBlur,
  ShadowPad and ShadowCellSize; a hairline through the painter's StrokeHairline with PainterMath's
  HairSegment.

  IMAGE32'S TRAPS, AND WHAT IS DONE ABOUT THEM.
  * Rasterize's coverage is Trunc(running sum * 255), and the running sum of a pixel well inside a
    shape with slanted edges comes out a hair under 1 (0.9999999): coverage 254 inside every such
    shape, and 1 inside the holes of an even-odd shape (winding 1.9999999). Its fill-byte routines
    are private to tyImg32.Draw, so Rasterize and its helpers are copied here with a tolerance of
    1E-9 added before truncating; nothing else changed. (Measured against BGRA: a filled circle had
    1864 inside pixels one level too light, an even-odd star 420 pixels of alpha 1 in its hole.)
  * unweighted = True's arithmetic is the one copied (the weighted one adds a quarter to each edge).
  * RenderProc's x2 is inclusive: no renderer is used any more; the copy writes runs itself.
  * MinStrokeWidth (0.5 upstream) is set to 0 at start-up -- a global of this ty-prefixed copy,
    touching no other Image32 -- although nothing here strokes through Image32: its RoughOutline also
    clamps the miter limit (<= 0 is 4, < 2 is 2), bevels every join of a line under 2 px and cuts an
    over-long miter at half the width, none of which BGRA does, so the pen is BGRA's, ported.
  * Radial gradients in a frame, patterns under a matrix and the clip are this unit's own code; a
    clip that is a rectangle on whole pixels is kept as a rectangle (no mask).

  WHAT DIFFERS FROM BGRA. Coverage: the exact area under each edge, truncated to a byte; BGRA samples
  16 sub-scanlines on rows where an edge bends, so an edge pixel may differ by a level or two, and
  a sliver at a shape's extremes may be alpha 1 on one side and 0 on the other. Curves and arcs are
  flattened with BGRA's point counts but exact sines and cosines (BGRA uses tables of 65536 steps).
  Everything is computed in Double where BGRA computes in Single.

  CREDIT. The arithmetic and algorithms named as BGRABitmap's are translated from BGRABitmap 11.6.6
  (by Johann Elsass, "circular", and contributors; LGPL-3.0 with the linking exception, the same
  modified LGPL this project is under). The rasteriser copied from Image32 carries Image32's notice where
  it starts. }

{$EXCESSPRECISION OFF}
{$POINTERMATH ON}
{$RANGECHECKS OFF}
{$OVERFLOWCHECKS OFF}

interface

uses
  System.SysUtils, System.Types, tyControls.Bitmap, tyControls.Raster;

type
  TTyDoubleArray = array of Double;

  TTyRasterImage32State = record
    Matrix, StrokeMatrix: TTyRasterMatrix;
    FillPaint, StrokePaint: TTyRasterPaint;
    LineWidth, MiterLimit: Double;
    LineCap: TTyRasterLineCap;
    LineJoin: TTyRasterLineJoin;
    Dash: TTyDoubleArray;        // pen units, an odd count already said twice; nil: solid
    DashPhase: Double;
    DashCaps: TTyRasterDashCaps;
    GlobalAlpha: Byte;
    ShadowColor: TTyPixel;
    ShadowBlur, ShadowOffsetX, ShadowOffsetY: Double;
    ClipOn: Boolean;
    ClipBox: TRect;              // device pixels; outside it everything is clipped
    ClipMask: TBytes;            // ClipBox's size, row by row; nil: 255 all over ClipBox
  end;

  TTyRasterImage32 = class(TTyRaster)
  private
    FState: TTyRasterImage32State;
    FStack: array of TTyRasterImage32State;
    FStackCount: Integer;
    FPts: TTyRasterPath;         // the path: device points, sub-paths apart by an empty point
    FPtCount: Integer;
    FLastCoord, FStartCoord: TTyRasterPoint;  // user units; empty when there is none
    FCompositeOp: Integer;
    procedure AddPoint(const APoint: TTyRasterPoint);
    procedure AddDevicePoints(const APoints: TTyRasterPath; AReverse: Boolean);
    function ApplyMatrix(AX, AY: Double): TTyRasterPoint;
    function PenPos(ADefaultX, ADefaultY: Double): TTyRasterPoint;
    function SubPaths: TTyRasterPaths;
    function StrokeOutline: TTyRasterPaths;
    function ClipValue(AX, AY: Integer): Byte; inline;
    procedure PaintPolygons(const APolys: TTyRasterPaths; AEvenOdd: Boolean;
      const APaint: TTyRasterPaint);
    procedure LayCoverage(const ABox: TRect; const ACov: TBytes; const APaint: TTyRasterPaint);
    procedure BlendOp(const APolys: TTyRasterPaths; AEvenOdd: Boolean;
      const APaint: TTyRasterPaint);
    procedure CastShadow(const APolys: TTyRasterPaths; AEvenOdd: Boolean;
      const APaint: TTyRasterPaint);
    procedure ShadowComposite(var ABuf: array of Single; AW, AH, ALeft, ATop: Integer;
      ASigma: Double; const AColour: TTyPixel; ACell: Integer);
  protected
    function GetCurrentMatrix: TTyRasterMatrix; override;
    procedure SetCurrentMatrix(const AValue: TTyRasterMatrix); override;
    function GetStrokeMatrix: TTyRasterMatrix; override;
    procedure SetStrokeMatrix(const AValue: TTyRasterMatrix); override;
    function GetLineWidth: Double; override;
    procedure SetLineWidth(AValue: Double); override;
    function GetLineCap: TTyRasterLineCap; override;
    procedure SetLineCap(AValue: TTyRasterLineCap); override;
    function GetLineJoin: TTyRasterLineJoin; override;
    procedure SetLineJoin(AValue: TTyRasterLineJoin); override;
    function GetMiterLimit: Double; override;
    procedure SetMiterLimit(AValue: Double); override;
    function GetGlobalAlpha: Double; override;
    procedure SetGlobalAlpha(AValue: Double); override;
    function GetCompositeOperation: Integer; override;
    procedure SetCompositeOperation(AValue: Integer); override;
  public
    constructor Create(ABitmap: TTyBitmap); override;
    procedure BeginPath; override;
    procedure ClosePath; override;
    procedure MoveTo(AX, AY: Double); override;
    procedure LineTo(AX, AY: Double); override;
    procedure BezierCurveTo(AC1X, AC1Y, AC2X, AC2Y, AX, AY: Double); override;
    procedure QuadraticCurveTo(ACX, ACY, AX, AY: Double); override;
    procedure Arc(ACX, ACY, ARadius, AStartRad, AEndRad: Double;
      AAnticlockwise: Boolean); override;
    procedure ArcEllipse(ACX, ACY, ARX, ARY, AXAngleRad, AStartRad, AEndRad: Double;
      AAnticlockwise: Boolean); override;
    function CurrentPath: TTyRasterPaths; override;
    function IsPointInPath(AX, AY: Double; ARule: TTyRasterFillRule): Boolean; override;
    procedure Save; override;
    procedure Restore; override;
    procedure SetFillPaint(const APaint: TTyRasterPaint); override;
    procedure SetStrokePaint(const APaint: TTyRasterPaint); override;
    procedure SetLineDash(const APattern: array of Double; APhase: Double;
      ACaps: TTyRasterDashCaps); override;
    procedure SetShadow(const AColor: TTyPixel; ABlur, AOffsetX, AOffsetY: Double); override;
    procedure ClearShadow; override;
    function HasShadow: Boolean; override;
    procedure ShadowOfAlpha(AMask: TTyBitmap; ALeft, ATop: Integer; const AColor: TTyPixel;
      ABlur: Double; AOffsetX, AOffsetY: Integer); override;
    procedure Fill(ARule: TTyRasterFillRule); override;
    procedure Stroke; override;
    procedure Clip(ARule: TTyRasterFillRule); override;
    function StrokeHairline: Boolean; override;
    procedure DrawImage(AImage: TTyBitmap; const AImageToUser: TTyRasterMatrix); override;
    procedure BlendCoverage(AX, AY, AWidth, AHeight: Integer; ACoverage: PByte;
      AStride, ABytesPerPixel: Integer; const AColor: TTyPixel; AClipped: Boolean); override;
  end;

{ BGRA's TBGRACustomBitmap.GetPixelCycle(x, y, rfLinear, repeatX, repeatY): the pixel of AImage at
  pixel-centred coordinates (AX, AY), bilinear on 256ths, repeated or not across each axis (Delphi
  only; what a pattern paint samples) }
function TyRasterSampleBilinear(AImage: TTyBitmap; AX, AY: Double;
  ARepeatX, ARepeatY: Boolean): TTyPixel;

implementation

uses
  System.Math, tyImg32.Vector, tyControls.PainterMath;

const
  { BGRA's EmptyPointF: a sub-path separator in a flat list of points }
  CEmptyCoord = Double(-1E300);

type
  TPt = TTyRasterPoint;
  TPtArray = TTyRasterPath;
  TDoubleArray = TTyDoubleArray;

  TLineDef = record
    Origin, Dir: TPt;
  end;

  { Image32's scanline rasteriser (tyImg32.Draw, Rasterize and its helpers), copied: a fragment is
    the part of an edge inside one scanline }
  TFragment = record
    BotX, TopX, Dy, Dydx: Double;
  end;
  TScanLineRec = record
    Y, MinX, MaxX, FragCnt, FragOffset: Integer;
  end;

{ ---------------------------------------------------------------------------------------------- }
{ points }

function Pt(AX, AY: Double): TPt; inline;
begin
  Result.X := AX;
  Result.Y := AY;
end;

function EmptyPt: TPt; inline;
begin
  Result.X := CEmptyCoord;
  Result.Y := CEmptyCoord;
end;

function IsEmptyPt(const A: TPt): Boolean; inline;
begin
  Result := A.X <= CEmptyCoord;
end;

function PtAdd(const A, B: TPt): TPt; inline;
begin
  Result.X := A.X + B.X;
  Result.Y := A.Y + B.Y;
end;

function PtSub(const A, B: TPt): TPt; inline;
begin
  Result.X := A.X - B.X;
  Result.Y := A.Y - B.Y;
end;

function PtMul(const A: TPt; AF: Double): TPt; inline;
begin
  Result.X := A.X * AF;
  Result.Y := A.Y * AF;
end;

function PtDot(const A, B: TPt): Double; inline;
begin
  Result := A.X * B.X + A.Y * B.Y;
end;

function PtLen(const A: TPt): Double; inline;
begin
  Result := Sqrt(A.X * A.X + A.Y * A.Y);
end;

function PtEq(const A, B: TPt): Boolean; inline;
begin
  Result := (A.X = B.X) and (A.Y = B.Y);
end;

function IsFinitePt(const A: TPt): Boolean; inline;
begin
  Result := not (IsNan(A.X) or IsNan(A.Y) or IsInfinite(A.X) or IsInfinite(A.Y));
end;

function MapPt(const M: TTyRasterMatrix; const A: TPt): TPt; inline;
begin
  Result.X := M[1, 1] * A.X + M[1, 2] * A.Y + M[1, 3];
  Result.Y := M[2, 1] * A.X + M[2, 2] * A.Y + M[2, 3];
end;

function MapPts(const M: TTyRasterMatrix; const A: TPtArray): TPtArray;
var
  i: Integer;
begin
  SetLength(Result, Length(A));
  for i := 0 to High(A) do
    if IsEmptyPt(A[i]) then Result[i] := A[i] else Result[i] := MapPt(M, A[i]);
end;

{ BGRA's IntersectLine (geometrytypes.inc): parallel lines meet half way between their origins }
function IntersectLine(const L1, L2: TLineDef): TPt;
var
  n: TPt;
  step, pos: Double;
begin
  n := Pt(-L2.Dir.Y, L2.Dir.X);
  step := PtDot(L1.Dir, n);
  if step = 0 then
  begin
    Result.X := (L1.Origin.X + L2.Origin.X) / 2;
    Result.Y := (L1.Origin.Y + L2.Origin.Y) / 2;
    Exit;
  end;
  pos := PtDot(PtSub(L2.Origin, L1.Origin), n);
  Result := PtAdd(L1.Origin, PtMul(L1.Dir, pos / step));
end;

{ ---------------------------------------------------------------------------------------------- }
{ flattening (bgrapath.pas, bezier.inc) }

{ ComputeArc65536: the arc from AStart to AEnd (in 65536ths of a turn, anticlockwise, y up),
  BGRA's point count; exact trigonometry where BGRA reads its Cos65536 table }
function ComputeArc65536(AX, AY, ARX, ARY: Double; AStart, AEnd: Integer): TPtArray;
var
  i, nb, arclen: Integer;
  pos: Integer;
  a: Double;
begin
  if AEnd > AStart then arclen := AEnd - AStart
  else arclen := 65536 - (AStart - AEnd);
  nb := Round(((ARX + ARY) * 2 + 8) * arclen / 65536) and not 3;
  if arclen <= 16384 then
  begin
    if nb < 2 then nb := 2;
  end
  else if arclen <= 32768 then
  begin
    if nb < 3 then nb := 3;
  end
  else if arclen <= 32768 + 16384 then
  begin
    if nb < 4 then nb := 4;
  end
  else if nb < 5 then nb := 5;
  if nb > arclen + 1 then nb := arclen + 1;
  SetLength(Result, nb);
  for i := 0 to nb - 1 do
  begin
    pos := (AStart + Int64(i) * arclen div (nb - 1)) and $FFFF;
    a := pos * (2 * Pi / 65536);
    Result[i] := Pt(AX + ARX * Cos(a), AY - ARY * Sin(a));
  end;
end;

{ ComputeArcRad: radians anticlockwise (y up); equal angles in 65536ths but different angles are
  a two-point arc, equal angles the whole ellipse; the end points exact }
function ComputeArcRad(AX, AY, ARX, ARY, AStartRadCCW, AEndRadCCW: Double): TPtArray;
var
  s, e: Int64;
begin
  s := Round(AStartRadCCW * 32768 / Pi);
  e := Round(AEndRadCCW * 32768 / Pi);
  if (s = e) and (AStartRadCCW <> AEndRadCCW) then SetLength(Result, 2)
  else Result := ComputeArc65536(AX, AY, ARX, ARY, Integer(s and $FFFF), Integer(e and $FFFF));
  Result[0] := Pt(AX + Cos(AStartRadCCW) * ARX, AY - Sin(AStartRadCCW) * ARY);
  Result[High(Result)] := Pt(AX + Cos(AEndRadCCW) * ARX, AY - Sin(AEndRadCCW) * ARY);
end;

{ ComputeEllipse: the whole of it }
function ComputeEllipse(AX, AY, ARX, ARY: Double): TPtArray;
begin
  Result := ComputeArc65536(AX, AY, ARX, ARY, 0, 0);
end;

{ ComputeBezierCurvePrecision }
function BezierPrecision(const P1, P2, P3, P4: TPt; ADeviation: Double): Integer;
var
  len: Double;
begin
  len := Sqr(P1.X - P2.X) + Sqr(P1.Y - P2.Y);
  len := Max(len, Sqr(P3.X - P2.X) + Sqr(P3.Y - P2.Y));
  len := Max(len, Sqr(P3.X - P4.X) + Sqr(P3.Y - P4.Y));
  Result := Round(Sqrt(Sqrt(len) / ADeviation));
  if Result <= 0 then Result := 1;
end;

{ TCubicBezierCurve.SimpleComputePoints at deviation 0.1, the first point included }
function CubicPoints(const P1, C1, C2, P2: TPt): TPtArray;
var
  nb, i: Integer;
  t, step: Double;
  a, b, c: TPt;
begin
  nb := BezierPrecision(P1, C1, C2, P2, 0.1 / 2);
  if nb <= 1 then nb := 2;
  a := Pt(P2.X - P1.X + 3 * (C1.X - C2.X), P2.Y - P1.Y + 3 * (C1.Y - C2.Y));
  b := Pt(3 * (P1.X + C2.X) - 6 * C1.X, 3 * (P1.Y + C2.Y) - 6 * C1.Y);
  c := Pt(3 * (C1.X - P1.X), 3 * (C1.Y - P1.Y));
  SetLength(Result, nb);
  Result[0] := P1;
  Result[nb - 1] := P2;
  step := 1 / (nb - 1);
  t := 0;
  for i := 1 to nb - 2 do
  begin
    t := t + step;
    Result[i] := Pt(P1.X + t * (c.X + t * (b.X + t * a.X)), P1.Y + t * (c.Y + t * (b.Y + t * a.Y)));
  end;
end;

{ TQuadraticBezierCurve.SimpleComputePoints at deviation 0.1 }
function QuadraticPoints(const P1, C, P2: TPt): TPtArray;
var
  nb, i: Integer;
  t, step: Double;
  pa, pb: TPt;
begin
  nb := BezierPrecision(P1, C, C, P2, 0.1);
  if nb <= 1 then nb := 2;
  pa := Pt(P2.X + P1.X - 2 * C.X, P2.Y + P1.Y - 2 * C.Y);
  pb := Pt(2 * (C.X - P1.X), 2 * (C.Y - P1.Y));
  SetLength(Result, nb);
  Result[0] := P1;
  Result[nb - 1] := P2;
  step := 1 / (nb - 1);
  t := 0;
  for i := 1 to nb - 2 do
  begin
    t := t + step;
    Result[i] := Pt(P1.X + t * (pb.X + t * pa.X), P1.Y + t * (pb.Y + t * pa.Y));
  end;
end;

{ ---------------------------------------------------------------------------------------------- }
{ THE PEN (bgrapen.pas: ApplyPenStyle, ComputeWidePolylinePoints, ComputeWidePolyPolylinePoints;
  TBGRAPenStroker.ComputePolylineAutocycle). Polygons in a flat list, apart by empty points, to be
  filled by the non-zero rule. APenStyle: dash lengths in widths, an even count; nil: solid. }

procedure ApplyPenStyle(const ALeft, ARight: TPtArray; ALeftCount, ARightCount: Integer;
  const APenStyle: TDoubleArray; AWidth: Double; APosStyle: Double; out AStyled: TPtArray);
var
  styleIndex: Integer;
  remainingDash: Double;
  dashStartIndex: Integer;
  dashLeftStartPos, dashRightStartPos: TPt;
  betweenDash: Boolean;
  nbStyled: Integer;

  procedure NextStyleIndex;
  begin
    Inc(styleIndex);
    if styleIndex = Length(APenStyle) then styleIndex := 0;
    remainingDash := remainingDash + APenStyle[styleIndex];
  end;

  procedure StartDash(AIndex: Integer; AT: Double);
  begin
    dashStartIndex := AIndex;
    if AT = 0 then
    begin
      dashLeftStartPos := ALeft[AIndex];
      dashRightStartPos := ARight[AIndex];
    end
    else
    begin
      dashLeftStartPos := PtAdd(ALeft[AIndex], PtMul(PtSub(ALeft[AIndex + 1], ALeft[AIndex]), AT));
      dashRightStartPos := PtAdd(ARight[AIndex], PtMul(PtSub(ARight[AIndex + 1], ARight[AIndex]), AT));
    end;
    betweenDash := False;
  end;

  procedure AddPt(const APt: TPt);
  begin
    if (nbStyled = 0) or not PtEq(APt, AStyled[nbStyled - 1]) then
    begin
      if nbStyled = Length(AStyled) then SetLength(AStyled, nbStyled * 2 + 4);
      AStyled[nbStyled] := APt;
      Inc(nbStyled);
    end;
  end;

  procedure StartPolygon;
  begin
    if nbStyled > 0 then AddPt(EmptyPt);
  end;

  procedure EndDash(AIndex: Integer; AT: Double);
  var
    dashLeftEndPos, dashRightEndPos: TPt;
    i: Integer;
  begin
    if AT = 0 then
    begin
      dashLeftEndPos := ALeft[AIndex];
      dashRightEndPos := ARight[AIndex];
    end
    else
    begin
      dashLeftEndPos := PtAdd(ALeft[AIndex], PtMul(PtSub(ALeft[AIndex + 1], ALeft[AIndex]), AT));
      dashRightEndPos := PtAdd(ARight[AIndex], PtMul(PtSub(ARight[AIndex + 1], ARight[AIndex]), AT));
    end;
    StartPolygon;
    AddPt(dashLeftStartPos);
    for i := dashStartIndex + 1 to AIndex do AddPt(ALeft[i]);
    AddPt(dashLeftEndPos);
    AddPt(dashRightEndPos);
    for i := AIndex downto dashStartIndex + 1 do AddPt(ARight[i]);
    AddPt(dashRightStartPos);
    betweenDash := True;
  end;

var
  i, nb: Integer;
  styleLength, len, lenDone: Double;
begin
  nbStyled := 0;
  AStyled := nil;
  dashStartIndex := 0;
  if Length(APenStyle) = 0 then
  begin
    for i := 0 to ALeftCount - 1 do AddPt(ALeft[i]);
    for i := ARightCount - 1 downto 0 do AddPt(ARight[i]);
    SetLength(AStyled, nbStyled);
    Exit;
  end;
  if ALeftCount <> ARightCount then Exit;
  nb := ALeftCount;
  styleLength := 0;
  styleIndex := -1;
  remainingDash := 0;
  betweenDash := False;
  for i := 0 to High(APenStyle) do
  begin
    styleLength := styleLength + APenStyle[i];
    if styleLength >= APosStyle then
    begin
      styleIndex := i;
      remainingDash := styleLength - APosStyle;
      Break;
    end;
  end;
  if styleIndex = -1 then
  begin
    styleIndex := 0;
    remainingDash := APenStyle[0];
  end;
  if styleIndex mod 2 = 0 then StartDash(0, 0)
  else betweenDash := True;
  for i := 0 to nb - 2 do
  begin
    len := (PtLen(PtSub(ALeft[i + 1], ALeft[i])) + PtLen(PtSub(ARight[i + 1], ARight[i])))
      / (2 * AWidth);
    lenDone := 0;
    while lenDone < len do
    begin
      if len - lenDone < remainingDash then
      begin
        remainingDash := remainingDash - (len - lenDone);
        if remainingDash = 0 then NextStyleIndex;
        lenDone := len;
      end
      else if betweenDash then
      begin
        lenDone := lenDone + remainingDash;
        StartDash(i, lenDone / len);
        remainingDash := 0;
        NextStyleIndex;
      end
      else
      begin
        lenDone := lenDone + remainingDash;
        EndDash(i, lenDone / len);
        remainingDash := 0;
        NextStyleIndex;
      end;
    end;
  end;
  if not betweenDash then EndDash(nb - 1, 0);
  SetLength(AStyled, nbStyled);
end;

type
  TBorder = record
    LeftSide, RightSide: TLineDef;
    Len: Double;
    LeftDir: TPt;
  end;

{ one polyline (no empty point in it) }
function ComputeWidePolylinePoints(const ALinePts: TPtArray; AWidth: Double;
  ACap: TTyRasterLineCap; AJoin: TTyRasterLineJoin; const APenStyle: TDoubleArray;
  AMiterLimit: Double): TPtArray;
const
  oneOver512 = Double(1 / 512);
var
  borders: array of TBorder;
  compPts, revCompPts: TPtArray;
  nbCompPts, nbRevCompPts: Integer;
  pts: TPtArray;
  roundPrecision: Integer;
  hw: Double;
  joinLeft, joinRight: TPtArray;
  nbJoinLeft, nbJoinRight: Integer;
  NbPolyAcc: Integer;
  cycle: Boolean;

  procedure AddPt(const ANormal, ARev: TPt);
  begin
    if (nbCompPts > 0) and PtEq(compPts[nbCompPts - 1], ANormal) and
      (nbRevCompPts > 0) and PtEq(revCompPts[nbRevCompPts - 1], ARev) then Exit;
    if nbCompPts = Length(compPts) then SetLength(compPts, Length(compPts) * 2);
    compPts[nbCompPts] := ANormal;
    Inc(nbCompPts);
    if nbRevCompPts = Length(revCompPts) then SetLength(revCompPts, Length(revCompPts) * 2);
    revCompPts[nbRevCompPts] := ARev;
    Inc(nbRevCompPts);
  end;

  procedure AddRoundCap(const AOrigin, ADir: TPt; AFromCenter: Boolean);
  var
    i: Integer;
    a, s, c, offset: Double;
  begin
    if AFromCenter then offset := 0 else offset := -Pi / 2;
    for i := 1 to roundPrecision do
    begin
      a := i / (roundPrecision + 1) * Pi / 2 + offset;
      s := Sin(a) * hw;
      c := Cos(a) * hw;
      AddPt(Pt(AOrigin.X + ADir.X * c - ADir.Y * s, AOrigin.Y + ADir.Y * c + ADir.X * s),
        Pt(AOrigin.X + ADir.X * c + ADir.Y * s, AOrigin.Y + ADir.Y * c - ADir.X * s));
    end;
  end;

  function ComputeRoundJoin(const AOrigin, APt1, APt2: TPt): TPtArray;
  var
    a1, a2, da: Double;
    precision, i: Integer;
  begin
    a1 := ArcTan2(APt1.Y - AOrigin.Y, APt1.X - AOrigin.X);
    a2 := ArcTan2(APt2.Y - AOrigin.Y, APt2.X - AOrigin.X);
    if a2 - a1 > Pi then a2 := a2 - 2 * Pi;
    if a1 - a2 > Pi then a1 := a1 - 2 * Pi;
    if a2 = a1 then
    begin
      SetLength(Result, 1);
      Result[0] := APt1;
      Exit;
    end;
    da := a2 - a1;
    precision := Round(PtLen(PtSub(APt2, APt1))) + 2;
    SetLength(Result, precision);
    for i := 0 to precision - 1 do
      Result[i] := PtAdd(AOrigin, Pt(Cos(a1 + i / (precision - 1) * da) * hw,
        Sin(a1 + i / (precision - 1) * da) * hw));
  end;

  procedure SetJoinLeft(const AJoinPts: array of TPt);
  var
    i: Integer;
  begin
    nbJoinLeft := Length(AJoinPts);
    if Length(joinLeft) < nbJoinLeft then SetLength(joinLeft, Length(joinLeft) + nbJoinLeft + 2);
    for i := 0 to nbJoinLeft - 1 do joinLeft[i] := AJoinPts[i];
  end;

  procedure SetJoinRight(const AJoinPts: array of TPt);
  var
    i: Integer;
  begin
    nbJoinRight := Length(AJoinPts);
    if Length(joinRight) < nbJoinRight then SetLength(joinRight, Length(joinRight) + nbJoinRight + 2);
    for i := 0 to nbJoinRight - 1 do joinRight[i] := AJoinPts[i];
  end;

  procedure AddJoin(AIndex: Integer);
  var
    len, i: Integer;
  begin
    len := nbJoinLeft;
    if nbJoinRight > len then len := nbJoinRight;
    if len = 0 then Exit;
    if (len > 1) and (AIndex <> -1) then
    begin
      if nbJoinLeft = 1 then
        AddPt(joinLeft[0], PtSub(joinLeft[0], PtMul(borders[AIndex].LeftDir, 2)))
      else if nbJoinRight = 1 then
        AddPt(PtAdd(joinRight[0], PtMul(borders[AIndex].LeftDir, 2)), joinRight[0]);
    end;
    for i := 0 to len - 1 do
      AddPt(joinLeft[i * nbJoinLeft div len], joinRight[i * nbJoinRight div len]);
    if (len > 1) and (AIndex <> -1) then
    begin
      if nbJoinLeft = 1 then
        AddPt(joinLeft[0], PtSub(joinLeft[0], PtMul(borders[AIndex + 1].LeftDir, 2)))
      else if nbJoinRight = 1 then
        AddPt(PtAdd(joinRight[0], PtMul(borders[AIndex + 1].LeftDir, 2)), joinRight[0]);
    end;
  end;

  procedure FlushLine(ALastPointIndex: Integer);
  var
    enveloppe: TPtArray;
    i, idxInsert: Integer;
  begin
    if ALastPointIndex <> -1 then
      AddPt(PtAdd(pts[ALastPointIndex], borders[ALastPointIndex - 1].LeftDir),
        PtSub(pts[ALastPointIndex], borders[ALastPointIndex - 1].LeftDir));
    if (ALastPointIndex = High(pts)) and (ACap = rlcRound) then
      AddRoundCap(pts[High(pts)], borders[High(pts) - 1].LeftSide.Dir, False);
    ApplyPenStyle(compPts, revCompPts, nbCompPts, nbRevCompPts, APenStyle, AWidth, 0, enveloppe);
    if Result = nil then
    begin
      Result := enveloppe;
      NbPolyAcc := Length(enveloppe);
    end
    else if enveloppe <> nil then
    begin
      if NbPolyAcc + 1 + Length(enveloppe) > Length(Result) then
        SetLength(Result, Length(Result) * 2 + 1 + Length(enveloppe));
      idxInsert := NbPolyAcc + 1;
      Result[idxInsert - 1] := EmptyPt;
      for i := 0 to High(enveloppe) do Result[idxInsert + i] := enveloppe[i];
      Inc(NbPolyAcc, Length(enveloppe) + 1);
    end;
    nbCompPts := 0;
    nbRevCompPts := 0;
  end;

  procedure CycleFlush;
  var
    idx: Integer;
  begin
    if Result = nil then
    begin
      if (nbCompPts > 1) and (nbRevCompPts > 1) then
      begin
        compPts[0] := compPts[nbCompPts - 1];
        revCompPts[0] := revCompPts[nbRevCompPts - 1];
      end;
      FlushLine(-1);
    end
    else
    begin
      if (nbCompPts >= 1) and (nbRevCompPts >= 1) and (NbPolyAcc >= 2) then
      begin
        Result[0] := compPts[nbCompPts - 1];
        idx := 0;
        while (idx < High(Result)) and not IsEmptyPt(Result[idx + 1]) do Inc(idx);
        Result[idx] := revCompPts[nbRevCompPts - 1];
      end;
      FlushLine(-1);
    end;
  end;

var
  i, nbPts: Integer;
  dir, leftInter, rightInter, diff, pt1, pt2, pt3, pt4: TPt;
  len, maxMiter, turn, maxDiff: Double;
  littleBorder: TLineDef;
  ShouldFlushLine, HasLittleBorder: Boolean;
begin
  Result := nil;
  NbPolyAcc := 0;
  if (Length(ALinePts) = 0) or (AWidth = 0) then Exit;
  cycle := (Length(ALinePts) >= 2) and PtEq(ALinePts[0], ALinePts[High(ALinePts)]);

  hw := AWidth / 2;
  if AJoin = rljMiter then
  begin
    if AMiterLimit < 1.001 then maxMiter := hw * 1.001 else maxMiter := hw * AMiterLimit;
  end
  else
    maxMiter := hw * 1.001;
  roundPrecision := Round(hw) + 2;

  nbPts := 0;
  SetLength(pts, Length(ALinePts) + 2);
  for i := 0 to High(ALinePts) do
    if (nbPts = 0) or (Abs(ALinePts[i].X - pts[nbPts - 1].X) > oneOver512)
      or (Abs(ALinePts[i].Y - pts[nbPts - 1].Y) > oneOver512) then
    begin
      pts[nbPts] := ALinePts[i];
      Inc(nbPts);
    end;
  if (nbPts > 1) and cycle and (Abs(pts[0].X - pts[nbPts - 1].X) <= oneOver512)
    and (Abs(pts[0].Y - pts[nbPts - 1].Y) <= oneOver512) then Dec(nbPts);
  if cycle and (nbPts > 2) then
  begin
    if (Abs(pts[0].X - pts[nbPts - 1].X) <= oneOver512)
      and (Abs(pts[0].Y - pts[nbPts - 1].Y) <= oneOver512) then
      pts[nbPts - 1] := pts[0]
    else
    begin
      pts[nbPts] := pts[0];
      Inc(nbPts);
    end;
    pts[nbPts] := pts[1];
    Inc(nbPts);
  end
  else
    cycle := False;
  SetLength(pts, nbPts);

  if nbPts = 1 then
  begin
    if ACap <> rlcButt then Result := ComputeEllipse(pts[0].X, pts[0].Y, hw, hw);
    Exit;
  end;

  SetLength(compPts, Length(pts) * 2 + 4);
  SetLength(revCompPts, Length(pts) * 2 + 4);
  nbCompPts := 0;
  nbRevCompPts := 0;

  SetLength(borders, Length(pts) - 1);
  for i := 0 to High(pts) - 1 do
  begin
    dir := PtSub(pts[i + 1], pts[i]);
    len := PtLen(dir);
    dir := PtMul(dir, 1 / len);
    if (ACap = rlcSquare) and ((i = 0) or (i = High(pts) - 1)) then
    begin
      if i = 0 then pts[0] := PtAdd(pts[0], PtMul(dir, -hw));
      if i = High(pts) - 1 then pts[High(pts)] := PtAdd(pts[High(pts)], PtMul(dir, hw));
      dir := PtSub(pts[i + 1], pts[i]);
      len := PtLen(dir);
      dir := PtMul(dir, 1 / len);
    end
    else if (ACap = rlcRound) and (i = 0) and not cycle then
      AddRoundCap(pts[0], PtMul(dir, -1), True);
    borders[i].Len := len;
    borders[i].LeftDir := Pt(dir.Y * hw, -dir.X * hw);
    borders[i].LeftSide.Origin := PtAdd(pts[i], borders[i].LeftDir);
    borders[i].LeftSide.Dir := dir;
    borders[i].RightSide.Origin := PtSub(pts[i], borders[i].LeftDir);
    borders[i].RightSide.Dir := dir;
  end;

  AddPt(PtAdd(pts[0], borders[0].LeftDir), PtSub(pts[0], borders[0].LeftDir));

  SetLength(joinLeft, 1);
  SetLength(joinRight, 1);
  nbJoinLeft := 0;
  nbJoinRight := 0;
  ShouldFlushLine := False;
  for i := 0 to High(pts) - 2 do
  begin
    HasLittleBorder := False;
    turn := PtDot(borders[i].LeftSide.Dir, borders[i + 1].LeftSide.Dir);
    if turn < -0.99999 then
    begin
      if AJoin <> rljRound then
      begin
        littleBorder.Origin := PtAdd(pts[i + 1], PtMul(borders[i].LeftSide.Dir, maxMiter));
        littleBorder.Dir := borders[i].LeftDir;
        HasLittleBorder := True;
        nbJoinLeft := 0;
        nbJoinRight := 0;
        ShouldFlushLine := True;
      end
      else
      begin
        pt1 := PtAdd(pts[i + 1], borders[i].LeftDir);
        pt2 := PtAdd(pts[i + 1], PtMul(borders[i].LeftSide.Dir, hw));
        SetJoinLeft(ComputeRoundJoin(pts[i + 1], pt1, pt2));
        pt1 := PtSub(pts[i + 1], borders[i].LeftDir);
        SetJoinRight(ComputeRoundJoin(pts[i + 1], pt1, pt2));
        AddJoin(-1);
        FlushLine(-1);
        nbJoinLeft := 0;
        nbJoinRight := 0;
        AddPt(PtAdd(pts[i + 1], borders[i + 1].LeftDir), PtSub(pts[i + 1], borders[i + 1].LeftDir));
      end;
    end
    else if turn > 0.99999 then
    begin
      pt1 := PtAdd(pts[i + 1], borders[i].LeftDir);
      pt2 := PtAdd(pts[i + 2], borders[i + 1].LeftDir);
      SetJoinLeft([pt1, PtMul(PtAdd(pt1, pt2), 1 / 2), pt2]);
      pt1 := PtSub(pts[i + 1], borders[i].LeftDir);
      pt2 := PtSub(pts[i + 2], borders[i + 1].LeftDir);
      SetJoinRight([pt1, PtMul(PtAdd(pt1, pt2), 1 / 2), pt2]);
    end
    else
    begin
      turn := borders[i].LeftSide.Dir.X * borders[i + 1].LeftSide.Dir.Y
        - borders[i].LeftSide.Dir.Y * borders[i + 1].LeftSide.Dir.X;
      maxDiff := borders[i].Len;
      if borders[i + 1].Len < maxDiff then maxDiff := borders[i + 1].Len;
      if Length(APenStyle) > 0 then
        if maxDiff > 2 * AWidth then maxDiff := 2 * AWidth;
      maxDiff := Sqrt(maxDiff * maxDiff + hw * hw);

      leftInter := IntersectLine(borders[i].LeftSide, borders[i + 1].LeftSide);
      diff := PtSub(leftInter, pts[i + 1]);
      len := PtLen(diff);
      if (len > maxMiter) and (turn >= 0) then
      begin
        diff := PtMul(diff, 1 / len);
        if AJoin <> rljRound then
        begin
          littleBorder.Origin := PtAdd(pts[i + 1], PtMul(diff, maxMiter));
          littleBorder.Dir := Pt(diff.Y, -diff.X);
          HasLittleBorder := True;
          pt1 := IntersectLine(borders[i].LeftSide, littleBorder);
          pt2 := IntersectLine(borders[i + 1].LeftSide, littleBorder);
          SetJoinLeft([pt1, pt2]);
        end
        else
        begin
          pt1 := Pt(pts[i + 1].X + borders[i].LeftSide.Dir.Y * hw,
            pts[i + 1].Y - borders[i].LeftSide.Dir.X * hw);
          pt2 := Pt(pts[i + 1].X + borders[i + 1].LeftSide.Dir.Y * hw,
            pts[i + 1].Y - borders[i + 1].LeftSide.Dir.X * hw);
          SetJoinLeft(ComputeRoundJoin(pts[i + 1], pt1, pt2));
        end;
      end
      else if (len > maxDiff) and (turn <= 0) then
      begin
        ShouldFlushLine := True;
        nbJoinLeft := 0;
      end
      else
      begin
        if (turn > 0) and (len > 1.0001 * hw) then SetJoinLeft([leftInter, leftInter])
        else
        begin
          nbJoinLeft := 1;
          joinLeft[0] := leftInter;
        end;
      end;

      rightInter := IntersectLine(borders[i].RightSide, borders[i + 1].RightSide);
      diff := PtSub(rightInter, pts[i + 1]);
      len := PtLen(diff);
      if (len > maxMiter) and (turn <= 0) then
      begin
        diff := PtMul(diff, 1 / len);
        if AJoin <> rljRound then
        begin
          littleBorder.Origin := PtAdd(pts[i + 1], PtMul(diff, maxMiter));
          littleBorder.Dir := Pt(diff.Y, -diff.X);
          HasLittleBorder := True;
          pt1 := IntersectLine(borders[i].RightSide, littleBorder);
          pt2 := IntersectLine(borders[i + 1].RightSide, littleBorder);
          SetJoinRight([pt1, pt2]);
        end
        else
        begin
          pt1 := Pt(pts[i + 1].X - borders[i].RightSide.Dir.Y * hw,
            pts[i + 1].Y + borders[i].RightSide.Dir.X * hw);
          pt2 := Pt(pts[i + 1].X - borders[i + 1].RightSide.Dir.Y * hw,
            pts[i + 1].Y + borders[i + 1].RightSide.Dir.X * hw);
          SetJoinRight(ComputeRoundJoin(pts[i + 1], pt1, pt2));
        end;
      end
      else if (len > maxDiff) and (turn >= 0) then
      begin
        ShouldFlushLine := True;
        nbJoinRight := 0;
      end
      else
      begin
        if (turn < 0) and (len > 1.0001 * hw) then SetJoinRight([rightInter, rightInter])
        else
        begin
          nbJoinRight := 1;
          joinRight[0] := rightInter;
        end;
      end;
    end;

    if ShouldFlushLine then
    begin
      if HasLittleBorder then
      begin
        if turn >= 0 then
        begin
          pt1 := IntersectLine(borders[i].LeftSide, littleBorder);
          pt2 := IntersectLine(borders[i + 1].LeftSide, littleBorder);
          pt3 := PtSub(pts[i + 1], borders[i].LeftDir);
          pt4 := PtAdd(pts[i + 1], borders[i].LeftDir);
          AddPt(pt4, pt3);
          AddPt(pt1, pt2);
        end
        else
        begin
          pt1 := IntersectLine(borders[i + 1].RightSide, littleBorder);
          pt2 := IntersectLine(borders[i].RightSide, littleBorder);
          pt3 := PtAdd(pts[i + 1], borders[i].LeftDir);
          pt4 := PtSub(pts[i + 1], borders[i].LeftDir);
          AddPt(pt3, pt4);
          AddPt(pt1, pt2);
        end;
        FlushLine(-1);
        AddPt(pt2, pt1);
      end
      else if AJoin = rljRound then
      begin
        if turn > 0 then
        begin
          pt1 := PtAdd(pts[i + 1], borders[i].LeftDir);
          pt2 := PtAdd(pts[i + 1], borders[i + 1].LeftDir);
          pt3 := PtSub(pts[i + 1], borders[i].LeftDir);
          pt4 := pts[i + 1];
          SetJoinLeft([pt1, pt1]);
          SetJoinRight([pt3, pt4]);
          AddJoin(-1);
          SetJoinLeft(ComputeRoundJoin(pts[i + 1], pt1, pt2));
          nbJoinRight := 1;
          joinRight[0] := pt4;
          AddJoin(-1);
          FlushLine(-1);
        end
        else if turn < 0 then
        begin
          pt1 := PtSub(pts[i + 1], borders[i].LeftDir);
          pt2 := PtSub(pts[i + 1], borders[i + 1].LeftDir);
          pt3 := PtAdd(pts[i + 1], borders[i].LeftDir);
          pt4 := pts[i + 1];
          SetJoinRight([pt1, pt1]);
          SetJoinLeft([pt3, pt4]);
          AddJoin(-1);
          SetJoinRight(ComputeRoundJoin(pts[i + 1], pt1, pt2));
          nbJoinLeft := 1;
          joinLeft[0] := pt4;
          AddJoin(-1);
          FlushLine(-1);
        end
        else if (nbCompPts > 1) and (nbRevCompPts > 1) then
        begin
          pt1 := PtAdd(pts[i + 1], borders[i].LeftDir);
          pt2 := PtSub(pts[i + 1], borders[i].LeftDir);
          AddPt(pt1, pt2);
          FlushLine(-1);
        end
        else
          FlushLine(i + 1);
      end
      else
      begin
        FlushLine(i + 1);
        if turn > 0 then AddPt(leftInter, PtAdd(pts[i + 1], borders[i].LeftDir))
        else if turn < 0 then AddPt(PtSub(pts[i + 1], borders[i].LeftDir), rightInter);
      end;
      AddPt(PtAdd(pts[i + 1], borders[i + 1].LeftDir), PtSub(pts[i + 1], borders[i + 1].LeftDir));
      ShouldFlushLine := False;
    end
    else
      AddJoin(i);
  end;

  if cycle then CycleFlush
  else FlushLine(High(pts));
  SetLength(Result, NbPolyAcc);
end;

{ every sub-path of a flat list (ComputeWidePolyPolylinePoints), one flat list back }
function ComputeWidePolyPolyline(const APts: TPtArray; AWidth: Double; ACap: TTyRasterLineCap;
  AJoin: TTyRasterLineJoin; const APenStyle: TDoubleArray; AMiterLimit: Double): TPtArray;
var
  start, i, n: Integer;
  sub, wide: TPtArray;

  procedure AddWide(AStart, AEndP1: Integer);
  var
    j: Integer;
  begin
    if AEndP1 <= AStart then Exit;
    SetLength(sub, AEndP1 - AStart);
    for j := AStart to AEndP1 - 1 do sub[j - AStart] := APts[j];
    wide := ComputeWidePolylinePoints(sub, AWidth, ACap, AJoin, APenStyle, AMiterLimit);
    if Length(wide) = 0 then Exit;
    if n > 0 then
    begin
      SetLength(Result, n + 1 + Length(wide));
      Result[n] := EmptyPt;
      Inc(n);
    end
    else
      SetLength(Result, Length(wide));
    for j := 0 to High(wide) do Result[n + j] := wide[j];
    Inc(n, Length(wide));
  end;

begin
  Result := nil;
  n := 0;
  start := 0;
  for i := 0 to High(APts) do
    if IsEmptyPt(APts[i]) then
    begin
      AddWide(start, i);
      start := i + 1;
    end;
  AddWide(start, Length(APts));
end;

{ a flat list of points into polygons, empty points apart }
function SplitPolys(const APts: TPtArray): TTyRasterPaths;
var
  i, s, n: Integer;
  procedure Flush(AEnd: Integer);
  var
    j: Integer;
  begin
    if AEnd <= s then Exit;
    SetLength(Result, n + 1);
    SetLength(Result[n], AEnd - s);
    for j := s to AEnd - 1 do Result[n][j - s] := APts[j];
    Inc(n);
  end;
begin
  Result := nil;
  n := 0;
  s := 0;
  for i := 0 to High(APts) do
    if IsEmptyPt(APts[i]) then
    begin
      Flush(i);
      s := i + 1;
    end;
  Flush(Length(APts));
end;

{ ---------------------------------------------------------------------------------------------- }
{ coverage }

function PolysBounds(const APolys: TTyRasterPaths; out ABox: TRect): Boolean;
var
  i, j: Integer;
  x0, y0, x1, y1: Double;
begin
  Result := False;
  x0 := 0; y0 := 0; x1 := 0; y1 := 0;
  for i := 0 to High(APolys) do
    for j := 0 to High(APolys[i]) do
      if not Result then
      begin
        x0 := APolys[i][j].X; x1 := x0;
        y0 := APolys[i][j].Y; y1 := y0;
        Result := True;
      end
      else
      begin
        if APolys[i][j].X < x0 then x0 := APolys[i][j].X;
        if APolys[i][j].X > x1 then x1 := APolys[i][j].X;
        if APolys[i][j].Y < y0 then y0 := APolys[i][j].Y;
        if APolys[i][j].Y > y1 then y1 := APolys[i][j].Y;
      end;
  if not Result then Exit;
  if (x0 < -1E8) then x0 := -1E8;
  if (y0 < -1E8) then y0 := -1E8;
  if (x1 > 1E8) then x1 := 1E8;
  if (y1 > 1E8) then y1 := 1E8;
  ABox := System.Types.Rect(Floor(x0), Floor(y0), Ceil(x1) + 1, Ceil(y1) + 1);
end;

{ The routines from here to Coverage are copied from Image32 4.9 (tyImg32.Draw, upstream
  Img32.Draw.pas at a9afd3f), Copyright Angus Johnson 2019-2025, under this licence:

    Boost Software License - Version 1.0 - August 17th, 2003

    Permission is hereby granted, free of charge, to any person or organization
    obtaining a copy of the software and accompanying documentation covered by
    this license (the "Software") to use, reproduce, display, distribute,
    execute, and transmit the Software, and to prepare derivative works of the
    Software, and to permit third-parties to whom the Software is furnished to
    do so, all subject to the following:

    The copyright notices in the Software and this entire statement, including
    the above license grant, this restriction and the following disclaimer,
    must be included in all copies of the Software, in whole or in part, and
    all derivative works of the Software, unless such copies or derivative
    works are solely in the form of machine-executable object code generated by
    a source language processor.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
    IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
    FITNESS FOR A PARTICULAR PURPOSE, TITLE AND NON-INFRINGEMENT. IN NO EVENT
    SHALL THE COPYRIGHT HOLDERS OR ANYONE DISTRIBUTING THE SOFTWARE BE LIABLE
    FOR ANY DAMAGES OR OTHER LIABILITY, WHETHER IN CONTRACT, TORT OR OTHERWISE,
    ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
    DEALINGS IN THE SOFTWARE. }

{ ---- IMAGE32'S RASTERISER, COPIED (tyImg32.Draw: AllocateScanlines, SplitEdgeIntoFragments,
  InitializeScanlines, ProcessScanlineFragments, FillByteBufferNonZero / EvenOdd unweighted, Rasterize).
  Each edge is split into one fragment per scanline; a scanline's fragments add the area they leave
  to their right into a row of winding accumulators; the row's running sum is the coverage. One
  change: Image32 truncates the running sum times 255, and a sum that should be 1 (or 2) comes out
  a hair under it -- 0.9999999 -- so the inside of every shape with a slanted edge had coverage 254,
  and the hole of an even-odd shape coverage 1. A tolerance of 1E-9 is added before truncating.
  Everything else, the clipping of edges against the box included, is Image32's. ---- }

const
  CAccumTol = Double(1E-9);

procedure AllocateScanlines(const APolys: TTyRasterPaths; var AScan: array of TScanLineRec;
  var AFrags: TArray<TFragment>; AClipBottom, AClipRight: Integer);
var
  i, j, highJ, y1, y2, fragOff: Integer;
begin
  for i := 0 to High(APolys) do
  begin
    highJ := High(APolys[i]);
    if highJ < 2 then Continue;
    y1 := Trunc(APolys[i][highJ].Y);
    for j := 0 to highJ do
    begin
      y2 := Trunc(APolys[i][j].Y);
      if y1 < y2 then
      begin
        if (y2 >= 0) and (y1 <= AClipBottom) then
        begin
          if y1 > 0 then Dec(AScan[y1 - 1].FragCnt);
          if y2 >= AClipBottom then Inc(AScan[AClipBottom].FragCnt)
          else Inc(AScan[y2].FragCnt);
        end;
      end
      else
      begin
        if (y1 >= 0) and (y2 <= AClipBottom) then
        begin
          if y2 > 0 then Dec(AScan[y2 - 1].FragCnt);
          if y1 >= AClipBottom then Inc(AScan[AClipBottom].FragCnt)
          else Inc(AScan[y1].FragCnt);
        end;
      end;
      y1 := y2;
    end;
  end;
  j := 0;
  fragOff := 0;
  for i := High(AScan) downto 0 do
  begin
    Inc(j, AScan[i].FragCnt);
    if j > 0 then
    begin
      AScan[i].FragOffset := fragOff;
      Inc(fragOff, j);
    end
    else
      AScan[i].FragOffset := -1;
    AScan[i].FragCnt := 0;
    AScan[i].MinX := AClipRight;
    AScan[i].MaxX := 0;
    AScan[i].Y := i;
  end;
  SetLength(AFrags, fragOff);
end;

procedure SplitEdgeIntoFragments(const APt1, APt2: TPt; var AScan: array of TScanLineRec;
  var AFrags: TArray<TFragment>; AMaxX, AMaxY: Integer);
var
  x, y, dx, dy, absDx, dydx, dxdy: Double;
  i, scanlineY, botY, topY, k: Integer;
  bot, top: TPt;
begin
  dy := APt1.Y - APt2.Y;
  if dy > 0 then
  begin
    if dy < 0.0001 then Exit;
    bot := APt1; top := APt2;
  end
  else
  begin
    if dy > -0.0001 then Exit;
    bot := APt2; top := APt1;
  end;
  botY := Trunc(bot.Y);
  topY := Trunc(top.Y);
  if (topY >= AMaxY) or (bot.Y <= 0) then Exit;
  dx := APt2.X - APt1.X;
  absDx := Abs(dx);
  if absDx < 0.000001 then
  begin
    top.X := bot.X;
    if bot.X > AMaxX then
    begin
      for i := Min(AMaxY, botY) downto Max(0, topY) do AScan[i].MaxX := AMaxX;
      Exit;
    end;
    dxdy := 0;
    if dy > 0 then dydx := 1 else dydx := -1;
  end
  else
  begin
    dxdy := dx / dy;
    dydx := dy / absDx;
  end;
  if bot.X >= AMaxX then
  begin
    if top.X >= AMaxX then
    begin
      for i := Min(AMaxY, botY) downto Max(0, topY) do AScan[i].MaxX := AMaxX;
      Exit;
    end;
    y := bot.Y - (bot.X - AMaxX) * Abs(dydx);
    for i := Min(AMaxY, botY) downto Max(0, Trunc(y)) do AScan[i].MaxX := AMaxX;
    bot.Y := y;
    if bot.Y <= 0 then Exit;
    bot.X := AMaxX;
  end
  else if top.X > AMaxX then
  begin
    y := top.Y + (top.X - AMaxX) * Abs(dydx);
    for i := Min(AMaxY, Trunc(y)) downto Max(0, topY) do AScan[i].MaxX := AMaxX;
    top.Y := y;
    if top.Y >= AMaxY then Exit;
    top.X := AMaxX;
  end;
  if bot.Y > AMaxY then
  begin
    bot.X := bot.X + dxdy * (bot.Y - AMaxY);
    if bot.X > AMaxX then Exit;
    bot.Y := AMaxY;
  end;
  if top.Y < 0 then
  begin
    top.X := top.X + (dxdy * top.Y);
    if top.X > AMaxX then Exit;
    top.Y := 0;
  end;
  scanlineY := Trunc(bot.Y);
  if bot.Y = scanlineY then Dec(scanlineY);
  if scanlineY < 0 then Exit;
  if AScan[scanlineY].FragOffset < 0 then Exit;
  k := AScan[scanlineY].FragOffset + AScan[scanlineY].FragCnt;
  Inc(AScan[scanlineY].FragCnt);
  AFrags[k].BotX := bot.X;
  if scanlineY <= top.Y then
  begin
    AFrags[k].TopX := top.X;
    AFrags[k].Dy := bot.Y - top.Y;
    AFrags[k].Dydx := dydx;
    Exit;
  end;
  x := bot.X + (bot.Y - scanlineY) * dxdy;
  AFrags[k].TopX := x;
  AFrags[k].Dy := bot.Y - scanlineY;
  AFrags[k].Dydx := dydx;
  Dec(scanlineY);
  while AScan[scanlineY].Y > top.Y do
  begin
    k := AScan[scanlineY].FragOffset + AScan[scanlineY].FragCnt;
    Inc(AScan[scanlineY].FragCnt);
    AFrags[k].BotX := x;
    x := x + dxdy;
    AFrags[k].TopX := x;
    AFrags[k].Dy := 1;
    AFrags[k].Dydx := dydx;
    Dec(scanlineY);
  end;
  k := AScan[scanlineY].FragOffset + AScan[scanlineY].FragCnt;
  Inc(AScan[scanlineY].FragCnt);
  AFrags[k].BotX := x;
  AFrags[k].TopX := top.X;
  AFrags[k].Dy := AScan[scanlineY].Y + 1 - top.Y;
  AFrags[k].Dydx := dydx;
end;

procedure ProcessScanlineFragments(var AScan: TScanLineRec; const AFrags: TArray<TFragment>;
  var ABuffer: array of Double);
var
  i, j, leftXi, rightXi, k: Integer;
  fracX, yy, q, left, right, dy, dydx: Double;
begin
  for i := 0 to AScan.FragCnt - 1 do
  begin
    k := AScan.FragOffset + i;
    left := AFrags[k].BotX;
    right := AFrags[k].TopX;
    dy := AFrags[k].Dy;
    dydx := AFrags[k].Dydx;
    if left > right then
    begin
      q := left;
      left := right;
      right := q;
    end;
    leftXi := Max(0, Trunc(left));
    rightXi := Max(0, Trunc(right));
    if leftXi = rightXi then
    begin
      if dydx < 0 then dy := -dy;
      if leftXi < AScan.MinX then AScan.MinX := leftXi;
      if rightXi > AScan.MaxX then AScan.MaxX := rightXi;
      if left <= 0 then
        ABuffer[leftXi] := ABuffer[leftXi] + dy
      else
      begin
        q := (left + right) * 0.5 - leftXi;
        ABuffer[leftXi] := ABuffer[leftXi] + (1 - q) * dy;
        ABuffer[leftXi + 1] := ABuffer[leftXi + 1] + q * dy;
      end;
    end
    else
    begin
      if leftXi < AScan.MinX then AScan.MinX := leftXi;
      if rightXi > AScan.MaxX then AScan.MaxX := rightXi;
      fracX := leftXi + 1 - left;
      yy := dydx * fracX;
      q := fracX * yy * 0.5;
      ABuffer[leftXi] := ABuffer[leftXi] + q;
      q := yy - q;
      for j := leftXi + 1 to rightXi - 1 do
      begin
        ABuffer[j] := ABuffer[j] + q + dydx * 0.5;
        q := dydx * 0.5;
      end;
      fracX := right - rightXi;
      yy := fracX * dydx;
      ABuffer[rightXi] := ABuffer[rightXi] + q + (1 - fracX * 0.5) * yy;
      ABuffer[rightXi + 1] := ABuffer[rightXi + 1] + fracX * 0.5 * yy;
    end;
  end;
end;

{ the coverage of APolys over ABox (a byte a pixel, row by row; nil when there is none): polygons
  of fewer than three points and points that are not finite are left out }
function Coverage(const APolys: TTyRasterPaths; const ABox: TRect; AEvenOdd: Boolean): TBytes;
var
  polys: TTyRasterPaths;
  i, j, n, w, h, maxW, maxH, xli, xri, x, v, row: Integer;
  ok: Boolean;
  x0, y0, x1, y1, accum: Double;
  box2: TRect;
  scan: array of TScanLineRec;
  frags: TArray<TFragment>;
  wind: array of Double;
begin
  Result := nil;
  w := ABox.Right - ABox.Left;
  h := ABox.Bottom - ABox.Top;
  if (w <= 0) or (h <= 0) then Exit;
  { the polygons kept, and their bounds as Image32's GetBounds takes them }
  n := 0;
  SetLength(polys, Length(APolys));
  x0 := 0; y0 := 0; x1 := 0; y1 := 0;
  for i := 0 to High(APolys) do
  begin
    if Length(APolys[i]) < 3 then Continue;
    ok := True;
    for j := 0 to High(APolys[i]) do
      if not IsFinitePt(APolys[i][j]) or (Abs(APolys[i][j].X) > 1E8)
        or (Abs(APolys[i][j].Y) > 1E8) then ok := False;
    if not ok then Continue;
    polys[n] := APolys[i];
    for j := 0 to High(APolys[i]) do
      if (n = 0) and (j = 0) then
      begin
        x0 := APolys[i][j].X; x1 := x0;
        y0 := APolys[i][j].Y; y1 := y0;
      end
      else
      begin
        x0 := Min(x0, APolys[i][j].X);
        x1 := Max(x1, APolys[i][j].X);
        y0 := Min(y0, APolys[i][j].Y);
        y1 := Max(y1, APolys[i][j].Y);
      end;
    Inc(n);
  end;
  SetLength(polys, n);
  if n = 0 then Exit;
  box2 := System.Types.Rect(Floor(x0 + 1E-12), Floor(y0 + 1E-12), Ceil(x1 - 1E-12),
    Ceil(y1 - 1E-12));
  if not IntersectRect(box2, box2, ABox) then Exit;
  { the polygons moved to the box' corner }
  for i := 0 to n - 1 do
  begin
    polys[i] := Copy(polys[i]);
    for j := 0 to High(polys[i]) do
    begin
      polys[i][j].X := polys[i][j].X - box2.Left;
      polys[i][j].Y := polys[i][j].Y - box2.Top;
    end;
  end;
  maxW := box2.Right - box2.Left;
  maxH := box2.Bottom - box2.Top;
  SetLength(scan, maxH + 1);
  SetLength(wind, maxW + 2);
  AllocateScanlines(polys, scan, frags, maxH, maxW - 1);
  for i := 0 to n - 1 do
    for j := 0 to High(polys[i]) do
      if j = 0 then SplitEdgeIntoFragments(polys[i][High(polys[i])], polys[i][0], scan, frags, maxW, maxH)
      else SplitEdgeIntoFragments(polys[i][j - 1], polys[i][j], scan, frags, maxW, maxH);
  SetLength(Result, w * h);
  for i := 0 to maxH do
  begin
    if scan[i].FragCnt = 0 then Continue;
    ProcessScanlineFragments(scan[i], frags, wind);
    xli := scan[i].MinX;
    xri := Min(maxW - 1, scan[i].MaxX + 1);
    row := box2.Top + i - ABox.Top;
    accum := 0;
    for x := xli to xri do
    begin
      accum := accum + wind[x];
      wind[x] := 0;
      if AEvenOdd then
      begin
        v := Trunc((Abs(accum) + CAccumTol) * 255) mod 510;
        if v > 255 then v := 510 - v;
      end
      else
      begin
        v := Trunc((Abs(accum) + CAccumTol) * 255);
        if v > 255 then v := 255;
      end;
      if (row >= 0) and (row < h) then
        Result[row * w + box2.Left + x - ABox.Left] := Byte(v);
    end;
    { what lies past the processed run is left for the next row: nothing (Image32 clears only
      the run; a closed polygon sums to nought over it) }
    for x := xri + 1 to maxW + 1 do wind[x] := 0;
  end;
end;

{ ---------------------------------------------------------------------------------------------- }
{ paints }

function TyRasterSampleBilinear(AImage: TTyBitmap; AX, AY: Double;
  ARepeatX, ARepeatY: Boolean): TTyPixel;
var
  w, h: Integer;

  function PositiveMod(AValue, AModulo: Integer): Integer;
  begin
    Result := AValue mod AModulo;
    if Result < 0 then Inc(Result, AModulo);
  end;

  function At(AXi, AYi: Integer): PTyPixel;
  begin
    Result := AImage.ScanLine[AYi] + AXi;
  end;

  { InterpolateBilinear (bgrablend.pas); nil neighbours are left out }
  function Interpolate(AUL, AUR, ADL, ADR: PTyPixel; AFX, AFY: Integer): TTyPixel;
  var
    w1, w2, w3, w4, alphaW, rSum, gSum, bSum, aSum, aDiv: Cardinal;

    procedure Take(P: PTyPixel; AW: Cardinal);
    begin
      if P = nil then Exit;
      alphaW := P^.alpha * AW;
      Inc(aDiv, AW);
      Inc(aSum, alphaW);
      Inc(rSum, P^.red * alphaW);
      Inc(gSum, P^.green * alphaW);
      Inc(bSum, P^.blue * alphaW);
    end;

  begin
    rSum := 0; gSum := 0; bSum := 0; aSum := 0; aDiv := 0;
    w4 := (Cardinal(AFX) * Cardinal(AFY) + 127) shr 8;
    w3 := Cardinal(AFY) - w4;
    w1 := (256 - Cardinal(AFX)) - w3;
    w2 := Cardinal(AFX) - w4;
    if (AUL <> nil) and (AUR <> nil) and (ADL <> nil) and (ADR <> nil)
      and (AUL^.alpha = AUR^.alpha) and (AUL^.alpha = ADL^.alpha) and (AUR^.alpha = ADR^.alpha) then
    begin
      if AUL^.alpha = 0 then Result := TyPixelTransparent
      else
      begin
        Result.red := (AUL^.red * w1 + AUR^.red * w2 + ADL^.red * w3 + ADR^.red * w4 + 128) shr 8;
        Result.green := (AUL^.green * w1 + AUR^.green * w2 + ADL^.green * w3 + ADR^.green * w4 + 128) shr 8;
        Result.blue := (AUL^.blue * w1 + AUR^.blue * w2 + ADL^.blue * w3 + ADR^.blue * w4 + 128) shr 8;
        Result.alpha := AUL^.alpha;
      end;
      Exit;
    end;
    Take(AUL, w1);
    Take(AUR, w2);
    Take(ADL, w3);
    Take(ADR, w4);
    if aSum < 128 then Result := TyPixelTransparent
    else
    begin
      Result.red := (rSum + aSum shr 1) div aSum;
      Result.green := (gSum + aSum shr 1) div aSum;
      Result.blue := (bSum + aSum shr 1) div aSum;
      if aDiv = 256 then Result.alpha := (aSum + 128) shr 8
      else Result.alpha := (aSum + aDiv shr 1) div aDiv;
    end;
  end;

  { GetPixelCycle256 with both axes repeating }
  function Cycle256(AXi, AYi, AFX, AFY: Integer): TTyPixel;
  var
    x, y, x2, y2: Integer;
  begin
    x := PositiveMod(AXi, w);
    y := PositiveMod(AYi, h);
    if (AFX = 0) and (AFY = 0) then Exit(At(x, y)^);
    x2 := x + 1;
    if x2 = w then x2 := 0;
    y2 := y + 1;
    if y2 = h then y2 := 0;
    Result := Interpolate(At(x, y), At(x2, y), At(x, y2), At(x2, y2), AFX, AFY);
  end;

  { GetPixel256 with smoothBorder: outside the image, transparent neighbours }
  function Plain256(AXi, AYi, AFX, AFY: Integer): TTyPixel;
  var
    ul, ur, dl, dr: PTyPixel;
  begin
    if (AFX = 0) and (AFY = 0) then
    begin
      if (AXi < 0) or (AYi < 0) or (AXi >= w) or (AYi >= h) then Exit(TyPixelTransparent);
      Exit(At(AXi, AYi)^);
    end;
    ul := @TyPixelTransparent; ur := ul; dl := ul; dr := ul;
    if (AYi >= 0) and (AYi < h) then
    begin
      if (AXi >= 0) and (AXi < w) then ul := At(AXi, AYi);
      if (AXi + 1 >= 0) and (AXi + 1 < w) then ur := At(AXi + 1, AYi);
    end;
    if (AYi + 1 >= 0) and (AYi + 1 < h) then
    begin
      if (AXi >= 0) and (AXi < w) then dl := At(AXi, AYi + 1);
      if (AXi + 1 >= 0) and (AXi + 1 < w) then dr := At(AXi + 1, AYi + 1);
    end;
    Result := Interpolate(ul, ur, dl, dr, AFX, AFY);
  end;

var
  ix, iy, fx, fy: Integer;
begin
  w := AImage.Width;
  h := AImage.Height;
  if (w = 0) or (h = 0) or IsNan(AX) or IsNan(AY) then Exit(TyPixelTransparent);
  if (Abs(AX) > 1E7) or (Abs(AY) > 1E7) then Exit(TyPixelTransparent);
  ix := Round(AX * 256);
  iy := Round(AY * 256);
  fx := ix and 255;
  fy := iy and 255;
  ix := (ix - fx) div 256;
  iy := (iy - fy) div 256;
  if not ARepeatX and not ARepeatY then Exit(Plain256(ix, iy, fx, fy));
  if ARepeatX and ARepeatY then Exit(Cycle256(ix, iy, fx, fy));
  if not ARepeatX then
  begin
    if ix < 0 then
    begin
      if ix < -1 then Exit(TyPixelTransparent);
      Result := Cycle256(0, iy, 0, fy);
      Result.alpha := Result.alpha * fx shr 8;
      if Result.alpha = 0 then Result := TyPixelTransparent;
      Exit;
    end;
    if ix >= w - 1 then
    begin
      if ix >= w then Exit(TyPixelTransparent);
      Result := Cycle256(w - 1, iy, 0, fy);
      Result.alpha := Result.alpha * (256 - fx) shr 8;
      if Result.alpha = 0 then Result := TyPixelTransparent;
      Exit;
    end;
  end
  else
  begin
    if iy < 0 then
    begin
      if iy < -1 then Exit(TyPixelTransparent);
      Result := Cycle256(ix, 0, fx, 0);
      Result.alpha := Result.alpha * fy shr 8;
      if Result.alpha = 0 then Result := TyPixelTransparent;
      Exit;
    end;
    if iy >= h - 1 then
    begin
      if iy >= h then Exit(TyPixelTransparent);
      Result := Cycle256(ix, h - 1, fx, 0);
      Result.alpha := Result.alpha * (256 - fy) shr 8;
      if Result.alpha = 0 then Result := TyPixelTransparent;
      Exit;
    end;
  end;
  Result := Cycle256(ix, iy, fx, fy);
end;

{ a gradient's colour at t: BGRA's two-stop ramp (TBGRASimpleGradientWithoutGammaCorrection,
  positions as words) when there are two stops at 0 and 1, its multi-stop ramp
  (TBGRAMultiGradient, positions in 65536ths, integer interpolation) otherwise; padded }
function GradientColorAt(const AStops: TTyRasterStops; AT: Double): TTyPixel;
var
  n, i, posI, curPos, posDiff, p0, p1: Integer;
  w: Integer;
  b, b2: Cardinal;
  c1, c2: TTyPixel;
  posF: Double;

  function StopPos(AIndex: Integer): Integer;
  begin
    Result := Round(AStops[AIndex].Pos * 65536);
  end;

begin
  n := Length(AStops);
  if n = 0 then Exit(TyPixelTransparent);
  if IsNan(AT) then Exit(TyPixelTransparent);
  if (n = 2) and (AStops[0].Pos = 0) and (AStops[1].Pos = 1) then
  begin
    c1 := AStops[0].Color;
    c2 := AStops[1].Color;
    if AT <= 0 then w := 0
    else if AT >= 1 then w := 65535
    else w := Round(AT * 65535);
    if w = 0 then Exit(c1);
    if w = 65535 then Exit(c2);
    b := Cardinal(w) shr 6;
    b2 := 1024 - b;
    Result.red := (c1.red * b2 + c2.red * b + 511) shr 10;
    Result.green := (c1.green * b2 + c2.green * b + 511) shr 10;
    Result.blue := (c1.blue * b2 + c2.blue * b + 511) shr 10;
    Result.alpha := (c1.alpha * b2 + c2.alpha * b + 511) shr 10;
    Exit;
  end;
  posF := AT * 65536;
  if posF < -2147483648.0 then posI := Low(Integer)
  else if posF > 2147483647.0 then posI := High(Integer)
  else posI := Round(posF);
  p0 := StopPos(0);
  p1 := StopPos(n - 1);
  if posI <= p0 then Exit(AStops[0].Color);
  if posI >= p1 then Exit(AStops[n - 1].Color);
  i := 0;
  while (i < n - 2) and (posI >= StopPos(i + 1)) do Inc(i);
  if posI = StopPos(i) then Exit(AStops[i].Color);
  curPos := posI - StopPos(i);
  posDiff := StopPos(i + 1) - StopPos(i);
  c1 := AStops[i].Color;
  c2 := AStops[i + 1].Color;
  Result.red := c1.red + Int64(curPos) * (c2.red - c1.red) div posDiff;
  Result.green := c1.green + Int64(curPos) * (c2.green - c1.green) div posDiff;
  Result.blue := c1.blue + Int64(curPos) * (c2.blue - c1.blue) div posDiff;
  Result.alpha := c1.alpha + Int64(curPos) * (c2.alpha - c1.alpha) div posDiff;
end;

type
  { a paint ready to be sampled at device pixels }
  TPaintSampler = record
    Paint: TTyRasterPaint;
    Inverse: TTyRasterMatrix;
    Valid: Boolean;
    LinDX, LinDY, LinLen2: Double;
  end;

procedure PrepareSampler(const APaint: TTyRasterPaint; out AS_: TPaintSampler);
begin
  AS_.Paint := APaint;
  AS_.Valid := TyRasterInverse(APaint.Matrix, AS_.Inverse);
  AS_.LinDX := APaint.X1 - APaint.X0;
  AS_.LinDY := APaint.Y1 - APaint.Y0;
  AS_.LinLen2 := AS_.LinDX * AS_.LinDX + AS_.LinDY * AS_.LinDY;
end;

{ the canvas' two-circle gradient: the largest t whose circle passes through (AX, AY) with a radius
  of 0 or more; NaN when there is none }
function RadialT(const P: TTyRasterPaint; AX, AY: Double): Double;
var
  cdx, cdy, dr, pdx, pdy, a, b, c, disc, sq, t1, t2: Double;
begin
  cdx := P.X1 - P.X0;
  cdy := P.Y1 - P.Y0;
  dr := P.R1 - P.R0;
  pdx := AX - P.X0;
  pdy := AY - P.Y0;
  a := cdx * cdx + cdy * cdy - dr * dr;
  b := pdx * cdx + pdy * cdy + P.R0 * dr;
  c := pdx * pdx + pdy * pdy - P.R0 * P.R0;
  if Abs(a) < 1E-12 then
  begin
    if b = 0 then Exit(NaN);
    t1 := c / (2 * b);
    if P.R0 + t1 * dr < 0 then Exit(NaN);
    Exit(t1);
  end;
  disc := b * b - a * c;
  if disc < 0 then Exit(NaN);
  sq := Sqrt(disc);
  t1 := (b + sq) / a;
  t2 := (b - sq) / a;
  if t2 > t1 then
  begin
    c := t1; t1 := t2; t2 := c;
  end;
  if P.R0 + t1 * dr >= 0 then Exit(t1);
  if P.R0 + t2 * dr >= 0 then Exit(t2);
  Result := NaN;
end;

{ the paint at the device pixel whose centre is (AX + 0.5, AY + 0.5): AX, AY are BGRA's pixel-centred
  coordinates, as its scanners' ScanAt takes them }
function SampleAt(const AS_: TPaintSampler; AX, AY: Double): TTyPixel;
var
  u: TPt;
  t: Double;
begin
  case AS_.Paint.Kind of
    rpkColor: Result := AS_.Paint.Color;
    rpkLinear:
      begin
        if not AS_.Valid or (AS_.LinLen2 = 0) then Exit(GradientColorAt(AS_.Paint.Stops, 0.5));
        u := MapPt(AS_.Inverse, Pt(AX + 0.5, AY + 0.5));
        t := ((u.X - AS_.Paint.X0) * AS_.LinDX + (u.Y - AS_.Paint.Y0) * AS_.LinDY) / AS_.LinLen2;
        Result := GradientColorAt(AS_.Paint.Stops, t);
      end;
    rpkRadial:
      begin
        if not AS_.Valid then Exit(TyPixelTransparent);
        u := MapPt(AS_.Inverse, Pt(AX + 0.5, AY + 0.5));
        t := RadialT(AS_.Paint, u.X, u.Y);
        if IsNan(t) then Exit(TyPixelTransparent);
        Result := GradientColorAt(AS_.Paint.Stops, t);
      end;
  else
    begin
      if not AS_.Valid or (AS_.Paint.Image = nil) then Exit(TyPixelTransparent);
      u := MapPt(AS_.Inverse, Pt(AX + 0.5, AY + 0.5));
      Result := TyRasterSampleBilinear(AS_.Paint.Image, u.X - 0.5, u.Y - 0.5,
        AS_.Paint.RepeatX, AS_.Paint.RepeatY);
    end;
  end;
end;

{ ---------------------------------------------------------------------------------------------- }
{ laying pixels: BGRA's brushes }

type
  { how one pixel is laid at a coverage word (0..65535), BGRA's brush for the case:
    a colour unclipped: BGRASolidBrushDrawPixels / BGRASolidBrushLinearDrawPixels;
    anything else: BGRAScannerBrushDrawPixels / BGRAScannerBrushLinearDrawPixels over
    TBGRASolidColorMaskScanner (a clipped colour), TBGRATextureMaskScanner (a clipped texture),
    TBGRAOpacityScanner (a texture under a global alpha) or the texture itself }
  TLayer = record
    Linear: Boolean;
    Solid: Boolean;           // a colour, unclipped
    Color: TTyPixel;          // a colour, the global alpha applied
    Expanded: TTyExpandedPixel;
    IsColor: Boolean;
    Clipped: Boolean;
    GlobalAlpha: Byte;
    Sampler: TPaintSampler;
    Nothing: Boolean;         // the brush does nothing
  end;

procedure LayPixel(const L: TLayer; ADest: PTyPixel; AX, AY: Integer; AW: Cardinal;
  AClip: Byte); inline;
var
  b: Byte;
  c: TTyPixel;
begin
  if AW <= $80 then Exit;
  if L.Solid then
  begin
    if not L.Linear then
    begin
      b := TyFastRoundDiv257((Cardinal(L.Expanded.alpha) * AW) shr 16);
      if b = 255 then ADest^ := L.Color
      else TyDrawExpandedPixel(ADest, L.Expanded, b);
    end
    else if AW >= $FF7F then TyFastBlendPixel(ADest, L.Color)
    else
    begin
      c := L.Color;
      c.alpha := TyFastRoundDiv257((Cardinal(c.alpha) * AW) shr 8);
      TyFastBlendPixel(ADest, c);
    end;
    Exit;
  end;
  if L.IsColor then
  begin
    c := L.Color;
    c.alpha := TyApplyOpacity(c.alpha, AClip);
  end
  else
  begin
    c := SampleAt(L.Sampler, AX, AY);
    if L.Clipped then
    begin
      c.alpha := TyApplyOpacity(c.alpha, AClip);
      if L.GlobalAlpha <> 255 then c.alpha := TyApplyOpacity(c.alpha, L.GlobalAlpha);
    end
    else if L.GlobalAlpha <> 255 then
      c.alpha := TyApplyOpacity(c.alpha, L.GlobalAlpha);
  end;
  if AW >= $FF7F then
  begin
    if L.Linear then TyFastBlendPixel(ADest, c) else TyDrawPixel(ADest, c);
  end
  else
  begin
    b := TyFastRoundDiv257(AW);
    if L.Linear then TyFastBlendPixelOpacity(ADest, c, b) else TyDrawPixelOpacity(ADest, c, b);
  end;
end;

procedure PrepareLayer(const APaint: TTyRasterPaint; AClipped, ALinear: Boolean; AGlobalAlpha: Byte;
  out L: TLayer);
begin
  L := Default(TLayer);
  L.Linear := ALinear;
  L.Clipped := AClipped;
  L.GlobalAlpha := AGlobalAlpha;
  L.IsColor := APaint.Kind = rpkColor;
  if L.IsColor then
  begin
    L.Color := APaint.Color;
    L.Color.alpha := TyApplyOpacity(L.Color.alpha, AGlobalAlpha);
    L.Solid := not AClipped;
    L.Expanded := TyGammaExpansion(L.Color);
    L.Nothing := L.Solid and (L.Color.alpha = 0);
  end
  else
    PrepareSampler(APaint, L.Sampler);
end;

{ ---------------------------------------------------------------------------------------------- }
{ TTyRasterImage32 }

function DefaultState: TTyRasterImage32State;
begin
  Result := Default(TTyRasterImage32State);
  Result.Matrix := TyRasterIdentity;
  Result.StrokeMatrix := TyRasterIdentity;
  Result.FillPaint.Kind := rpkColor;
  Result.FillPaint.Color := TyPixelBlack;
  Result.FillPaint.Matrix := TyRasterIdentity;
  Result.StrokePaint := Result.FillPaint;
  Result.LineWidth := 1;
  Result.MiterLimit := 10;
  Result.LineCap := rlcButt;
  Result.LineJoin := rljMiter;
  Result.DashCaps := rdcEachDash;
  Result.GlobalAlpha := 255;
  Result.ShadowColor := TyPixelTransparent;
end;

constructor TTyRasterImage32.Create(ABitmap: TTyBitmap);
begin
  inherited Create(ABitmap);
  FState := DefaultState;
  FLastCoord := EmptyPt;
  FStartCoord := EmptyPt;
end;

function TTyRasterImage32.GetCurrentMatrix: TTyRasterMatrix;
begin
  Result := FState.Matrix;
end;

procedure TTyRasterImage32.SetCurrentMatrix(const AValue: TTyRasterMatrix);
begin
  FState.Matrix := AValue;
end;

function TTyRasterImage32.GetStrokeMatrix: TTyRasterMatrix;
begin
  Result := FState.StrokeMatrix;
end;

procedure TTyRasterImage32.SetStrokeMatrix(const AValue: TTyRasterMatrix);
begin
  FState.StrokeMatrix := AValue;
end;

function TTyRasterImage32.GetLineWidth: Double;
begin
  Result := FState.LineWidth;
end;

procedure TTyRasterImage32.SetLineWidth(AValue: Double);
begin
  FState.LineWidth := AValue;
end;

function TTyRasterImage32.GetLineCap: TTyRasterLineCap;
begin
  Result := FState.LineCap;
end;

procedure TTyRasterImage32.SetLineCap(AValue: TTyRasterLineCap);
begin
  FState.LineCap := AValue;
end;

function TTyRasterImage32.GetLineJoin: TTyRasterLineJoin;
begin
  Result := FState.LineJoin;
end;

procedure TTyRasterImage32.SetLineJoin(AValue: TTyRasterLineJoin);
begin
  FState.LineJoin := AValue;
end;

function TTyRasterImage32.GetMiterLimit: Double;
begin
  Result := FState.MiterLimit;
end;

procedure TTyRasterImage32.SetMiterLimit(AValue: Double);
begin
  FState.MiterLimit := AValue;
end;

function TTyRasterImage32.GetGlobalAlpha: Double;
begin
  Result := FState.GlobalAlpha / 255;
end;

{ BGRA's SetGlobalAlpha: Round(alpha * 255), clamped }
procedure TTyRasterImage32.SetGlobalAlpha(AValue: Double);
begin
  if AValue < 0 then FState.GlobalAlpha := 0
  else if AValue > 1 then FState.GlobalAlpha := 255
  else FState.GlobalAlpha := Round(AValue * 255);
end;

function TTyRasterImage32.GetCompositeOperation: Integer;
begin
  Result := FCompositeOp;
end;

procedure TTyRasterImage32.SetCompositeOperation(AValue: Integer);
begin
  FCompositeOp := AValue;
end;

{ ---- path ---- }

procedure TTyRasterImage32.AddPoint(const APoint: TTyRasterPoint);
begin
  if FPtCount = Length(FPts) then SetLength(FPts, (Length(FPts) + 1) * 2);
  FPts[FPtCount] := APoint;
  Inc(FPtCount);
end;

procedure TTyRasterImage32.AddDevicePoints(const APoints: TTyRasterPath; AReverse: Boolean);
var
  i: Integer;
begin
  if AReverse then
    for i := High(APoints) downto 0 do AddPoint(APoints[i])
  else
    for i := 0 to High(APoints) do AddPoint(APoints[i]);
end;

function TTyRasterImage32.ApplyMatrix(AX, AY: Double): TTyRasterPoint;
begin
  Result := MapPt(FState.Matrix, Pt(AX, AY));
end;

function TTyRasterImage32.PenPos(ADefaultX, ADefaultY: Double): TTyRasterPoint;
begin
  if IsEmptyPt(FLastCoord) then Result := Pt(ADefaultX, ADefaultY)
  else Result := FLastCoord;
end;

procedure TTyRasterImage32.BeginPath;
begin
  FPtCount := 0;
  FLastCoord := EmptyPt;
  FStartCoord := EmptyPt;
end;

procedure TTyRasterImage32.ClosePath;
var
  i: Integer;
begin
  if FPtCount = 0 then Exit;
  i := FPtCount - 1;
  while (i > 0) and not IsEmptyPt(FPts[i - 1]) do Dec(i);
  AddPoint(FPts[i]);
  FLastCoord := FStartCoord;
end;

procedure TTyRasterImage32.MoveTo(AX, AY: Double);
begin
  if (FPtCount <> 0) and not IsEmptyPt(FPts[FPtCount - 1]) then AddPoint(EmptyPt);
  AddPoint(ApplyMatrix(AX, AY));
  FStartCoord := Pt(AX, AY);
  FLastCoord := FStartCoord;
end;

procedure TTyRasterImage32.LineTo(AX, AY: Double);
begin
  AddPoint(ApplyMatrix(AX, AY));
  FLastCoord := Pt(AX, AY);
end;

procedure TTyRasterImage32.BezierCurveTo(AC1X, AC1Y, AC2X, AC2Y, AX, AY: Double);
var
  p0: TPt;
begin
  p0 := PenPos(AC1X, AC1Y);
  AddDevicePoints(CubicPoints(ApplyMatrix(p0.X, p0.Y), ApplyMatrix(AC1X, AC1Y),
    ApplyMatrix(AC2X, AC2Y), ApplyMatrix(AX, AY)), False);
  FLastCoord := Pt(AX, AY);
end;

procedure TTyRasterImage32.QuadraticCurveTo(ACX, ACY, AX, AY: Double);
var
  p0: TPt;
begin
  p0 := PenPos(ACX, ACY);
  AddDevicePoints(QuadraticPoints(ApplyMatrix(p0.X, p0.Y), ApplyMatrix(ACX, ACY),
    ApplyMatrix(AX, AY)), False);
  FLastCoord := Pt(AX, AY);
end;

{ BGRA's arc(x, y, radius, startAngleRadCW, endAngleRadCW, anticlockwise): the arc computed on the
  device radii along the matrix' two axes (made unit), then put on the axes at the centre }
procedure TTyRasterImage32.Arc(ACX, ACY, ARadius, AStartRad, AEndRad: Double;
  AAnticlockwise: Boolean);
var
  m, unitAffine: TTyRasterMatrix;
  v1, v2: TPt;
  len1, len2, rx, ry, s, e, t: Double;
  c: TPt;
  pts: TPtArray;
begin
  m := FState.Matrix;
  v1 := Pt(m[1, 1], m[2, 1]);
  v2 := Pt(m[1, 2], m[2, 2]);
  len1 := PtLen(v1);
  len2 := PtLen(v2);
  rx := len1 * ARadius;
  ry := len2 * ARadius;
  if len1 <> 0 then v1 := PtMul(v1, 1 / len1);
  if len2 <> 0 then v2 := PtMul(v2, 1 / len2);
  c := MapPt(m, Pt(ACX, ACY));
  unitAffine := TyRasterMatrix(v1.X, v2.X, c.X, v1.Y, v2.Y, c.Y);
  s := -AStartRad;
  e := -AEndRad;
  if not AAnticlockwise then
  begin
    t := s; s := e; e := t;
    pts := MapPts(unitAffine, ComputeArcRad(0, 0, rx, ry, s, e));
    AddDevicePoints(pts, True);
  end
  else
  begin
    pts := MapPts(unitAffine, ComputeArcRad(0, 0, rx, ry, s, e));
    AddDevicePoints(pts, False);
  end;
  FLastCoord := Pt(ACX + Cos(AEndRad) * ARadius, ACY + Sin(AEndRad) * ARadius);
end;

{ BGRA's arc(TArcDef): the unit arc under translate, rotate, scale }
procedure TTyRasterImage32.ArcEllipse(ACX, ACY, ARX, ARY, AXAngleRad, AStartRad, AEndRad: Double;
  AAnticlockwise: Boolean);
var
  saved: TTyRasterMatrix;
  e: TPt;
begin
  if (ARX = 0) and (ARY = 0) then
  begin
    LineTo(ACX, ACY);
    Exit;
  end;
  saved := FState.Matrix;
  Translate(ACX, ACY);
  Rotate(AXAngleRad);
  Scale(ARX, ARY);
  Arc(0, 0, 1, AStartRad, AEndRad, AAnticlockwise);
  FState.Matrix := saved;
  e := MapPt(TyRasterRotation(AXAngleRad), Pt(Cos(AEndRad) * ARX, Sin(AEndRad) * ARY));
  FLastCoord := Pt(e.X + ACX, e.Y + ACY);
end;

function TTyRasterImage32.SubPaths: TTyRasterPaths;
begin
  Result := SplitPolys(Copy(FPts, 0, FPtCount));
end;

function TTyRasterImage32.CurrentPath: TTyRasterPaths;
begin
  Result := SubPaths;
end;

{ BGRA's IsPointInPolygon: every sub-path closed; crossings of a ray to the right }
function TTyRasterImage32.IsPointInPath(AX, AY: Double; ARule: TTyRasterFillRule): Boolean;
var
  polys: TTyRasterPaths;
  i, j, k, wind: Integer;
  a, b: TPt;
  x: Double;
begin
  Result := False;
  if FPtCount <= 2 then Exit;
  polys := SubPaths;
  wind := 0;
  for i := 0 to High(polys) do
  begin
    k := Length(polys[i]);
    if k < 2 then Continue;
    for j := 0 to k - 1 do
    begin
      a := polys[i][j];
      b := polys[i][(j + 1) mod k];
      if (a.Y <= AY) = (b.Y <= AY) then Continue;
      x := a.X + (AY - a.Y) * (b.X - a.X) / (b.Y - a.Y);
      if x > AX then
      begin
        if b.Y > a.Y then Inc(wind) else Dec(wind);
        if ARule = rfrEvenOdd then wind := wind and 1;
      end;
    end;
  end;
  if ARule = rfrEvenOdd then Result := Odd(wind) else Result := wind <> 0;
end;

{ ---- state ---- }

procedure TTyRasterImage32.Save;
begin
  if FStackCount = Length(FStack) then SetLength(FStack, FStackCount * 2 + 4);
  FStack[FStackCount] := FState;
  Inc(FStackCount);
end;

procedure TTyRasterImage32.Restore;
begin
  if FStackCount = 0 then Exit;
  Dec(FStackCount);
  FState := FStack[FStackCount];
  FStack[FStackCount] := Default(TTyRasterImage32State);
end;

procedure TTyRasterImage32.SetFillPaint(const APaint: TTyRasterPaint);
begin
  FState.FillPaint := APaint;
end;

procedure TTyRasterImage32.SetStrokePaint(const APaint: TTyRasterPaint);
begin
  FState.StrokePaint := APaint;
end;

{ the canvas' lineStyle: an odd pattern said twice; nonsense makes a solid line }
procedure TTyRasterImage32.SetLineDash(const APattern: array of Double; APhase: Double;
  ACaps: TTyRasterDashCaps);
var
  n, i: Integer;
  total: Double;
  d: TDoubleArray;
begin
  FState.Dash := nil;
  FState.DashPhase := 0;
  FState.DashCaps := ACaps;
  n := Length(APattern);
  if n = 0 then Exit;
  total := 0;
  for i := 0 to n - 1 do
  begin
    if IsNan(APattern[i]) or IsInfinite(APattern[i]) or (APattern[i] < 0) then Exit;
    total := total + APattern[i];
  end;
  if not (total > 0) then Exit;
  if Odd(n) then
  begin
    SetLength(d, 2 * n);
    for i := 0 to n - 1 do
    begin
      d[i] := APattern[i];
      d[n + i] := APattern[i];
    end;
  end
  else
  begin
    SetLength(d, n);
    for i := 0 to n - 1 do d[i] := APattern[i];
  end;
  FState.Dash := d;
  if not (IsNan(APhase) or IsInfinite(APhase)) then FState.DashPhase := APhase;
end;

procedure TTyRasterImage32.SetShadow(const AColor: TTyPixel; ABlur, AOffsetX, AOffsetY: Double);
begin
  FState.ShadowColor := AColor;
  FState.ShadowBlur := ABlur;
  FState.ShadowOffsetX := AOffsetX;
  FState.ShadowOffsetY := AOffsetY;
end;

procedure TTyRasterImage32.ClearShadow;
begin
  FState.ShadowColor := TyPixelTransparent;
  FState.ShadowBlur := 0;
  FState.ShadowOffsetX := 0;
  FState.ShadowOffsetY := 0;
end;

{ BGRA's hasShadow }
function TTyRasterImage32.HasShadow: Boolean;
begin
  Result := (TyApplyOpacity(FState.ShadowColor.alpha, FState.GlobalAlpha) <> 0)
    and ((FState.ShadowBlur <> 0) or (FState.ShadowOffsetX <> 0) or (FState.ShadowOffsetY <> 0));
end;

function TTyRasterImage32.ClipValue(AX, AY: Integer): Byte;
begin
  if not FState.ClipOn then Exit(255);
  if (AX < FState.ClipBox.Left) or (AY < FState.ClipBox.Top) or (AX >= FState.ClipBox.Right)
    or (AY >= FState.ClipBox.Bottom) then Exit(0);
  if FState.ClipMask = nil then Exit(255);
  Result := FState.ClipMask[(AY - FState.ClipBox.Top) * (FState.ClipBox.Right - FState.ClipBox.Left)
    + (AX - FState.ClipBox.Left)];
end;

{ ---- strokes ---- }

{ THE STROKE'S POLYGONS. The solid pen: TBGRAPenStroker.ComputePolylineAutocycle over the whole
  path, in the pen's space (the stroke matrix, its translation and zoom taken out) at the width times
  the zoom. A dash: rdcPathEnds is BGRA's pen style (ApplyPenStyle cuts the stroke); rdcEachDash,
  or a pattern with a zero entry, is the painter's StrokeDashPhased: each sub-path walked in the
  pen's space from the phase, every dash an open sub-path stroked with the solid pen (a dash of no
  length a stub, nothing under a butt cap). }
function TTyRasterImage32.StrokeOutline: TTyRasterPaths;
var
  sm, m, mi: TTyRasterMatrix;
  zoom, width, unitLen, period, pos, left, segLen, ox: Double;
  identity, hasZero, onDash, open, flat: Boolean;
  pen, flatOut, dash: TPtArray;
  penStyle: TDoubleArray;
  pat: TDoubleArray;
  i, j, s, e, di, nd, t: Integer;
  dir: TPt;
  dashes: array of TPtArray;

  procedure Put(const AP: TPt);
  begin
    if nd >= Length(dash) then SetLength(dash, nd * 2 + 8);
    dash[nd] := AP;
    Inc(nd);
  end;

  procedure Emit;
  var
    q: Integer;
  begin
    if nd = 0 then Exit;
    q := 1;
    while (q < nd) and PtEq(dash[q], dash[0]) do Inc(q);
    if q = nd then
    begin
      if flat then
      begin
        nd := 0;
        Exit;
      end;
      Put(PtAdd(dash[0], PtMul(dir, unitLen * 1E-3)));
    end;
    SetLength(dashes, Length(dashes) + 1);
    dashes[High(dashes)] := Copy(dash, 0, nd);
    nd := 0;
  end;

  function Along(const A, B: TPt; AFrac: Double): TPt;
  begin
    Result := Pt(A.X + (B.X - A.X) * AFrac, A.Y + (B.Y - A.Y) * AFrac);
  end;

begin
  Result := nil;
  if (FPtCount = 0) or (FState.LineWidth = 0) then Exit;
  sm := FState.StrokeMatrix;
  sm[1, 3] := 0;
  sm[2, 3] := 0;
  zoom := Max(Sqrt(Sqr(sm[1, 1]) + Sqr(sm[2, 1])), Sqrt(Sqr(sm[1, 2]) + Sqr(sm[2, 2])));
  m := sm;
  if zoom > 0 then m := TyRasterMultiply(sm, TyRasterScaling(1 / zoom, 1 / zoom));
  if not TyRasterInverse(m, mi) then
  begin
    m := TyRasterIdentity;
    mi := TyRasterIdentity;
  end;
  identity := (m[1, 1] = 1) and (m[1, 2] = 0) and (m[2, 1] = 0) and (m[2, 2] = 1);
  width := FState.LineWidth * zoom;
  { a pen of no size in device pixels (a degenerate stroke matrix) draws nothing; the dash walker
    below would not advance }
  if not (width > 0) or IsInfinite(width) then Exit;
  if identity then pen := Copy(FPts, 0, FPtCount)
  else pen := MapPts(mi, Copy(FPts, 0, FPtCount));

  penStyle := nil;
  hasZero := False;
  for i := 0 to High(FState.Dash) do
    if FState.Dash[i] = 0 then hasZero := True;
  if (Length(FState.Dash) > 0) and (FState.DashCaps = rdcPathEnds) and not hasZero then
  begin
    { BGRA's pen style: in widths, from the start of each piece the stroker flushes }
    SetLength(penStyle, Length(FState.Dash));
    for i := 0 to High(penStyle) do penStyle[i] := FState.Dash[i] / FState.LineWidth;
    flatOut := ComputeWidePolyPolyline(pen, width, FState.LineCap, FState.LineJoin, penStyle,
      FState.MiterLimit);
  end
  else if Length(FState.Dash) > 0 then
  begin
    { the painter's StrokeDashPhased }
    SetLength(pat, Length(FState.Dash));
    for i := 0 to High(pat) do pat[i] := FState.Dash[i] / FState.LineWidth;
    period := 0;
    for i := 0 to High(pat) do period := period + pat[i];
    pos := FState.DashPhase / FState.LineWidth;
    pos := pos - Floor(pos / period) * period;
    if (pos >= period) or (pos < 0) then pos := 0;
    unitLen := FState.LineWidth * zoom;
    flat := FState.LineCap = rlcButt;
    dashes := nil;
    dash := nil;
    nd := 0;
    dir := Pt(1, 0);
    s := 0;
    while s <= High(pen) do
    begin
      if IsEmptyPt(pen[s]) then
      begin
        Inc(s);
        Continue;
      end;
      e := s;
      while (e < High(pen)) and not IsEmptyPt(pen[e + 1]) do Inc(e);
      di := 0;
      left := pat[0] * unitLen;
      ox := pos * unitLen;
      while ox > 0 do
      begin
        if ox < left then
        begin
          left := left - ox;
          ox := 0;
        end
        else
        begin
          ox := ox - left;
          di := (di + 1) mod Length(pat);
          left := pat[di] * unitLen;
        end;
      end;
      onDash := not Odd(di);
      open := False;
      nd := 0;
      for j := s to e - 1 do
      begin
        segLen := Sqrt(Sqr(pen[j + 1].X - pen[j].X) + Sqr(pen[j + 1].Y - pen[j].Y));
        if not (segLen > 0) then Continue;
        dir := Pt((pen[j + 1].X - pen[j].X) / segLen, (pen[j + 1].Y - pen[j].Y) / segLen);
        ox := 0;
        while ox < segLen do
        begin
          if onDash and not open then
          begin
            Put(Along(pen[j], pen[j + 1], ox / segLen));
            open := True;
          end;
          if segLen - ox <= left then
          begin
            left := left - (segLen - ox);
            ox := segLen;
            if onDash then Put(pen[j + 1]);
          end
          else
          begin
            ox := ox + left;
            if onDash then
            begin
              Put(Along(pen[j], pen[j + 1], ox / segLen));
              Emit;
              open := False;
            end;
            di := (di + 1) mod Length(pat);
            left := pat[di] * unitLen;
            onDash := not Odd(di);
          end;
        end;
      end;
      if open then Emit;
      nd := 0;
      s := e + 1;
    end;
    flatOut := nil;
    for i := 0 to High(dashes) do
    begin
      dash := ComputeWidePolylinePoints(dashes[i], width, FState.LineCap, FState.LineJoin, nil,
        FState.MiterLimit);
      if Length(dash) = 0 then Continue;
      j := Length(flatOut);
      if j > 0 then
      begin
        SetLength(flatOut, j + 1 + Length(dash));
        flatOut[j] := EmptyPt;
        Inc(j);
      end
      else
        SetLength(flatOut, Length(dash));
      for t := 0 to High(dash) do flatOut[j + t] := dash[t];
    end;
  end
  else
    flatOut := ComputeWidePolyPolyline(pen, width, FState.LineCap, FState.LineJoin, nil,
      FState.MiterLimit);
  if not identity then flatOut := MapPts(m, flatOut);
  Result := SplitPolys(flatOut);
end;

{ ---- laying a shape ---- }

procedure TTyRasterImage32.LayCoverage(const ABox: TRect; const ACov: TBytes;
  const APaint: TTyRasterPaint);
var
  L: TLayer;
  x, y, w: Integer;
  row: PByte;
  p: PTyPixel;
  m: Byte;
begin
  if ACov = nil then Exit;
  PrepareLayer(APaint, FState.ClipOn, linearBlend, FState.GlobalAlpha, L);
  if L.Nothing then Exit;
  w := ABox.Right - ABox.Left;
  for y := ABox.Top to ABox.Bottom - 1 do
  begin
    row := @ACov[(y - ABox.Top) * w];
    p := Bitmap.ScanLine[y] + ABox.Left;
    for x := ABox.Left to ABox.Right - 1 do
    begin
      if row^ <> 0 then
      begin
        m := ClipValue(x, y);
        if m <> 0 then LayPixel(L, p, x, y, Cardinal(row^) * 257, m);
      end;
      Inc(row);
      Inc(p);
    end;
  end;
end;

procedure TTyRasterImage32.PaintPolygons(const APolys: TTyRasterPaths; AEvenOdd: Boolean;
  const APaint: TTyRasterPaint);
var
  box, r: TRect;
  cov: TBytes;
begin
  if Length(APolys) = 0 then Exit;
  if HasShadow then CastShadow(APolys, AEvenOdd, APaint);
  if FCompositeOp <> 0 then
  begin
    BlendOp(APolys, AEvenOdd, APaint);
    Exit;
  end;
  if not PolysBounds(APolys, box) then Exit;
  if not IntersectRect(r, box, Bitmap.ClipRect) then Exit;
  if FState.ClipOn and not IntersectRect(r, r, FState.ClipBox) then Exit;
  cov := Coverage(APolys, r, AEvenOdd);
  LayCoverage(r, cov, APaint);
end;

procedure TTyRasterImage32.Fill(ARule: TTyRasterFillRule);
begin
  if FPtCount = 0 then Exit;
  PaintPolygons(SubPaths, ARule = rfrEvenOdd, FState.FillPaint);
end;

procedure TTyRasterImage32.Stroke;
begin
  if (FPtCount = 0) or not (FState.LineWidth > 0) then Exit;
  PaintPolygons(StrokeOutline, False, FState.StrokePaint);
end;

procedure TTyRasterImage32.DrawImage(AImage: TTyBitmap; const AImageToUser: TTyRasterMatrix);
var
  m: TTyRasterMatrix;
  poly: TTyRasterPaths;
  w, h: Double;
begin
  if (AImage = nil) or (AImage.Width = 0) or (AImage.Height = 0) then Exit;
  m := TyRasterMultiply(FState.Matrix, AImageToUser);
  w := AImage.Width;
  h := AImage.Height;
  SetLength(poly, 1);
  SetLength(poly[0], 4);
  poly[0][0] := MapPt(m, Pt(0, 0));
  poly[0][1] := MapPt(m, Pt(w, 0));
  poly[0][2] := MapPt(m, Pt(w, h));
  poly[0][3] := MapPt(m, Pt(0, h));
  PaintPolygons(poly, False, Pattern(AImage, False, False, AImageToUser));
end;

{ ---- clip ---- }

{ BGRA's clip: a mask the clip's coverage, each new clip applied to it (ApplyOpacity); an empty path
  clips everything. A path that is one axis-aligned rectangle on whole device pixels only narrows
  the clip's box: its coverage is 255 inside and 0 outside, which is what BGRA's mask would hold. }
procedure TTyRasterImage32.Clip(ARule: TTyRasterFillRule);
var
  polys: TTyRasterPaths;
  q: TTyRasterPath;
  surface, box, nb: TRect;
  cov, mask: TBytes;
  x, y, nw, ow, k: Integer;
  isRect: Boolean;
  x0, y0, x1, y1: Double;

  function Whole(AV: Double): Boolean;
  begin
    Result := Abs(AV - Round(AV)) < 1E-9;
  end;

begin
  surface := System.Types.Rect(0, 0, Bitmap.Width, Bitmap.Height);
  if not FState.ClipOn then
  begin
    FState.ClipOn := True;
    FState.ClipBox := surface;
    FState.ClipMask := nil;
  end;
  polys := SubPaths;
  if (FPtCount = 0) or (Length(polys) = 0) then
  begin
    FState.ClipBox := System.Types.Rect(0, 0, 0, 0);
    FState.ClipMask := nil;
    Exit;
  end;
  { one rectangle on whole pixels? }
  isRect := False;
  if Length(polys) = 1 then
  begin
    q := polys[0];
    k := Length(q);
    if (k = 5) and PtEq(q[4], q[0]) then k := 4;
    if k = 4 then
    begin
      x0 := Min(Min(q[0].X, q[1].X), Min(q[2].X, q[3].X));
      x1 := Max(Max(q[0].X, q[1].X), Max(q[2].X, q[3].X));
      y0 := Min(Min(q[0].Y, q[1].Y), Min(q[2].Y, q[3].Y));
      y1 := Max(Max(q[0].Y, q[1].Y), Max(q[2].Y, q[3].Y));
      isRect := Whole(x0) and Whole(x1) and Whole(y0) and Whole(y1);
      for k := 0 to 3 do
        if not ((q[k].X = x0) or (q[k].X = x1)) or not ((q[k].Y = y0) or (q[k].Y = y1)) then
          isRect := False;
      if isRect then
        isRect := ((q[0].X = q[1].X) and (q[1].Y = q[2].Y) and (q[2].X = q[3].X) and (q[3].Y = q[0].Y))
          or ((q[0].Y = q[1].Y) and (q[1].X = q[2].X) and (q[2].Y = q[3].Y) and (q[3].X = q[0].X));
      if isRect and ((x1 <= x0) or (y1 <= y0)) then
      begin
        FState.ClipBox := System.Types.Rect(0, 0, 0, 0);
        FState.ClipMask := nil;
        Exit;
      end;
      if isRect then
      begin
        if (x0 < -1E8) or (y0 < -1E8) or (x1 > 1E8) or (y1 > 1E8) then isRect := False
        else box := System.Types.Rect(Round(x0), Round(y0), Round(x1), Round(y1));
      end;
    end;
  end;
  if not isRect then
  begin
    if not PolysBounds(polys, box) then
    begin
      FState.ClipBox := System.Types.Rect(0, 0, 0, 0);
      FState.ClipMask := nil;
      Exit;
    end;
  end;
  if not IntersectRect(nb, FState.ClipBox, box) or not IntersectRect(nb, nb, surface) then
  begin
    FState.ClipBox := System.Types.Rect(0, 0, 0, 0);
    FState.ClipMask := nil;
    Exit;
  end;
  nw := nb.Right - nb.Left;
  ow := FState.ClipBox.Right - FState.ClipBox.Left;
  if isRect then
  begin
    if FState.ClipMask <> nil then
    begin
      SetLength(mask, nw * (nb.Bottom - nb.Top));
      for y := nb.Top to nb.Bottom - 1 do
        Move(FState.ClipMask[(y - FState.ClipBox.Top) * ow + (nb.Left - FState.ClipBox.Left)],
          mask[(y - nb.Top) * nw], nw);
      FState.ClipMask := mask;
    end;
    FState.ClipBox := nb;
    Exit;
  end;
  cov := Coverage(polys, nb, ARule = rfrEvenOdd);
  SetLength(mask, nw * (nb.Bottom - nb.Top));
  for y := nb.Top to nb.Bottom - 1 do
    for x := nb.Left to nb.Right - 1 do
    begin
      if cov = nil then k := 0 else k := cov[(y - nb.Top) * nw + (x - nb.Left)];
      if FState.ClipMask = nil then mask[(y - nb.Top) * nw + (x - nb.Left)] := Byte(k)
      else mask[(y - nb.Top) * nw + (x - nb.Left)] := TyApplyOpacity(
        FState.ClipMask[(y - FState.ClipBox.Top) * ow + (x - FState.ClipBox.Left)], Byte(k));
    end;
  FState.ClipBox := nb;
  FState.ClipMask := mask;
end;

{ ---- compositing operations: the painter's BlendCanvasOp (TyControls 591575de, 8683) ---- }

procedure TTyRasterImage32.BlendOp(const APolys: TTyRasterPaths; AEvenOdd: Boolean;
  const APaint: TTyRasterPaint);
var
  sampler: TPaintSampler;
  tex: Boolean;
  paint, sp: TTyPixel;
  ga, cov, sa, sr, sg, sb, da, dr, dg, db, oa, orr, og, ob, ccov, fa, fb, nr, ng, nb: Double;
  box, area: TRect;
  covMask: TBytes;
  x, y, w: Integer;
  p: PTyPixel;
  op: Integer;
  cm: Byte;
begin
  op := FCompositeOp;
  tex := APaint.Kind <> rpkColor;
  paint := APaint.Color;
  if tex then PrepareSampler(APaint, sampler);
  ga := FState.GlobalAlpha / 255;
  if ((ga <= 0) or (not tex and (paint.alpha = 0))) and not BlendClearsOutside(op) then Exit;
  if not PolysBounds(APolys, box) then Exit;
  if BlendClearsOutside(op) then area := Bitmap.ClipRect
  else if not IntersectRect(area, box, Bitmap.ClipRect) then Exit;
  if FState.ClipOn and not IntersectRect(area, area, FState.ClipBox) then Exit;
  if (area.Right <= area.Left) or (area.Bottom <= area.Top) then Exit;
  covMask := Coverage(APolys, area, AEvenOdd);
  w := area.Right - area.Left;
  for y := area.Top to area.Bottom - 1 do
  begin
    p := Bitmap.ScanLine[y] + area.Left;
    for x := area.Left to area.Right - 1 do
    begin
      if covMask = nil then cm := 0 else cm := covMask[(y - area.Top) * w + (x - area.Left)];
      if op >= 20 then
      begin
        ccov := 1;
        if FState.ClipOn then ccov := ClipValue(x, y) / 255;
        if ccov > 0 then
        begin
          cov := cm / 255;
          if (cov > 0) or BlendClearsOutside(op) then
          begin
            if cov > 0 then
            begin
              if tex then sp := SampleAt(sampler, x, y) else sp := paint;
              sa := sp.alpha / 255 * ga * cov;
            end
            else
            begin
              sp := TyPixelTransparent;
              sa := 0;
            end;
            sr := sp.red / 255 * sa;
            sg := sp.green / 255 * sa;
            sb := sp.blue / 255 * sa;
            da := p^.alpha / 255;
            dr := p^.red / 255 * da;
            dg := p^.green / 255 * da;
            db := p^.blue / 255 * da;
            PorterDuffOf(op, sa, da, fa, fb);
            oa := sa * fa + da * fb;
            orr := sr * fa + dr * fb;
            og := sg * fa + dg * fb;
            ob := sb * fa + db * fb;
            if ccov < 1 then
            begin
              oa := ccov * oa + (1 - ccov) * da;
              orr := ccov * orr + (1 - ccov) * dr;
              og := ccov * og + (1 - ccov) * dg;
              ob := ccov * ob + (1 - ccov) * db;
            end;
            if oa > 0 then
            begin
              p^.red := Max(0, Min(255, Round(orr / oa * 255)));
              p^.green := Max(0, Min(255, Round(og / oa * 255)));
              p^.blue := Max(0, Min(255, Round(ob / oa * 255)));
              p^.alpha := Min(255, Round(oa * 255));
            end
            else
              p^ := TyPixelTransparent;
          end;
        end;
        Inc(p);
        Continue;
      end;
      cov := cm / 255;
      if FState.ClipOn then cov := cov * ClipValue(x, y) / 255;
      if cov > 0 then
      begin
        if tex then sp := SampleAt(sampler, x, y) else sp := paint;
        sa := sp.alpha / 255 * ga * cov;
        if sa > 0 then
        begin
          sr := sp.red / 255 * sa;
          sg := sp.green / 255 * sa;
          sb := sp.blue / 255 * sa;
          da := p^.alpha / 255;
          dr := p^.red / 255 * da;
          dg := p^.green / 255 * da;
          db := p^.blue / 255 * da;
          if op = 1 then
          begin
            oa := Min(1.0, sa + da);
            orr := Min(1.0, sr + dr);
            og := Min(1.0, sg + dg);
            ob := Min(1.0, sb + db);
          end
          else
          begin
            oa := sa + da - sa * da;
            if (da > 0) and (op >= 13) then
            begin
              BlendNonSeparable(op, dr / da, dg / da, db / da, sp.red / 255,
                sp.green / 255, sp.blue / 255, nr, ng, nb);
              orr := sr * (1 - da) + dr * (1 - sa) + sa * da * nr;
              og := sg * (1 - da) + dg * (1 - sa) + sa * da * ng;
              ob := sb * (1 - da) + db * (1 - sa) + sa * da * nb;
            end
            else if da > 0 then
            begin
              orr := sr * (1 - da) + dr * (1 - sa) + sa * da * BlendChannel(op, dr / da, sp.red / 255);
              og := sg * (1 - da) + dg * (1 - sa) + sa * da * BlendChannel(op, dg / da, sp.green / 255);
              ob := sb * (1 - da) + db * (1 - sa) + sa * da * BlendChannel(op, db / da, sp.blue / 255);
            end
            else
            begin
              orr := sr;
              og := sg;
              ob := sb;
            end;
          end;
          if oa > 0 then
          begin
            p^.red := Min(255, Round(orr / oa * 255));
            p^.green := Min(255, Round(og / oa * 255));
            p^.blue := Min(255, Round(ob / oa * 255));
            p^.alpha := Min(255, Round(oa * 255));
          end;
        end;
      end;
      Inc(p);
    end;
  end;
end;

{ ---- shadows: the painter's CastCanvasShadow (8360) and ShadowComposite (8227) ---- }

{ ABuf (0..1) blurred, through the clip, laid in AColour under nothing: the shadow's frame is AW x AH
  pixels, its top-left at (ALeft, ATop); ACell 0: ABuf is the frame's own pixels (averaged onto
  cells when the blur is wide); ACell s > 0: ABuf is already the frame on cells of s x s }
procedure TTyRasterImage32.ShadowComposite(var ABuf: array of Single; AW, AH, ALeft, ATop: Integer;
  ASigma: Double; const AColour: TTyPixel; ACell: Integer);
var
  x0, y0, x1, y1, x, y, w, h: Integer;
  v: Double;
  s, lw, lh, ix, iy, jy, fx0: Integer;
  low: array of Single;
  line: array of Double;
  fx, fy, inv: Double;
  colX0: array of Integer;
  colF: array of Double;
  m: Byte;
  c: TTyPixel;
  p: PTyPixel;
  clip: TRect;
begin
  if AColour.alpha = 0 then Exit;
  if ACell > 0 then s := ACell else s := ShadowCellSize(ASigma);
  lw := (AW + s - 1) div s;
  lh := (AH + s - 1) div s;
  if s > 1 then
  begin
    SetLength(low, lw * lh);
    if ACell > 0 then
      for x := 0 to High(low) do low[x] := ABuf[x]
    else
    begin
      for y := 0 to AH - 1 do
      begin
        iy := (y div s) * lw;
        for x := 0 to AW - 1 do
        begin
          v := ABuf[y * AW + x];
          if v <> 0 then low[iy + x div s] := low[iy + x div s] + v;
        end;
      end;
      inv := 1 / (s * s);
      for x := 0 to High(low) do low[x] := low[x] * inv;
    end;
    ShadowBlur(low, lw, lh, ASigma / s);
  end
  else
    ShadowBlur(ABuf, AW, AH, ASigma);
  x0 := Max(ALeft, 0);
  y0 := Max(ATop, 0);
  x1 := Min(ALeft + AW, Bitmap.Width);
  y1 := Min(ATop + AH, Bitmap.Height);
  w := x1 - x0;
  h := y1 - y0;
  if (w <= 0) or (h <= 0) then Exit;
  if s > 1 then
  begin
    SetLength(colX0, w);
    SetLength(colF, w);
    for x := 0 to w - 1 do
    begin
      fx := (x0 + x - ALeft + 0.5) / s - 0.5;
      if fx < 0 then fx := 0;
      ix := Trunc(fx);
      if ix >= lw - 1 then
      begin
        colX0[x] := lw - 1;
        colF[x] := 0;
      end
      else
      begin
        colX0[x] := ix;
        colF[x] := fx - ix;
      end;
    end;
    SetLength(line, lw + 1);
  end;
  clip := Bitmap.ClipRect;
  for y := 0 to h - 1 do
  begin
    if (y0 + y < clip.Top) or (y0 + y >= clip.Bottom) then Continue;
    if s > 1 then
    begin
      fy := (y0 + y - ATop + 0.5) / s - 0.5;
      if fy < 0 then fy := 0;
      iy := Trunc(fy);
      if iy >= lh - 1 then
      begin
        iy := lh - 1;
        jy := iy;
        fy := 0;
      end
      else
      begin
        jy := iy + 1;
        fy := fy - iy;
      end;
      for ix := 0 to lw - 1 do
        line[ix] := low[iy * lw + ix] * (1 - fy) + low[jy * lw + ix] * fy;
      line[lw] := line[lw - 1];
    end;
    p := Bitmap.ScanLine[y0 + y] + x0;
    for x := 0 to w - 1 do
    begin
      if s > 1 then
      begin
        fx0 := colX0[x];
        v := line[fx0] + (line[fx0 + 1] - line[fx0]) * colF[x];
      end
      else
        v := ABuf[(y0 + y - ATop) * AW + (x0 + x - ALeft)];
      if FState.ClipOn then v := v * ClipValue(x0 + x, y0 + y) / 255;
      if (v > 0) and (x0 + x >= clip.Left) and (x0 + x < clip.Right) then
      begin
        if v >= 1 then m := 255 else m := Round(v * 255);
        if m <> 0 then
        begin
          { FillMask: TBGRASolidColorMaskScanner's pixel, laid by the canvas' draw mode }
          c := AColour;
          c.alpha := TyApplyOpacity(c.alpha, m);
          if linearBlend then TyFastBlendPixel(p, c) else TyDrawPixel(p, c);
        end;
      end;
      Inc(p);
    end;
  end;
end;

procedure TTyRasterImage32.CastShadow(const APolys: TTyRasterPaths; AEvenOdd: Boolean;
  const APaint: TTyRasterPaint);
var
  tex: Boolean;
  sampler: TPaintSampler;
  sigma, ox, oy, ga, f: Double;
  minx, miny, maxx, maxy: Double;
  pad, i, j, x, y, w, h, x0, y0, x1, y1, s, lw, lh: Integer;
  buf: array of Single;
  poly: TTyRasterPaths;
  cov: TBytes;
  seen: Boolean;
begin
  tex := APaint.Kind <> rpkColor;
  if tex then PrepareSampler(APaint, sampler);
  if not tex and (APaint.Color.alpha = 0) then Exit;
  ga := FState.GlobalAlpha / 255;
  if ga <= 0 then Exit;
  sigma := FState.ShadowBlur / 2;
  ox := FState.ShadowOffsetX;
  oy := FState.ShadowOffsetY;
  seen := False;
  minx := 0; miny := 0; maxx := 0; maxy := 0;
  for i := 0 to High(APolys) do
    for j := 0 to High(APolys[i]) do
    begin
      { BGRA's pixel-centred coordinates: half a pixel less }
      if not seen then
      begin
        minx := APolys[i][j].X - 0.5; maxx := minx;
        miny := APolys[i][j].Y - 0.5; maxy := miny;
        seen := True;
      end
      else
      begin
        minx := Min(minx, APolys[i][j].X - 0.5);
        maxx := Max(maxx, APolys[i][j].X - 0.5);
        miny := Min(miny, APolys[i][j].Y - 0.5);
        maxy := Max(maxy, APolys[i][j].Y - 0.5);
      end;
    end;
  if not seen then Exit;
  pad := ShadowPad(sigma);
  x0 := Max(Floor(minx + ox) - 1 - pad, -pad);
  y0 := Max(Floor(miny + oy) - 1 - pad, -pad);
  x1 := Min(Ceil(maxx + ox) + 2 + pad, Bitmap.Width + pad);
  y1 := Min(Ceil(maxy + oy) + 2 + pad, Bitmap.Height + pad);
  w := x1 - x0;
  h := y1 - y0;
  if (w <= 0) or (h <= 0) or (Int64(w) * h > 64 * 1024 * 1024) then Exit;
  s := ShadowCellSize(sigma);
  lw := (w + s - 1) div s;
  lh := (h + s - 1) div s;
  { the polygons moved onto the frame (corner coordinates), on cells when the blur is wide }
  SetLength(poly, Length(APolys));
  for i := 0 to High(APolys) do
  begin
    SetLength(poly[i], Length(APolys[i]));
    for j := 0 to High(APolys[i]) do
      poly[i][j] := Pt((APolys[i][j].X + ox - x0) / s, (APolys[i][j].Y + oy - y0) / s);
  end;
  cov := Coverage(poly, System.Types.Rect(0, 0, lw, lh), AEvenOdd);
  SetLength(buf, lw * lh);
  if not tex then f := APaint.Color.alpha / 255 * ga else f := 0;
  if cov <> nil then
    for y := 0 to lh - 1 do
      for x := 0 to lw - 1 do
      begin
        if cov[y * lw + x] = 0 then Continue;
        if tex then
          buf[y * lw + x] := cov[y * lw + x] / 255
            * SampleAt(sampler, (x + 0.5) * s - 0.5 + x0 - ox, (y + 0.5) * s - 0.5 + y0 - oy).alpha
            / 255 * ga
        else
          buf[y * lw + x] := cov[y * lw + x] / 255 * f;
      end;
  ShadowComposite(buf, w, h, x0, y0, sigma, FState.ShadowColor, s);
end;

{ the painter's CastShadowOf (9000): ShadowComposite over the mask's alpha }
procedure TTyRasterImage32.ShadowOfAlpha(AMask: TTyBitmap; ALeft, ATop: Integer;
  const AColor: TTyPixel; ABlur: Double; AOffsetX, AOffsetY: Integer);
var
  sigma: Double;
  pad, w, h, x, y: Integer;
  buf: array of Single;
  p: PTyPixel;
begin
  if (AMask = nil) or (AMask.Width <= 0) or (AMask.Height <= 0) or (AColor.alpha = 0) then Exit;
  if IsNan(ABlur) or IsInfinite(ABlur) or (ABlur < 0) then ABlur := 0;
  sigma := ABlur / 2;
  pad := ShadowPad(sigma);
  w := AMask.Width + 2 * pad;
  h := AMask.Height + 2 * pad;
  SetLength(buf, w * h);
  for y := 0 to AMask.Height - 1 do
  begin
    p := AMask.ScanLine[y];
    for x := 0 to AMask.Width - 1 do
    begin
      if p^.alpha <> 0 then buf[(y + pad) * w + x + pad] := p^.alpha / 255;
      Inc(p);
    end;
  end;
  ShadowComposite(buf, w, h, ALeft + AOffsetX - pad, ATop + AOffsetY - pad, sigma, AColor, 0);
end;

{ ---- hairlines: the painter's StrokeHairline (7233), FastStrokePen and FastStrokeBrush ---- }

function TTyRasterImage32.StrokeHairline: Boolean;
const
  HairChordTol = Double(0.05);
  HairChordRun = 8;
var
  m: TTyRasterMatrix;
  a, b, c, d, zx, zy, w, ext: Double;
  L: TLayer;
  clip: TRect;
  bw, nTouched, i, s, e, k, n, mm, aa, x, y, idx: Integer;
  hc: THairCtx;
  closed: Boolean;
  q, qs: array of TPt;
  pts: TPtArray;

  function Covers(AA, AK: Integer): Boolean;
  var
    dx, dy, l2, lim, ex, ey, cr, dt: Double;
    ii: Integer;
  begin
    Result := False;
    dx := q[AK].X - q[AA].X;
    dy := q[AK].Y - q[AA].Y;
    l2 := dx * dx + dy * dy;
    if l2 = 0 then Exit;
    lim := HairChordTol * HairChordTol * l2;
    for ii := AA + 1 to AK - 1 do
    begin
      ex := q[ii].X - q[AA].X;
      ey := q[ii].Y - q[AA].Y;
      cr := ex * dy - ey * dx;
      if cr * cr > lim then Exit;
      dt := ex * dx + ey * dy;
      if (dt < 0) or (dt > l2) then Exit;
    end;
    Result := True;
  end;

  procedure Cell(AX, AY: Integer; AV: Double);
  var
    kk, v: Integer;
  begin
    if (AX < clip.Left) or (AX >= clip.Right) or (AY < clip.Top) or (AY >= clip.Bottom) then Exit;
    v := Round(AV * 65535);
    if v <= 0 then Exit;
    kk := AY * bw + AX;
    if GHairCov[kk] = 0 then
    begin
      if nTouched >= Length(GHairTouched) then SetLength(GHairTouched, 2 * nTouched + 4096);
      GHairTouched[nTouched] := kk;
      Inc(nTouched);
    end
    else
      v := v + GHairCov[kk];
    if v > 65535 then v := 65535;
    GHairCov[kk] := v;
  end;

  function Pushed(const AEnd, AFrom: TPt): TPt;
  var
    ddx, ddy, l: Double;
  begin
    Result := AEnd;
    ddx := AEnd.X - AFrom.X;
    ddy := AEnd.Y - AFrom.Y;
    l := Sqrt(ddx * ddx + ddy * ddy);
    if l > 0 then
    begin
      Result.X := AEnd.X + ddx / l * ext;
      Result.Y := AEnd.Y + ddy / l * ext;
    end;
  end;

begin
  Result := False;
  { FastStrokePen }
  if (FState.StrokePaint.Kind <> rpkColor) or HasShadow or (FCompositeOp <> 0)
    or (Length(FState.Dash) > 0) then Exit;
  m := FState.StrokeMatrix;
  a := m[1, 1];
  b := m[2, 1];
  c := m[1, 2];
  d := m[2, 2];
  zx := Sqrt(a * a + b * b);
  zy := Sqrt(c * c + d * d);
  if not (zx > 0) or (Abs(zx - zy) > 1E-6 * zx) or (Abs(a * c + b * d) > 1E-6 * zx * zx) then Exit;
  w := FState.LineWidth * zx;
  if not ((w > 0) and not IsInfinite(w)) or not (w < 1) then Exit;
  Result := True;
  if FPtCount = 0 then Exit;
  { FastStrokeBrush }
  PrepareLayer(FState.StrokePaint, FState.ClipOn, linearBlend, FState.GlobalAlpha, L);
  if L.Nothing then Exit;
  bw := Bitmap.Width;
  clip := Bitmap.ClipRect;
  if Length(GHairCov) < bw * Bitmap.Height then SetLength(GHairCov, bw * Bitmap.Height);
  nTouched := 0;
  hc.W := w;
  hc.Bw := bw;
  hc.Clip := clip;
  hc.NTouched := 0;
  case FState.LineCap of
    rlcSquare: ext := w / 2;
    rlcRound: ext := w * Pi / 8;
  else
    ext := 0;
  end;
  { BGRA's points: pixel-centred }
  SetLength(pts, FPtCount);
  for i := 0 to FPtCount - 1 do
    if IsEmptyPt(FPts[i]) then pts[i] := FPts[i]
    else pts[i] := Pt(FPts[i].X - 0.5, FPts[i].Y - 0.5);
  try
    s := 0;
    while s <= High(pts) do
    begin
      e := s;
      while (e <= High(pts)) and not IsEmptyPt(pts[e]) do Inc(e);
      if Length(q) < e - s then
      begin
        SetLength(q, e - s);
        SetLength(qs, e - s);
      end;
      n := 0;
      for i := s to e - 1 do
        if (n = 0) or (pts[i].X <> q[n - 1].X) or (pts[i].Y <> q[n - 1].Y) then
        begin
          q[n] := pts[i];
          Inc(n);
        end;
      if n > 2 then
      begin
        qs[0] := q[0];
        mm := 1;
        aa := 0;
        for i := 2 to n - 1 do
          if (i - aa > HairChordRun) or not Covers(aa, i) then
          begin
            qs[mm] := q[i - 1];
            Inc(mm);
            aa := i - 1;
          end;
        qs[mm] := q[n - 1];
        Inc(mm);
        for i := 0 to mm - 1 do q[i] := qs[i];
        n := mm;
      end;
      if n = 1 then
      begin
        if FState.LineCap = rlcSquare then Cell(Floor(q[0].X + 0.5), Floor(q[0].Y + 0.5), w * w)
        else if FState.LineCap = rlcRound then
          Cell(Floor(q[0].X + 0.5), Floor(q[0].Y + 0.5), Pi * w * w / 4);
      end
      else if n > 1 then
      begin
        closed := (n > 2) and PtEq(q[0], q[n - 1]);
        if not closed and (ext > 0) then
        begin
          q[0] := Pushed(q[0], q[1]);
          q[n - 1] := Pushed(q[n - 1], q[n - 2]);
        end;
        hc.NTouched := nTouched;
        for i := 0 to n - 2 do HairSegment(hc, q[i].X, q[i].Y, q[i + 1].X, q[i + 1].Y);
        nTouched := hc.NTouched;
      end;
      s := e + 1;
    end;
    for k := 0 to nTouched - 1 do
    begin
      idx := GHairTouched[k];
      y := idx div bw;
      x := idx - y * bw;
      LayPixel(L, Bitmap.ScanLine[y] + x, x, y, GHairCov[idx], ClipValue(x, y));
    end;
  finally
    for k := 0 to nTouched - 1 do GHairCov[GHairTouched[k]] := 0;
  end;
end;

{ ---- coverage in a colour (text): TTyGdiTextRenderer's and TyLayKeptText's blend ---- }

procedure TTyRasterImage32.BlendCoverage(AX, AY, AWidth, AHeight: Integer; ACoverage: PByte;
  AStride, ABytesPerPixel: Integer; const AColor: TTyPixel; AClipped: Boolean);
var
  c, ink: TTyPixel;
  clip: TRect;
  x, y, dx, dy, cr, cg, cb, cov, a, v, ir, ig, ib, ca: Integer;
  src: PByte;
  d: PTyPixel;
  mclip: Byte;
begin
  if (ACoverage = nil) or (AWidth <= 0) or (AHeight <= 0) then Exit;
  if (ABytesPerPixel <> 1) and (ABytesPerPixel <> 3) then Exit;
  c := AColor;
  if AClipped then c.alpha := TyApplyOpacity(c.alpha, FState.GlobalAlpha);
  if c.alpha = 0 then Exit;
  ink := c;
  ir := c.red;
  ig := c.green;
  ib := c.blue;
  ca := c.alpha;
  clip := Bitmap.ClipRect;
  for y := 0 to AHeight - 1 do
  begin
    dy := AY + y;
    if (dy < clip.Top) or (dy >= clip.Bottom) then Continue;
    src := ACoverage + NativeInt(y) * AStride;
    for x := 0 to AWidth - 1 do
    begin
      dx := AX + x;
      if ABytesPerPixel = 3 then
      begin
        cr := src[x * 3];
        cg := src[x * 3 + 1];
        cb := src[x * 3 + 2];
      end
      else
      begin
        cr := src[x];
        cg := cr;
        cb := cr;
      end;
      if (cr = 0) and (cg = 0) and (cb = 0) then Continue;
      if (dx < clip.Left) or (dx >= clip.Right) then Continue;
      if AClipped and FState.ClipOn then
      begin
        mclip := ClipValue(dx, dy);
        if mclip = 0 then Continue;
        cr := TyApplyOpacity(cr, mclip);
        cg := TyApplyOpacity(cg, mclip);
        cb := TyApplyOpacity(cb, mclip);
      end;
      d := Bitmap.ScanLine[dy] + dx;
      if (ABytesPerPixel = 3) and (d^.alpha = 255) then
      begin
        v := d^.red;
        d^.red := v + (ir - v) * (cr * ca div 255) div 255;
        v := d^.green;
        d^.green := v + (ig - v) * (cg * ca div 255) div 255;
        v := d^.blue;
        d^.blue := v + (ib - v) * (cb * ca div 255) div 255;
        Continue;
      end;
      cov := (cr + cg + cb) div 3;
      if cov > 0 then
      begin
        a := cov * ca div 255;
        if a > 0 then
        begin
          ink.alpha := a;
          TyFastBlendPixel(d, ink);
        end;
      end;
    end;
  end;
end;

initialization
  { Image32's thinnest stroke; nothing here strokes through Image32, but a caller of this copy
    should not find thin lines widened }
  MinStrokeWidth := 0;
  TyRegisterBitmapCanvas2D(TTyRasterImage32);

end.
