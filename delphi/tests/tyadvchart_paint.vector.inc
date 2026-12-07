{ SCENES FROM TyControls' tests/test.painter.vector.pas (591575de): the vector API's contract, each
  test's drawing as a scene (a test that draws twice gives two). Left out: ScaleF's two tests (numbers:
  the API transcript prints them), the clip-mask pool's six (the pool is Lazarus' speed, not its
  pixels), the three that pin BGRA's use of the global Random, and the hit tests' answers (the API
  transcript). Ink is TyControls' Red, Blue and Black; the layer is transparent, as a test's. }

const
  VRed = TTyColor($FFFF0000);
  VBlue = TTyColor($FF0000FF);
  VBlack = TTyColor($FF000000);

procedure VFillInterior(P: TTyPainter);
begin
  P.BeginPath;
  P.RectPath(10, 10, 50, 50);
  P.FillPath(VRed);
end;

procedure VFillOutside(P: TTyPainter);
begin
  P.BeginPath;
  P.RectPath(20, 20, 40, 40);
  P.FillPath(VRed);
end;

procedure VRing(P: TTyPainter; ARule: TTyFillRule);
begin
  P.BeginPath;
  P.MoveTo(50 + 40, 50);
  P.ArcTo(50, 50, 40, 0, 2 * Pi, False);
  P.ClosePath;
  P.MoveTo(50 + 20, 50);
  P.ArcTo(50, 50, 20, 0, 2 * Pi, False);
  P.ClosePath;
  P.FillPath(VRed, ARule);
end;

procedure VRingEvenOdd(P: TTyPainter);
begin
  VRing(P, tfrEvenOdd);
end;

procedure VRingNonZero(P: TTyPainter);
begin
  VRing(P, tfrNonZero);
end;

procedure VGradientWith(P: TTyPainter);
var
  f: TTyFill;
begin
  f := Default(TTyFill);
  f.Kind := tfkLinearGradient;
  f.GradFrom := TTyColor($FF000000);
  f.GradTo := TTyColor($FFFFFFFF);
  f.GradAngleDeg := 0;
  P.BeginPath;
  P.RectPath(0, 0, 100, 40);
  P.FillPathWith(f, Rect(0, 0, 100, 40));
end;

procedure VTextureCover(P: TTyPainter);
var
  f: TTyFill;
begin
  f := Default(TTyFill);
  f.Kind := tfkImage;
  f.ImagePath := GCheckerFile;
  f.ImageMode := timCover;
  P.BeginPath;
  P.CirclePath(30, 30, 20);
  P.FillPathWith(f, Rect(10, 10, 50, 50));
end;

procedure VTextureStretch(P: TTyPainter);
var
  f: TTyFill;
begin
  f := Default(TTyFill);
  f.Kind := tfkImage;
  f.ImagePath := GCheckerFile;
  f.ImageMode := timStretch;
  P.BeginPath;
  P.RectPath(10, 10, 40, 40);
  P.FillPathWith(f, Rect(10, 10, 50, 50));
  { see SStretchedImagePath }
  P.BeginPath;
  P.FillPath(TyRGBA(0, 0, 0, 0));
end;

procedure VTextureCentre(P: TTyPainter);
var
  f: TTyFill;
begin
  f := Default(TTyFill);
  f.Kind := tfkImage;
  f.ImagePath := GCheckerFile;
  f.ImageMode := timCenter;
  P.BeginPath;
  P.RoundRectPath(6, 6, 54, 54, 8);
  P.FillPathWith(f, Rect(6, 6, 54, 54));
end;

procedure VStrokeOutline(P: TTyPainter);
begin
  P.BeginPath;
  P.RectPath(20, 20, 40, 40);
  P.StrokePath(VRed, 4);
end;

procedure VStrokeZero(P: TTyPainter);
begin
  P.BeginPath;
  P.RectPath(20, 20, 40, 40);
  P.StrokePath(VRed, 0);
end;

