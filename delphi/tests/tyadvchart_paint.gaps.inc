{ SCENES FOR WHAT THE TESTS LEAVE OUT: the painter's members the chart uses that neither TyControls'
  tests nor the chart's draw through a bare painter -- each of the 25 blend operators, the dash's phase,
  the three caps and the three joins with the miter limit, radial ramps in a frame, the four repeats of a
  pattern, path clips nested in the state stack, the shadows of fills and of strokes, CastShadowOf, the
  tooltip's FillBackground / StrokeBorder / DropShadow, FastStrokes' hairlines, the pen's own matrix,
  the ramp along a stroke, the kept stroke and the stroke by distance. Chart settings (white ground,
  linear blend, fast strokes) unless a group says otherwise. }

const
  GBlendOps: array[0..24] of string = ('lighter', 'multiply', 'screen', 'overlay', 'darken', 'lighten',
    'color-dodge', 'color-burn', 'hard-light', 'soft-light', 'difference', 'exclusion', 'hue',
    'saturation', 'color', 'luminosity', 'source-in', 'source-out', 'source-atop', 'destination-over',
    'destination-in', 'destination-out', 'destination-atop', 'xor', 'copy');

var
  GBlendOp: Integer;

{ a destination with colour and alpha: two ramps crossed, the right half half-clear }
procedure BlendGround(P: TTyPainter);
var
  stops: array of TTyGradStop;
begin
  SetLength(stops, 3);
  stops[0] := Stop(0, TyRGBA(255, 40, 40, 255));
  stops[1] := Stop(0.5, TyRGBA(40, 200, 80, 255));
  stops[2] := Stop(1, TyRGBA(40, 60, 255, 255));
  P.BeginPath;
  P.RectPath(0, 0, 50, 60);
  P.FillPathGradient(stops, 0, 0, 0, 60, 0);
  stops[0] := Stop(0, TyRGBA(255, 220, 0, 140));
  stops[1] := Stop(0.5, TyRGBA(0, 200, 220, 90));
  stops[2] := Stop(1, TyRGBA(120, 0, 160, 200));
  P.BeginPath;
  P.RectPath(50, 0, 100, 60);
  P.FillPathGradient(stops, 50, 0, 50, 60, 0);
end;

procedure GapBlend(P: TTyPainter);
begin
  BlendGround(P);
  P.SaveState;
  P.BeginPath;
  P.RectPath(4, 4, 96, 56);
  P.ClipPath;
  P.SetBlendMode(GBlendOps[GBlendOp]);
  P.BeginPath;
  P.CirclePath(38, 30, 20);
  P.FillPath(TyRGBA(240, 150, 30, 200));
  P.BeginPath;
  P.MoveTo(55, 8);
  P.LineTo(92, 52);
  P.StrokePath(TyRGBA(30, 90, 230, 255), 6);
  P.SetBlendMode('');
  P.RestoreState;
end;

procedure GapBlend0(P: TTyPainter); begin GBlendOp := 0; GapBlend(P); end;
procedure GapBlend1(P: TTyPainter); begin GBlendOp := 1; GapBlend(P); end;
procedure GapBlend2(P: TTyPainter); begin GBlendOp := 2; GapBlend(P); end;
procedure GapBlend3(P: TTyPainter); begin GBlendOp := 3; GapBlend(P); end;
procedure GapBlend4(P: TTyPainter); begin GBlendOp := 4; GapBlend(P); end;
procedure GapBlend5(P: TTyPainter); begin GBlendOp := 5; GapBlend(P); end;
procedure GapBlend6(P: TTyPainter); begin GBlendOp := 6; GapBlend(P); end;
procedure GapBlend7(P: TTyPainter); begin GBlendOp := 7; GapBlend(P); end;
procedure GapBlend8(P: TTyPainter); begin GBlendOp := 8; GapBlend(P); end;
procedure GapBlend9(P: TTyPainter); begin GBlendOp := 9; GapBlend(P); end;
procedure GapBlend10(P: TTyPainter); begin GBlendOp := 10; GapBlend(P); end;
procedure GapBlend11(P: TTyPainter); begin GBlendOp := 11; GapBlend(P); end;
procedure GapBlend12(P: TTyPainter); begin GBlendOp := 12; GapBlend(P); end;
procedure GapBlend13(P: TTyPainter); begin GBlendOp := 13; GapBlend(P); end;
procedure GapBlend14(P: TTyPainter); begin GBlendOp := 14; GapBlend(P); end;
procedure GapBlend15(P: TTyPainter); begin GBlendOp := 15; GapBlend(P); end;
procedure GapBlend16(P: TTyPainter); begin GBlendOp := 16; GapBlend(P); end;
procedure GapBlend17(P: TTyPainter); begin GBlendOp := 17; GapBlend(P); end;
procedure GapBlend18(P: TTyPainter); begin GBlendOp := 18; GapBlend(P); end;
procedure GapBlend19(P: TTyPainter); begin GBlendOp := 19; GapBlend(P); end;
procedure GapBlend20(P: TTyPainter); begin GBlendOp := 20; GapBlend(P); end;
procedure GapBlend21(P: TTyPainter); begin GBlendOp := 21; GapBlend(P); end;
procedure GapBlend22(P: TTyPainter); begin GBlendOp := 22; GapBlend(P); end;
procedure GapBlend23(P: TTyPainter); begin GBlendOp := 23; GapBlend(P); end;
procedure GapBlend24(P: TTyPainter); begin GBlendOp := 24; GapBlend(P); end;

{ a blend with a shadow, an element alpha and a ramp: the operator over each of them }
procedure GapBlendMixed(P: TTyPainter);
var
  stops: array of TTyGradStop;
begin
  BlendGround(P);
  P.SaveState;
  P.SetElementAlpha(0.7);
  P.SetShadow(TyRGBA(0, 0, 0, 200), 6, 3, 3);
  P.SetBlendMode('screen');
  SetLength(stops, 2);
  stops[0] := Stop(0, TyRGBA(255, 255, 255, 255));
  stops[1] := Stop(1, TyRGBA(255, 0, 128, 120));
  P.BeginPath;
  P.CirclePath(50, 30, 22);
  P.FillPathGradient(stops, 50, 30, 0, 0, 22);
  P.SetBlendMode('');
  P.RestoreState;
end;

{ ---- dashes, caps, joins ---- }

procedure GapDashPhases(P: TTyPainter);
var
  k: Integer;
begin
  for k := 0 to 7 do
  begin
    P.SaveState;
    case k mod 3 of
      0: P.SetLineCap(tlcButt);
      1: P.SetLineCap(tlcRound);
      2: P.SetLineCap(tlcSquare);
    end;
    P.SetLineDash([8, 4, 2, 4], k * 1.75 - 3);
    P.BeginPath;
    P.MoveTo(10, 10 + k * 12);
    P.LineTo(130, 14 + k * 12);
    P.LineTo(190, 6 + k * 12);
    P.StrokePath(TyRGBA(20, 60, 160, 255), 1 + (k mod 4) * 1.5);
    P.RestoreState;
  end;
end;

procedure GapDashCurves(P: TTyPainter);
begin
  P.SetLineDash([10, 5], 7);
  P.SetLineCap(tlcRound);
  P.BeginPath;
  P.MoveTo(10, 80);
  P.CurveTo(40, 0, 100, 160, 190, 40);
  P.StrokePath(TyRGBA(200, 60, 20, 255), 3);
  P.SetLineDash([1, 3]);
  P.BeginPath;
  P.MoveTo(10, 100);
  P.QuadTo(100, 20, 190, 100);
  P.StrokePath(TyRGBA(20, 20, 20, 255), 2);
  P.SetLineDash([6, 2], 0);
  P.BeginPath;
  P.CirclePath(100, 60, 30);
  P.StrokePath(TyRGBA(20, 160, 60, 255), 2);
end;

procedure GapCapsJoins(P: TTyPainter);
var
  c, j: Integer;
  x, y: Double;