procedure VStrokeNegative(P: TTyPainter);
begin
  P.BeginPath;
  P.RectPath(20, 20, 40, 40);
  P.StrokePath(VRed, -3);
end;

procedure VStrokeZeroDash(P: TTyPainter);
begin
  P.SetLineDash([6, 6]);
  P.BeginPath;
  P.MoveTo(10, 10);
  P.LineTo(70, 10);
  P.StrokePath(VRed, 0);
end;

{ TestDashLengthIsLogicalNotDevice at 96 and at 192 PPI }
procedure VDashLong(P: TTyPainter);
begin
  P.SetLineDash([6, 6]);
  P.BeginPath;
  P.MoveTo(10, 10);
  P.LineTo(250, 10);
  P.StrokePath(VRed, 3);
end;

procedure VDashEmpty(P: TTyPainter);
begin
  P.SetLineDash([6, 6]);
  P.SetLineDash([]);
  P.BeginPath;
  P.MoveTo(10, 10);
  P.LineTo(250, 10);
  P.StrokePath(VRed, 3);
end;

procedure VDashPhase(P: TTyPainter; AOffset: Double);
begin
  P.SetLineCap(tlcButt);
  P.SetLineDash([10, 10], AOffset);
  P.BeginPath;
  P.MoveTo(10, 10);
  P.LineTo(110, 10);
  P.StrokePath(VRed, 4);
end;

procedure VDashPhase0(P: TTyPainter);
begin
  VDashPhase(P, 0);
end;

procedure VDashPhase5(P: TTyPainter);
begin
  VDashPhase(P, 5);
end;

procedure VDashPhase20(P: TTyPainter);
begin
  VDashPhase(P, 20);
end;

procedure VDashPhaseMinus5(P: TTyPainter);
begin
  VDashPhase(P, -5);
end;

procedure VDashZeroEntry(P: TTyPainter);
begin
  P.SetLineCap(tlcButt);
  P.SetLineDash([0, 10, 10, 10]);
  P.BeginPath;
  P.MoveTo(10, 10);
  P.LineTo(110, 10);
  P.StrokePath(VRed, 4);
end;

procedure VCircleSubPaths(P: TTyPainter);
begin
  P.BeginPath;
  P.CirclePath(20, 20, 8);
  P.CirclePath(100, 20, 8);
  P.CirclePath(60, 100, 8);
  P.FillPath(VRed);
end;

procedure VEllipseSubPaths(P: TTyPainter);
begin
  P.BeginPath;
  P.EllipsePath(20, 20, 8, 5);
  P.EllipsePath(100, 20, 8, 5);
  P.EllipsePath(60, 100, 10, 6);
  P.FillPath(VRed);
end;