begin
  for c := 0 to 2 do
    for j := 0 to 2 do
    begin
      x := 15 + j * 70;
      y := 15 + c * 45;
      P.SaveState;
      case c of
        0: P.SetLineCap(tlcButt);
        1: P.SetLineCap(tlcRound);
        2: P.SetLineCap(tlcSquare);
      end;
      case j of
        0: P.SetLineJoin(tljMiter, 10);
        1: P.SetLineJoin(tljRound);
        2: P.SetLineJoin(tljBevel);
      end;
      P.BeginPath;
      P.MoveTo(x, y + 25);
      P.LineTo(x + 20, y);
      P.LineTo(x + 40, y + 25);
      P.LineTo(x + 50, y + 5);
      P.StrokePath(TyRGBA(40, 40, 140, 255), 7);
      P.RestoreState;
    end;
end;

procedure GapMiterLimits(P: TTyPainter);
const
  CLimit: array[0..4] of Double = (1, 1.5, 2, 4, 10);
var
  k: Integer;
begin
  for k := 0 to 4 do
  begin
    P.SaveState;
    P.SetLineJoin(tljMiter, CLimit[k]);
    P.BeginPath;
    P.MoveTo(10 + k * 50, 70);
    P.LineTo(30 + k * 50, 15);
    P.LineTo(40 + k * 50, 70);
    P.StrokePath(TyRGBA(160, 40, 40, 255), 6);
    P.BeginPath;
    P.MoveTo(10 + k * 50, 110);
    P.LineTo(30 + k * 50, 85);
    P.LineTo(50 + k * 50, 110);
    P.StrokePath(TyRGBA(40, 120, 40, 255), 4);
    P.RestoreState;
  end;
end;

{ ---- ramps ---- }

procedure GapRadialFrame(P: TTyPainter);
var
  stops: array of TTyGradStop;
begin
  SetLength(stops, 3);
  stops[0] := Stop(0, TyRGBA(255, 255, 255, 255));
  stops[1] := Stop(0.4, TyRGBA(250, 200, 40, 255));
  stops[2] := Stop(1, TyRGBA(200, 30, 60, 255));
  { a radial ramp in the frame of a box that is no square (the chart's fractions of the bounding box:
    an ellipse), under a turned transform }
  P.SaveState;
  P.Translate(80, 60);
  P.RotateBy(0.3);
  P.BeginPath;
  P.RectPath(-70, -50, 70, 50);
  P.FillPathGradient(stops, 0.5, 0.5, 0.5, 0.5, 0.5, [140, 0, 0, 100, -70, -50]);
  P.RestoreState;
  { a linear ramp in a box's frame, turned the other way }
  stops[1] := Stop(0.5, TyRGBA(40, 200, 220, 255));
  P.SaveState;
  P.Translate(225, 60);
  P.RotateBy(-0.2);
  P.BeginPath;
  P.RoundRectPath(-65, -50, 65, 50, 8);
  P.FillPathGradient(stops, 0, 0, 1, 1, 0, [130, 0, 0, 100, -65, -50]);
  P.RestoreState;
  { radial ramps, plain: centred as the chart's (the inner circle at the outer one's centre), its centre
    off the shape's; and a canvas' two circles, the inner one off the centre inside the outer one }
  P.BeginPath;
  P.CirclePath(80, 170, 45);
  P.FillPathGradient(stops, 65, 160, 65, 160, 50);
  P.BeginPath;
  P.RectPath(150, 125, 290, 215);
  P.FillPathGradient(stops, 200, 160, 220, 170, 60);
end;

procedure GapStrokeRamps(P: TTyPainter);
var
  stops: array of TTyGradStop;
begin
  SetLength(stops, 2);
  stops[0] := Stop(0, TyRGBA(84, 112, 198, 255));
  stops[1] := Stop(1, TyRGBA(238, 102, 102, 255));
  P.SetLineJoin(tljRound);
  P.BeginPath;
  P.MoveTo(10, 90);
  P.LineTo(60, 20);
  P.LineTo(110, 80);
  P.LineTo(190, 15);
  P.StrokePathGradient(stops, 10, 0, 190, 0, 0, 5);
  P.BeginPath;
  P.CirclePath(100, 110, 30);
  P.StrokePathGradient(stops, 0.5, 0.5, 0.5, 0.5, 0.5, 6, [60, 0, 0, 60, 70, 80]);
end;

{ ---- patterns ---- }

var
  GRepeat: string;

procedure GapPattern(P: TTyPainter);
begin
  P.BeginPath;
  P.RectPath(4, 4, 76, 56);
  P.FillPathPattern(GTile, GRepeat, [1.5, 0.4, -0.4, 1.5, 20, 14]);
  P.BeginPath;
  P.CirclePath(110, 30, 25);
  P.FillPathPattern(GTile, GRepeat, [2, 0, 0, 2, 100, 20]);
end;

procedure GapPatternRepeat(P: TTyPainter); begin GRepeat := 'repeat'; GapPattern(P); end;
procedure GapPatternRepeatX(P: TTyPainter); begin GRepeat := 'repeat-x'; GapPattern(P); end;
procedure GapPatternRepeatY(P: TTyPainter); begin GRepeat := 'repeat-y'; GapPattern(P); end;
procedure GapPatternNoRepeat(P: TTyPainter); begin GRepeat := 'no-repeat'; GapPattern(P); end;

{ the chart's decal and image symbols: a pattern under a turned, scaled transform, and an image
  fill through FillPathWith with an element alpha }
procedure GapPatternTransform(P: TTyPainter);
var
  f: TTyFill;
begin
  P.SaveState;
  P.Translate(60, 50);
  P.RotateBy(0.5);
  P.ScaleBy(1.3, 0.8);
  P.BeginPath;
  P.RectPath(-40, -30, 40, 30);
  P.FillPathPattern(GTile, 'repeat', [1, 0, 0, 1, 0, 0]);
  P.RestoreState;
  f := Default(TTyFill);
  f.Kind := tfkImage;
  f.ImagePath := GCheckerFile;
  f.ImageMode := timCover;
  P.SaveState;
  P.SetElementAlpha(0.6);
  P.BeginPath;
  P.EllipsePath(160, 50, 35, 25);
  P.FillPathWith(f, Rect(125, 25, 195, 75));
  P.RestoreState;
end;

{ ---- clips ---- }

procedure GapNestedClips(P: TTyPainter);
var
  i: Integer;
begin
  P.SaveState;
  P.BeginPath;
  P.CirclePath(100, 70, 60);
  P.ClipPath;
  P.BeginPath;
  P.RectPath(0, 0, 200, 140);
  P.FillPath(TyRGBA(220, 230, 250, 255));
  P.SaveState;
  P.BeginPath;
  StarAt(P, 100, 70, 60, 25, 6);
  P.ClipPath(tfrEvenOdd);
  for i := 0 to 9 do
  begin
    P.BeginPath;
    P.RectPath(i * 20, 0, i * 20 + 10, 140);
    P.FillPath(TyRGBA(200, 40, 40, 255));
  end;
  P.SaveState;
  P.Translate(100, 70);
  P.RotateBy(0.4);
  P.ClipRect(Rect(-40, -15, 40, 15));
  P.BeginPath;
  P.RectPath(-100, -100, 100, 100);
  P.FillPath(TyRGBA(30, 30, 30, 200));
  P.RestoreState;
  { the star clip back, the turned one gone }
  P.BeginPath;
  P.RectPath(0, 60, 200, 80);
  P.FillPath(TyRGBA(40, 160, 40, 255));
  P.RestoreState;
  { the circle clip only }
  P.BeginPath;
  P.RectPath(90, 0, 110, 140);
  P.FillPath(TyRGBA(40, 40, 200, 160));
  P.RestoreState;
  { no clip }
  P.BeginPath;
  P.RectPath(0, 0, 200, 6);
  P.FillPath(TyRGBA(0, 0, 0, 255));
end;

{ ---- shadows of fills and strokes, of a picture ---- }