{ TestAFreshPathsFirstCircleIsDrawnAsBefore: fourteen cases, each after another path (the test's
  "after another" side; it holds that side equal to a fresh painter's): a turned, unequally scaled
  matrix, every join and cap, a dash with and without a phase }
var
  GFreshCase: Integer;

procedure VFreshCircle(P: TTyPainter);
var
  c: Integer;
begin
  c := GFreshCase;
  P.BeginPath;
  P.CirclePath(-200, -200, 5);
  P.FillPath(VRed);
  P.Translate(45.3, 44.7);
  P.RotateBy(0.37 * (c mod 3));
  if c mod 2 = 1 then P.ScaleBy(1.7, 0.63);
  case c mod 3 of
    0: P.SetLineJoin(tljMiter, 10);
    1: P.SetLineJoin(tljRound);
    2: P.SetLineJoin(tljBevel);
  end;
  case (c div 3) mod 3 of
    0: P.SetLineCap(tlcButt);
    1: P.SetLineCap(tlcRound);
    2: P.SetLineCap(tlcSquare);
  end;
  if c >= 9 then P.SetLineDash([7, 3], 2.5)
  else if c >= 6 then P.SetLineDash([5, 4]);
  P.BeginPath;
  if c mod 4 = 3 then P.EllipsePath(0, 0, 21.3, 13.1)
  else P.CirclePath(0, 0, 19.7);
  P.StrokePath(VBlue, 1 + (c mod 5) * 2.5);
end;

procedure VFresh0(P: TTyPainter); begin GFreshCase := 0; VFreshCircle(P); end;
procedure VFresh1(P: TTyPainter); begin GFreshCase := 1; VFreshCircle(P); end;
procedure VFresh2(P: TTyPainter); begin GFreshCase := 2; VFreshCircle(P); end;
procedure VFresh3(P: TTyPainter); begin GFreshCase := 3; VFreshCircle(P); end;
procedure VFresh4(P: TTyPainter); begin GFreshCase := 4; VFreshCircle(P); end;
procedure VFresh5(P: TTyPainter); begin GFreshCase := 5; VFreshCircle(P); end;
procedure VFresh6(P: TTyPainter); begin GFreshCase := 6; VFreshCircle(P); end;
procedure VFresh7(P: TTyPainter); begin GFreshCase := 7; VFreshCircle(P); end;
procedure VFresh8(P: TTyPainter); begin GFreshCase := 8; VFreshCircle(P); end;
procedure VFresh9(P: TTyPainter); begin GFreshCase := 9; VFreshCircle(P); end;
procedure VFresh10(P: TTyPainter); begin GFreshCase := 10; VFreshCircle(P); end;
procedure VFresh11(P: TTyPainter); begin GFreshCase := 11; VFreshCircle(P); end;
procedure VFresh12(P: TTyPainter); begin GFreshCase := 12; VFreshCircle(P); end;
procedure VFresh13(P: TTyPainter); begin GFreshCase := 13; VFreshCircle(P); end;

procedure VCap(P: TTyPainter; ACap: TTyLineCap);
begin
  P.SetLineCap(ACap);
  P.BeginPath;
  P.MoveTo(20, 10);
  P.LineTo(60, 10);
  P.StrokePath(VRed, 8);
end;

procedure VCapButt(P: TTyPainter);
begin
  VCap(P, tlcButt);
end;

procedure VCapSquare(P: TTyPainter);
begin
  VCap(P, tlcSquare);
end;

procedure VClipTransform(P: TTyPainter);
begin
  P.SaveState;
  P.Translate(50, 0);
  P.ClipRect(Rect(0, 0, 20, 60));
  P.BeginPath;
  P.RectPath(-100, 0, 200, 60);
  P.FillPath(VRed);
  P.RestoreState;
end;

procedure VClipRestore(P: TTyPainter);
begin
  P.SaveState;
  P.ClipRect(Rect(0, 0, 20, 60));
  P.RestoreState;
  P.BeginPath;
  P.RectPath(0, 0, 120, 60);
  P.FillPath(VRed);
end;

procedure VRestoreDash(P: TTyPainter);
begin
  P.SaveState;
  P.SetLineDash([6, 6]);
  P.RestoreState;
  P.BeginPath;
  P.MoveTo(10, 10);
  P.LineTo(250, 10);
  P.StrokePath(VRed, 3);
end;

procedure VRestoreAlpha(P: TTyPainter);
begin
  P.SaveState;
  P.SetElementAlpha(0.25);
  P.RestoreState;
  P.BeginPath;
  P.RectPath(10, 10, 50, 50);
  P.FillPath(VRed);
end;

procedure VElementAlpha(P: TTyPainter);
begin
  P.SetElementAlpha(0.5);
  P.BeginPath;
  P.RectPath(10, 10, 50, 50);
  P.FillPath(VRed);
end;

procedure VPolyline(P: TTyPainter);
var
  pts: array of TTyVecPoint;
begin
  P.BeginPath;
  P.MoveTo(10, 30);
  P.PolylineTo([TyVecPoint(40, 30), TyVecPoint(70, 30), TyVecPoint(100, 30)]);
  P.StrokePath(VRed, 5);
  { the same through an array of the type, a zigzag below }
  SetLength(pts, 4);
  pts[0] := TyVecPoint(30, 52);
  pts[1] := TyVecPoint(50, 40);
  pts[2] := TyVecPoint(70, 52);
  pts[3] := TyVecPoint(90, 40);
  P.BeginPath;
  P.MoveTo(10, 40);
  P.PolylineTo(pts);
  P.StrokePath(VBlue, 2);
end;

procedure VRoundRectClamp(P: TTyPainter);
begin
  P.BeginPath;
  P.RoundRectPath(20, 10, 60, 30, 999);
  P.FillPath(VRed);
end;

{ TestRoundRectRadiusIsLogicalPx at 96 and at 192 PPI }
procedure VRoundRectLogical(P: TTyPainter);
begin
  P.BeginPath;
  P.RoundRectPath(0, 0, 100, 100, 10);
  P.FillPath(VRed);
end;

procedure VSvgFit(P: TTyPainter);
begin
  P.BeginPath;
  P.SvgPathIn('M0,0 L10,0 L5,10 Z', Rect(30, 30, 70, 70));
  P.FillPath(VRed);
end;

procedure VSvgCentre(P: TTyPainter);
begin
  P.BeginPath;
  P.SvgPathIn('M0,0 L10,0 L5,10 Z', Rect(20, 20, 80, 60));
  P.FillPath(VRed);
end;

{ the hit test's ring, filled after the queries (TestTheHitTestUsesTheRuleItWasGiven) }
procedure VHitRing(P: TTyPainter);
begin
  P.BeginPath;
  P.MoveTo(50 + 40, 50);
  P.ArcTo(50, 50, 40, 0, 2 * Pi, False);
  P.ClosePath;
  P.MoveTo(50 + 20, 50);
  P.ArcTo(50, 50, 20, 0, 2 * Pi, False);
  P.ClosePath;
  if P.PathContains(50, 50, tfrEvenOdd) then
    P.FillPath(VBlue, tfrNonZero)
  else
    P.FillPath(VRed, tfrNonZero);
end;

{ the rotated text tests: angle 0 against DrawText, a full turn, a quarter turn, the sign }
procedure VRotZero(P: TTyPainter);
begin
  P.DrawTextRotated('Wg', '', 12, 400, VBlack, 20, 20, 0, taLeftJustify, tlTop);
end;

procedure VRotPlain(P: TTyPainter);
begin
  P.DrawText(Rect(20, 20, 150, 50), 'Wg', '', 12, 400, VBlack, taLeftJustify, tlTop, False);
end;

procedure VRotFullTurn(P: TTyPainter);
begin
  P.DrawTextRotated('Wg', '', 12, 400, VBlack, 60, 30, 2 * Pi, taCenter, tlCenter);
end;

procedure VRotQuarter(P: TTyPainter);
begin
  P.DrawTextRotated('Category', '', 12, 400, VBlack, 80, 80, Pi / 2, taCenter, tlCenter);
end;

procedure VRotCounterClockwise(P: TTyPainter);
begin
  P.DrawTextRotated('Category', '', 12, 400, VBlack, 80, 120, Pi / 2, taLeftJustify, tlTop);
end;

procedure AddVectorScenes;
begin
  Group(96, 1, 0, False, False);
  Add('v_fill_interior', 60, 60, VFillInterior);
  Add('v_fill_outside', 60, 60, VFillOutside);
  Add('v_ring_evenodd', 100, 100, VRingEvenOdd);
  Add('v_ring_nonzero', 100, 100, VRingNonZero);
  Add('v_gradient_with', 100, 40, VGradientWith);
  Add('v_texture_cover', 60, 60, VTextureCover);
  Add('v_texture_stretch', 60, 60, VTextureStretch);
  Add('v_texture_centre', 60, 60, VTextureCentre);
  Add('v_stroke_outline', 60, 60, VStrokeOutline);
  Add('v_stroke_zero', 60, 60, VStrokeZero);
  Add('v_stroke_negative', 60, 60, VStrokeNegative);
  Add('v_stroke_zero_dash', 80, 20, VStrokeZeroDash);
  Add('v_dash_96', 260, 20, VDashLong);
  Add('v_dash_empty', 260, 20, VDashEmpty);
  Add('v_dash_phase_0', 130, 20, VDashPhase0);
  Add('v_dash_phase_5', 130, 20, VDashPhase5);
  Add('v_dash_phase_20', 130, 20, VDashPhase20);
  Add('v_dash_phase_minus5', 130, 20, VDashPhaseMinus5);
  Add('v_dash_zero_entry', 130, 20, VDashZeroEntry);
  Add('v_circle_subpaths', 120, 120, VCircleSubPaths);
  Add('v_ellipse_subpaths', 120, 120, VEllipseSubPaths);
  Add('v_fresh_0', 90, 90, VFresh0);
  Add('v_fresh_1', 90, 90, VFresh1);
  Add('v_fresh_2', 90, 90, VFresh2);
  Add('v_fresh_3', 90, 90, VFresh3);
  Add('v_fresh_4', 90, 90, VFresh4);
  Add('v_fresh_5', 90, 90, VFresh5);
  Add('v_fresh_6', 90, 90, VFresh6);
  Add('v_fresh_7', 90, 90, VFresh7);
  Add('v_fresh_8', 90, 90, VFresh8);
  Add('v_fresh_9', 90, 90, VFresh9);
  Add('v_fresh_10', 90, 90, VFresh10);
  Add('v_fresh_11', 90, 90, VFresh11);
  Add('v_fresh_12', 90, 90, VFresh12);
  Add('v_fresh_13', 90, 90, VFresh13);
  Add('v_cap_butt', 80, 20, VCapButt);
  Add('v_cap_square', 80, 20, VCapSquare);
  Add('v_clip_transform', 120, 60, VClipTransform);
  Add('v_clip_restore', 120, 60, VClipRestore);
  Add('v_restore_dash', 260, 20, VRestoreDash);
  Add('v_restore_alpha', 60, 60, VRestoreAlpha);
  Add('v_element_alpha', 60, 60, VElementAlpha);
  Add('v_polyline', 120, 60, VPolyline);
  Add('v_roundrect_clamp', 80, 40, VRoundRectClamp);
  Add('v_roundrect_96', 100, 100, VRoundRectLogical);
  Add('v_svg_fit', 100, 100, VSvgFit);
  Add('v_svg_centre', 100, 100, VSvgCentre);
  Add('v_hit_ring', 100, 100, VHitRing);
  Add('v_rot_zero', 160, 60, VRotZero);
  Add('v_rot_plain', 160, 60, VRotPlain);
  Add('v_rot_full_turn', 160, 60, VRotFullTurn);
  Add('v_rot_quarter', 160, 160, VRotQuarter);
  Add('v_rot_ccw', 160, 160, VRotCounterClockwise);
  { the same at 192 PPI (logical lengths double) and 144 (one and a half) }
  Group(192, 1, 0, False, False);
  Add('v_dash_192', 260, 20, VDashLong);
  Add('v_roundrect_192', 100, 100, VRoundRectLogical);
  Add('v_dash_phase_5_192', 260, 40, VDashPhase5);
  Group(144, 1, 0, False, False);
  Add('v_fresh_7_144', 140, 140, VFresh7);
  Add('v_rot_quarter_144', 240, 240, VRotQuarter);
  { the painter's own layer (BeginPaint) and a caller's bitmap at one times (BeginPaintOn) }
  Group(96, 1, 0, False, False, sbPaint);
  Add('v_begin_paint', 100, 100, VRingEvenOdd);
  Group(96, 1, 0, False, False, sbOn);
  Add('v_begin_paint_on', 120, 120, VCircleSubPaths);
end;