procedure GapShadows(P: TTyPainter);
begin
  P.SaveState;
  P.SetShadow(TyRGBA(0, 0, 0, 160), 8, 4, 4);
  P.BeginPath;
  P.RoundRectPath(20, 20, 90, 70, 6);
  P.FillPath(TyRGBA(84, 112, 198, 255));
  P.SetShadow(TyRGBA(200, 0, 0, 200), 3, -3, 5);
  P.SetLineDash([6, 3]);
  P.BeginPath;
  P.MoveTo(110, 30);
  P.LineTo(190, 60);
  P.LineTo(120, 90);
  P.StrokePath(TyRGBA(40, 40, 40, 255), 3);
  P.SetLineDash([]);
  P.SetShadow(TyRGBA(0, 80, 0, 255), 12, 0, 0);
  P.BeginPath;
  P.CirclePath(60, 115, 18);
  P.FillAndStrokePath(TyRGBA(145, 204, 117, 255), TyRGBA(255, 255, 255, 255), 2);
  P.RestoreState;
  P.BeginPath;
  P.RectPath(130, 100, 180, 130);
  P.FillPath(TyRGBA(250, 200, 88, 255));
end;

procedure GapCastShadowOf(P: TTyPainter);
var
  mask: TTyBitmap;
  mp: TTyPainter;
  sc: TTyCanvasScale;
begin
  { a text's glyphs drawn on a mask of their own, its shadow cast through the clip (the chart's
    TyCastTextShadow) }
  sc.Scale := P.DeviceScale;
  sc.DeviceUnits := False;
  mask := NewBitmap(120 * P.DeviceScale, 40 * P.DeviceScale, 0);
  try
    mp := TTyPainter.Create;
    try
      mp.BeginPaintOnScaled(nil, Rect(0, 0, 120, 40), P.PPI, mask, sc);
      mp.Bitmap.Canvas2D.linearBlend := True;
      mp.DrawTextRotated('Shadowed ' + ZhWord, '', 16, 700, TyRGBA(30, 30, 30, 255), 60, 20, 0, taCenter,
        tlCenter);
      mp.EndPaint;
    finally
      mp.Free;
    end;
    P.SaveState;
    P.ClipRect(Rect(0, 0, 150, 70));
    P.CastShadowOf(mask, 20 * P.DeviceScale, 10 * P.DeviceScale, TyRGBA(0, 0, 120, 200), 4, 3, 3);
    P.CastShadowOf(mask, 20 * P.DeviceScale, 40 * P.DeviceScale, TyRGBA(200, 0, 0, 255), 0, 2, 2);
    P.RestoreState;
    P.DrawTextRotated('Shadowed ' + ZhWord, '', 16, 700, TyRGBA(30, 30, 30, 255), 80, 30, 0, taCenter,
      tlCenter);
  finally
    mask.Free;
  end;
end;

{ ---- the tooltip's frame: FillBackground / StrokeBorder / DropShadow and its lines ---- }

procedure GapTooltip(P: TTyPainter);
var
  f: TTyFill;
begin
  P.DropShadow(Rect(20, 15, 200, 105), 4, TyRGBA(0, 0, 0, 51), 10, Point(1, 2));
  P.FillBackground(Rect(20, 15, 200, 105), SolidFill(TyRGBA(255, 255, 255, 242)), 4, True);
  P.StrokeBorder(Rect(20, 15, 200, 105), 4, 1, TyRGBA(84, 112, 198, 255));
  P.BeginPath;
  P.CirclePath(34, 40, 5);
  P.FillPath(TyRGBA(84, 112, 198, 255));
  P.DrawText(Rect(44, 30, 190, 50), 'Series A', '', 10, 400, TyRGBA(102, 102, 102, 255), taLeftJustify,
    tlCenter, True);
  P.DrawText(Rect(44, 30, 190, 50), '1,234', '', 10, 700, TyRGBA(102, 102, 102, 255), taRightJustify,
    tlCenter, True);
  P.DrawText(Rect(30, 55, 190, 100), 'Line one' + #13#10 + ZhWord + ' two', '', 10, 400,
    TyRGBA(102, 102, 102, 255), taLeftJustify, tlTop, False, 0, False, True);
  { a gradient frame with corners of their own, and one whose border is wide }
  f := Default(TTyFill);
  f.Kind := tfkLinearGradient;
  f.GradFrom := TyRGBA(50, 50, 50, 230);
  f.GradTo := TyRGBA(20, 20, 60, 230);
  SetLength(f.GradStops, 3);
  f.GradStops[0] := Stop(0, f.GradFrom);
  f.GradStops[1] := Stop(0.3, TyRGBA(80, 30, 30, 230));
  f.GradStops[2] := Stop(1, f.GradTo);
  f.GradAngleDeg := 90;
  P.DropShadow(Rect(215, 15, 330, 75), 8, TyRGBA(0, 0, 0, 120), 4, Point(0, 3));
  P.FillBackground(Rect(215, 15, 330, 75), f, TyCorners(8, 2, 12, 0));
  P.StrokeBorder(Rect(215, 15, 330, 75), TyCorners(8, 2, 12, 0), 3, TyRGBA(240, 200, 40, 255));
  P.DrawText(Rect(215, 15, 330, 75), 'Dark tip', '', 11, 700, TyRGBA(255, 255, 255, 255), taCenter,
    tlCenter, False);
  P.FillBackground(Rect(215, 85, 330, 115), SolidFill(TyRGBA(255, 250, 230, 255)), 0);
  P.StrokeBorder(Rect(215, 85, 330, 115), 0, 2, TyRGBA(0, 0, 0, 255));
  P.DropShadow(Rect(30, 115, 150, 135), 10, TyRGBA(20, 40, 160, 200), 24, Point(6, 6));
end;

{ ---- the fast strokes: hairlines, and what they leave to the pen ---- }

procedure GapHairlines(P: TTyPainter);
var
  i: Integer;
  a: Double;
begin
  for i := 0 to 23 do
  begin
    a := i * Pi / 12;
    P.BeginPath;
    P.MoveTo(70 + 8 * Cos(a), 70 + 8 * Sin(a));
    P.LineTo(70 + 60 * Cos(a), 70 + 60 * Sin(a));
    P.StrokePath(TyRGBA(30, 30, 30, 255), 0.3 + (i mod 4) * 0.2);
  end;
  { a long thin curve, a closed polygon, translucent }
  P.BeginPath;
  P.MoveTo(150, 130);
  for i := 1 to 200 do
    P.LineTo(150 + i * 0.55, 70 + 55 * Sin(i * 0.11));
  P.StrokePath(TyRGBA(200, 30, 30, 180), 0.6);
  P.BeginPath;
  StarAt(P, 210, 70, 50, 20, 7);
  P.StrokePath(TyRGBA(30, 30, 200, 255), 0.75);
  { kept to the pen: a dash, a shadow, a pen matrix }
  P.SaveState;
  P.SetLineDash([3, 2]);
  P.BeginPath;
  P.MoveTo(10, 135);
  P.LineTo(140, 135);
  P.StrokePath(TyRGBA(0, 0, 0, 255), 0.5);
  P.RestoreState;
end;

{ ---- the pen's own matrix ---- }

procedure GapPenMatrix(P: TTyPainter);
begin
  P.SaveState;
  P.SetPenMatrix(1, 0, 0, 0.3);
  P.SetLineJoin(tljMiter, 10);
  P.BeginPath;
  P.CirclePath(50, 50, 35);
  P.StrokePath(TyRGBA(84, 112, 198, 255), 10);
  P.RestoreState;
  P.SaveState;
  P.SetPenMatrix(0.8, 0.5, -0.5, 0.8);
  P.SetLineCap(tlcSquare);
  P.SetLineDash([10, 6]);
  P.BeginPath;
  P.MoveTo(110, 20);
  P.LineTo(190, 50);
  P.LineTo(120, 85);
  P.StrokePath(TyRGBA(238, 102, 102, 255), 6);
  P.RestoreState;
end;

{ ---- the kept stroke and the stroke by distance ---- }

procedure GapKeptAndDistance(P: TTyPainter);
var
  k: Integer;
begin
  for k := 0 to 1 do
  begin
    { the same halo twice: the second replays the first }
    P.BeginPath;
    Contour(P, 50, 50, 30, 22, 0.7);
    P.StrokePathKept(TyRGBA(30, 30, 160, 200), 3);
  end;
  P.SaveState;
  P.SetLineJoin(tljRound);
  P.BeginPath;
  Contour(P, 130, 50, 30, 22, 0.7);
  P.StrokePathByDistance(TyRGBA(160, 30, 30, 200), 4);
  P.RestoreState;
  P.SaveState;
  P.SetLineJoin(tljMiter, 4);
  P.SetLineCap(tlcSquare);
  P.BeginPath;
  P.MoveTo(170, 20);
  P.LineTo(190, 80);
  P.LineTo(210, 20);
  P.LineTo(230, 80);
  P.StrokePathByDistance(TyRGBA(30, 120, 30, 255), 5);
  P.RestoreState;
  P.SaveState;
  P.SetLineCap(tlcRound);
  P.BeginPath;
  P.MoveTo(20, 90);
  P.LineTo(120, 92);
  P.StrokePathByDistance(TyRGBA(0, 0, 0, 255), 6);
  P.RestoreState;
end;

{ ---- paths: every way to build one, its bounds ---- }

procedure GapPaths(P: TTyPainter);
var
  x, y, w, h: Double;
begin
  P.BeginPath;
  P.MoveTo(10, 50);
  P.CurveTo(30, 0, 60, 100, 90, 50);
  P.QuadTo(110, 10, 130, 50);
  P.ArcTo(150, 50, 20, Pi, 0, False);
  P.LineTo(190, 90);
  P.ClosePath;
  P.FillAndStrokePath(TyRGBA(250, 200, 88, 255), TyRGBA(40, 40, 40, 255), 1.5, tfrEvenOdd);
  if P.PathBounds(x, y, w, h) then
  begin
    P.BeginPath;
    P.RectPath(x, y, x + w, y + h);
    P.StrokePath(TyRGBA(0, 160, 0, 255), 1);
  end;
  P.BeginPath;
  P.ArcTo(60, 130, 25, 0.3, 4.0, True);
  P.StrokePath(TyRGBA(84, 112, 198, 255), 4);
  P.BeginPath;
  P.SvgPath('M110 110 a20 12 30 1 1 40 10 S170 150 190 120 T200 140 Q180 150 170 140 L120 145 z');
  P.FillPath(TyRGBA(115, 192, 222, 200));
end;

procedure AddGapScenes;
begin
  Group(96, 1, CWhite, True, True);
  Add('g_blend_lighter', 100, 60, GapBlend0);
  Add('g_blend_multiply', 100, 60, GapBlend1);
  Add('g_blend_screen', 100, 60, GapBlend2);
  Add('g_blend_overlay', 100, 60, GapBlend3);
  Add('g_blend_darken', 100, 60, GapBlend4);
  Add('g_blend_lighten', 100, 60, GapBlend5);
  Add('g_blend_color_dodge', 100, 60, GapBlend6);
  Add('g_blend_color_burn', 100, 60, GapBlend7);
  Add('g_blend_hard_light', 100, 60, GapBlend8);
  Add('g_blend_soft_light', 100, 60, GapBlend9);
  Add('g_blend_difference', 100, 60, GapBlend10);
  Add('g_blend_exclusion', 100, 60, GapBlend11);
  Add('g_blend_hue', 100, 60, GapBlend12);
  Add('g_blend_saturation', 100, 60, GapBlend13);
  Add('g_blend_color', 100, 60, GapBlend14);
  Add('g_blend_luminosity', 100, 60, GapBlend15);
  Add('g_blend_source_in', 100, 60, GapBlend16);
  Add('g_blend_source_out', 100, 60, GapBlend17);
  Add('g_blend_source_atop', 100, 60, GapBlend18);
  Add('g_blend_destination_over', 100, 60, GapBlend19);
  Add('g_blend_destination_in', 100, 60, GapBlend20);
  Add('g_blend_destination_out', 100, 60, GapBlend21);
  Add('g_blend_destination_atop', 100, 60, GapBlend22);
  Add('g_blend_xor', 100, 60, GapBlend23);
  Add('g_blend_copy', 100, 60, GapBlend24);
  Add('g_blend_mixed', 100, 60, GapBlendMixed);
  Add('g_dash_phases', 200, 105, GapDashPhases);
  Add('g_dash_curves', 200, 130, GapDashCurves);
  Add('g_caps_joins', 220, 150, GapCapsJoins);
  Add('g_miter_limits', 260, 120, GapMiterLimits);
  Add('g_radial_frame', 300, 220, GapRadialFrame);
  Add('g_stroke_ramps', 200, 150, GapStrokeRamps);
  Add('g_pattern_repeat', 140, 60, GapPatternRepeat);
  Add('g_pattern_repeat_x', 140, 60, GapPatternRepeatX);
  Add('g_pattern_repeat_y', 140, 60, GapPatternRepeatY);
  Add('g_pattern_no_repeat', 140, 60, GapPatternNoRepeat);
  Add('g_pattern_transform', 200, 100, GapPatternTransform);
  Add('g_nested_clips', 200, 140, GapNestedClips);
  Add('g_shadows', 200, 140, GapShadows);
  Add('g_cast_shadow_of', 160, 80, GapCastShadowOf);
  Add('g_tooltip', 340, 150, GapTooltip);
  Add('g_hairlines', 270, 140, GapHairlines);
  Add('g_pen_matrix', 200, 100, GapPenMatrix);
  Add('g_kept_distance', 240, 100, GapKeptAndDistance);
  Add('g_paths', 210, 160, GapPaths);
  { the same on a transparent layer, without the chart's settings }
  Group(96, 1, 0, False, False);
  Add('g_blend_multiply_plain', 100, 60, GapBlend1);
  Add('g_blend_source_in_plain', 100, 60, GapBlend16);
  Add('g_blend_xor_plain', 100, 60, GapBlend23);
  Add('g_blend_hue_plain', 100, 60, GapBlend12);
  Add('g_caps_joins_plain', 220, 150, GapCapsJoins);
  Add('g_hairlines_plain', 270, 140, GapHairlines);
  Add('g_tooltip_plain', 340, 150, GapTooltip);
  Add('g_kept_distance_plain', 240, 100, GapKeptAndDistance);
  Group(96, 1, 0, True, True);
  Add('g_hairlines_clear', 270, 140, GapHairlines);
  Add('g_kept_distance_clear', 240, 100, GapKeptAndDistance);
  Add('g_blend_overlay_clear', 100, 60, GapBlend3);
  { at 2x }
  Group(96, 2, CWhite, True, True);
  Add('g2_blend_soft_light', 100, 60, GapBlend9);
  Add('g2_blend_destination_atop', 100, 60, GapBlend22);
  Add('g2_dash_phases', 200, 105, GapDashPhases);
  Add('g2_radial_frame', 300, 220, GapRadialFrame);
  Add('g2_pattern_repeat_x', 140, 60, GapPatternRepeatX);
  Add('g2_nested_clips', 200, 140, GapNestedClips);
  Add('g2_shadows', 200, 140, GapShadows);
  Add('g2_cast_shadow_of', 160, 80, GapCastShadowOf);
  Add('g2_tooltip', 340, 150, GapTooltip);
  Add('g2_hairlines', 270, 140, GapHairlines);
  Add('g2_pen_matrix', 200, 100, GapPenMatrix);
  Add('g2_kept_distance', 240, 100, GapKeptAndDistance);
  Add('g2_paths', 210, 160, GapPaths);
  Group(144, 1, CWhite, True, True);
  Add('g_tooltip_144', 510, 225, GapTooltip);
  Add('g_hairlines_144', 270, 140, GapHairlines);
end;
