{ SCENES FROM THE CHART'S TESTS (tests/): the painter calls the chart makes for what those tests hold.
  The chart paints every layer with Canvas2D.linearBlend on (TyCanvasBlend) and FastStrokes on (a chart
  not asked for exact rendering), on its background colour: the scenes of canvasblend, linescanvas,
  textdash, multiline and fontstyle do too. Those of shadows draw on a transparent layer through a bare
  painter, as that test's NewLayer does.
  - canvasblend (test.advchart.canvasblend): half-clear fills and strokes, two over each other, an
    antialiased edge, a split area, on white;
  - shadows (test.advchart.shadows): its painter scenes -- the blur against the Gaussian at blurs of 1,
    2, 6, 20, 40 and 64, the offset in device space, the shape over its shadow, a fill's and a stroke's
    own shadow, the clip, the paint's alpha, no shadow, a mask's shadow (CastShadowOf);
  - linescanvas (test.advchart.linescanvas): a line series with its area, symbols, split lines and
    axis; the effect ripple's shadow; a label box with its halo; an axis pen's shadow; polar sectors;
    a mark line with its arrow and an SVG symbol;
  - textdash (test.advchart.textdash): a text's dashed halo with a phase, a text box's dashed border;
  - multiline (test.advchart.multiline): captions of several lines, level and turned;
  - fontstyle (test.advchart.fontstyle): bold, italic, underline and strike-out captions. }

const
  CWhite = TTyColor($FFFFFFFF);

{ ---- canvasblend ---- }

procedure CbHalfFill(P: TTyPainter);
begin
  P.SaveState;
  P.SetElementAlpha(0.5);
  P.BeginPath;
  P.RectPath(100, 100, 160, 160);
  P.FillPath(TyRGBA(0, 255, 0, 255));
  P.RestoreState;
  P.BeginPath;
  P.RectPath(200, 100, 260, 160);
  P.FillPath(TyRGBA(0, 0, 0, 64));
end;

procedure CbHalfStroke(P: TTyPainter);
begin
  P.SaveState;
  P.SetElementAlpha(0.5);
  P.BeginPath;
  P.MoveTo(60, 150);
  P.LineTo(340, 150);
  P.StrokePath(TyRGBA(0, 0, 0, 255), 20);
  P.RestoreState;
end;

procedure CbTwoHalfFills(P: TTyPainter);
begin
  P.SaveState;
  P.SetElementAlpha(0.5);
  P.BeginPath;
  P.RectPath(100, 100, 160, 160);
  P.FillPath(TyRGBA(255, 0, 0, 255));
  P.BeginPath;
  P.RectPath(130, 100, 190, 160);
  P.FillPath(TyRGBA(255, 0, 0, 255));
  P.RestoreState;
end;

procedure CbEdge(P: TTyPainter);
begin
  P.BeginPath;
  P.RectPath(100.5, 100, 160.5, 160);
  P.FillPath(TyRGBA(0, 0, 0, 255));
  P.BeginPath;
  P.RectPath(200.25, 100.75, 260.5, 160.25);
  P.FillPath(TyRGBA(40, 80, 160, 255));
end;

procedure CbSplitArea(P: TTyPainter);
begin
  P.BeginPath;
  P.RectPath(40, 40, 200, 260);
  P.FillPath(TyRGBA(0, 0, 0, 51));
  P.BeginPath;
  P.RectPath(200, 40, 360, 260);
  P.FillPath(TyRGBA(0, 0, 0, 51));
end;

{ ---- shadows: a bare painter on a transparent layer (NewLayer) ---- }

procedure ShGauss20(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 20, 0, 0);
  P.BeginPath;
  P.RectPath(0, -100, 150, 400);
  P.FillPath(TyRGBA(255, 0, 0, 255));
end;

procedure ShGauss2(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 2, 0, 0);
  P.BeginPath;
  P.RectPath(0, -100, 50, 200);
  P.FillPath(TyRGBA(255, 0, 0, 255));
end;

procedure ShGauss1(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 1, 0, 0);
  P.BeginPath;
  P.RectPath(0, -100, 50, 200);
  P.FillPath(TyRGBA(255, 0, 0, 255));
end;

procedure ShBoxes6(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 6, 0, 0);
  P.BeginPath;
  P.RectPath(0, -100, 150, 500);
  P.FillPath(TyRGBA(255, 0, 0, 255));
end;

procedure ShWide64(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 64, 0, 0);
  P.BeginPath;
  P.RectPath(0, -200, 150, 700);
  P.FillPath(TyRGBA(255, 0, 0, 255));
end;

procedure ShSquare40(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 40, 0, 120);
  P.BeginPath;
  P.RectPath(195, 75, 205, 85);
  P.FillPath(TyRGBA(255, 0, 0, 255));
end;

procedure ShSquare64(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 64, 0, 220);
  P.BeginPath;
  P.RectPath(180, 80, 220, 120);
  P.FillPath(TyRGBA(255, 0, 0, 255));
end;

procedure ShMask40(P: TTyPainter);
var
  mask: TTyBitmap;
begin
  mask := NewBitmap(20, 20, 0);
  try
    mask.FillRect(5, 5, 15, 15, Px(255, 255, 255, 255), tydmSet);
    P.CastShadowOf(mask, 190, 190, TyRGBA(0, 0, 0, 255), 40, 0, 0);
  finally
    mask.Free;
  end;
end;

procedure ShOffsetDevice(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 255, 255), 0, 30, 10);
  P.SaveState;
  P.ScaleBy(2, 2);
  P.BeginPath;
  P.RectPath(50, 50, 60, 60);
  P.FillPath(TyRGBA(255, 0, 0, 255));
  P.RestoreState;
end;

procedure ShStar(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 4, 120, 120);
  P.BeginPath;
  StarAt(P, 60, 60, 50, 20, 5);
  P.FillPath(TyRGBA(200, 30, 30, 200));
  P.StrokePath(TyRGBA(30, 30, 200, 255), 3);
end;

procedure ShRingStroke(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 0, 0, 100);
  P.BeginPath;
  P.CirclePath(50, 50, 30);
  P.StrokePath(TyRGBA(255, 0, 0, 255), 4);
end;

procedure ShRingFillStroke(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 3, 0, 100);
  P.BeginPath;
  P.CirclePath(50, 50, 30);
  P.FillPath(TyRGBA(0, 255, 0, 255));
  P.StrokePath(TyRGBA(255, 0, 0, 255), 4);
end;

procedure ShClip(P: TTyPainter);
begin
  P.ClipRect(Rect(0, 0, 100, 100));
  P.SetShadow(TyRGBA(0, 0, 0, 255), 0, 60, 0);
  P.BeginPath;
  P.RectPath(20, 20, 60, 60);
  P.FillPath(TyRGBA(255, 0, 0, 255));
end;

procedure ShAlpha(P: TTyPainter);
var
  stops: array of TTyGradStop;
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 0, 0, 100);
  P.BeginPath;
  P.RectPath(10, 10, 50, 50);
  P.FillPath(TyRGBA(255, 0, 0, 128));
  P.SaveState;
  P.SetElementAlpha(0.5);
  P.BeginPath;
  P.RectPath(60, 10, 100, 50);
  P.FillPath(TyRGBA(255, 0, 0, 255));
  P.RestoreState;
  SetLength(stops, 2);
  stops[0] := Stop(0, TyRGBA(0, 0, 255, 255));
  stops[1] := Stop(1, TyRGBA(0, 0, 255, 0));
  P.BeginPath;
  P.RectPath(110, 10, 290, 50);
  P.FillPathGradient(stops, 110, 0, 290, 0, 0);
end;

procedure ShNoneAlpha0(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 0), 10, 5, 5);
  P.BeginPath;
  StarAt(P, 60, 60, 40, 15, 5);
  P.FillPath(TyRGBA(200, 30, 30, 200));
  P.StrokePath(TyRGBA(30, 30, 200, 255), 2);
end;

procedure ShCleared(P: TTyPainter);
begin
  P.SetShadow(TyRGBA(0, 0, 0, 255), 10, 5, 5);
  P.ClearShadow;
  P.BeginPath;
  StarAt(P, 60, 60, 40, 15, 5);
  P.FillPath(TyRGBA(200, 30, 30, 200));
  P.StrokePath(TyRGBA(30, 30, 200, 255), 2);
end;

procedure ShMask(P: TTyPainter);
var
  mask: TTyBitmap;
begin
  mask := NewBitmap(20, 20, 0);
  try
    mask.FillRect(5, 5, 15, 15, Px(255, 255, 255, 255), tydmSet);
    P.CastShadowOf(mask, 10, 10, TyRGBA(0, 128, 0, 255), 0, 30, 0);
  finally
    mask.Free;
  end;
end;

{ ---- linescanvas: what a chart's line series and its components draw ---- }

procedure LnSeries(P: TTyPainter);
var
  i: Integer;
  x, y: array[0..19] of Double;
  stops: array of TTyGradStop;
begin
  GLcg := 7;
  for i := 0 to 19 do
  begin
    x[i] := 40 + i * 17;
    y[i] := 60 + Lcg * 160;
  end;
  { split lines: 1 px dashed on half pixels }
  P.SaveState;
  P.SetLineDash([4, 4]);
  for i := 0 to 4 do
  begin
    P.BeginPath;
    P.MoveTo(40, 40.5 + i * 50);
    P.LineTo(380, 40.5 + i * 50);
    P.StrokePath(TyRGBA(224, 230, 241, 255), 1);
  end;
  P.RestoreState;
  { the axis and its ticks }
  P.BeginPath;
  P.MoveTo(40, 240.5);
  P.LineTo(380, 240.5);
  P.StrokePath(TyRGBA(110, 112, 121, 255), 1);
  for i := 0 to 19 do
  begin
    P.BeginPath;
    P.MoveTo(x[i] + 0.5, 240);
    P.LineTo(x[i] + 0.5, 245);
    P.StrokePath(TyRGBA(110, 112, 121, 255), 1);
  end;
  { the area under the line, a vertical ramp to clear }
  SetLength(stops, 2);
  stops[0] := Stop(0, TyRGBA(84, 112, 198, 160));
  stops[1] := Stop(1, TyRGBA(84, 112, 198, 0));
  P.BeginPath;
  P.MoveTo(x[0], 240);
  for i := 0 to 19 do
    P.LineTo(x[i], y[i]);
  P.LineTo(x[19], 240);
  P.ClosePath;
  P.FillPathGradient(stops, 0, 60, 0, 240, 0);
  { the line, smooth: a cubic through each pair }
  P.SetLineJoin(tljRound);
  P.SetLineCap(tlcRound);
  P.BeginPath;
  P.MoveTo(x[0], y[0]);
  for i := 1 to 19 do
    P.CurveTo(x[i - 1] + 6, y[i - 1], x[i] - 6, y[i], x[i], y[i]);
  P.StrokePath(TyRGBA(84, 112, 198, 255), 2);
  { the symbols: white circles with the series' border }
  for i := 0 to 19 do
  begin
    P.BeginPath;
    P.CirclePath(x[i], y[i], 4);
    P.FillPath(CWhite);
    P.StrokePath(TyRGBA(84, 112, 198, 255), 2);
  end;
end;

procedure LnEffectRipple(P: TTyPainter);
var
  i: Integer;
begin
  for i := 0 to 2 do
  begin
    P.SaveState;
    P.SetShadow(TyRGBA(238, 102, 102, 255), 10, 0, 0);
    P.SetElementAlpha(1 - i * 0.3);
    P.BeginPath;
    P.CirclePath(80 + i * 90, 80, 10 + i * 8);
    P.StrokePath(TyRGBA(238, 102, 102, 255), 1.5);
    P.RestoreState;
    P.SaveState;
    P.SetShadow(TyRGBA(0, 0, 0, 128), 6, 2, 3);
    P.BeginPath;
    P.CirclePath(80 + i * 90, 80, 6);
    P.FillPath(TyRGBA(238, 102, 102, 255));
    P.RestoreState;
  end;
end;

{ a glyph-like contour: the outline of a rounded ring traced in short segments, outer one way and inner
  the other (what the chart's halo traces round a label's mask) }
procedure Contour(P: TTyPainter; ACX, ACY, ARX, ARY, AStep: Double);
var
  k, n: Integer;
  a: Double;
begin
  n := Round(2 * Pi * Max(ARX, ARY) / AStep);
  for k := 0 to n do
  begin
    a := 2 * Pi * k / n;
    if k = 0 then
      P.MoveTo(ACX + ARX * Cos(a), ACY + ARY * Sin(a))
    else
      P.LineTo(ACX + ARX * Cos(a), ACY + ARY * Sin(a));
  end;
  P.ClosePath;
  for k := 0 to n do
  begin
    a := -2 * Pi * k / n;
    if k = 0 then
      P.MoveTo(ACX + ARX * 0.55 * Cos(a), ACY + ARY * 0.55 * Sin(a))
    else
      P.LineTo(ACX + ARX * 0.55 * Cos(a), ACY + ARY * 0.55 * Sin(a));
  end;
  P.ClosePath;
end;

procedure LnLabelBox(P: TTyPainter);
var
  i: Integer;
begin
  P.FillBackground(Rect(20, 20, 140, 52), SolidFill(TyRGBA(255, 255, 255, 230)), 4, True);
  P.StrokeBorder(Rect(20, 20, 140, 52), 4, 1, TyRGBA(84, 112, 198, 255));
  P.DrawTextRotated('Label 42', '', 12, 400, TyRGBA(51, 51, 51, 255), 80, 36, 0, taCenter, tlCenter);
  { halos: the band by distance (FastStrokes) and the kept stroke }
  for i := 0 to 2 do
  begin
    P.SaveState;
    P.ResetTransform;
    P.BeginPath;
    Contour(P, 40 + i * 50, 100, 14, 10, 0.8);
    P.StrokePathByDistance(CWhite, 3);
    P.BeginPath;
    Contour(P, 40 + i * 50, 100, 14, 10, 0.8);
    P.FillPath(TyRGBA(30, 30, 30, 255), tfrNonZero);
    P.RestoreState;
  end;
  P.SaveState;
  P.BeginPath;
  Contour(P, 200, 100, 18, 12, 1.1);
  P.StrokePathKept(TyRGBA(255, 200, 0, 255), 2.5);
  P.RestoreState;
end;

procedure LnAxisPenShadow(P: TTyPainter);
begin
  P.SaveState;
  P.SetShadow(TyRGBA(0, 0, 0, 120), 5, 3, 3);
  P.SetLineCap(tlcSquare);
  P.BeginPath;
  P.MoveTo(30, 120.5);
  P.LineTo(270, 120.5);
  P.StrokePath(TyRGBA(50, 50, 50, 255), 2);
  P.BeginPath;
  P.MoveTo(30.5, 20);
  P.LineTo(30.5, 120);
  P.StrokePath(TyRGBA(50, 50, 50, 255), 1);
  P.RestoreState;
end;

procedure LnPolar(P: TTyPainter);
const
  CCol: array[0..4] of TTyColor = ($FF5470C6, $FF91CC75, $FFFAC858, $FFEE6666, $FF73C0DE);
var
  i: Integer;
  a0, a1: Double;
begin
  a0 := -Pi / 2;
  for i := 0 to 4 do
  begin
    a1 := a0 + (i + 1) * 2 * Pi / 15;
    P.BeginPath;
    P.MoveTo(150 + 30 * Cos(a0), 110 + 30 * Sin(a0));
    P.ArcTo(150, 110, 90, a0, a1, False);
    P.ArcTo(150, 110, 30, a1, a0, True);
    P.ClosePath;
    P.FillAndStrokePath(CCol[i], CWhite, 2);
    a0 := a1;
  end;
  { the radial axis' rings, dashed }
  P.SetLineDash([2, 3]);
  for i := 1 to 3 do
  begin
    P.BeginPath;
    P.CirclePath(150, 110, 30 * i);
    P.StrokePath(TyRGBA(200, 200, 200, 255), 1);
  end;
end;

procedure LnMarkLine(P: TTyPainter);
begin
  P.SaveState;
  P.SetLineDash([5, 5], 2);
  P.BeginPath;
  P.MoveTo(20, 80);
  P.LineTo(250, 40);
  P.StrokePath(TyRGBA(238, 102, 102, 255), 1.5);
  P.RestoreState;
  { the arrow at the end, turned along the line }
  P.SaveState;
  P.Translate(250, 40);
  P.RotateBy(-ArcTan2(40, 230));
  P.BeginPath;
  P.MoveTo(0, 0);
  P.LineTo(-10, -4);
  P.LineTo(-7, 0);
  P.LineTo(-10, 4);
  P.ClosePath;
  P.FillPath(TyRGBA(238, 102, 102, 255));
  P.RestoreState;
  { a pin symbol as ECharts' path:// data }
  P.BeginPath;
  P.SvgPathIn('M0,-10 C5.5,-10 10,-5.5 10,0 C10,6 0,15 0,15 C0,15 -10,6 -10,0 C-10,-5.5 -5.5,-10 0,-10 Z',
    Rect(120, 70, 150, 110));
  P.FillPath(TyRGBA(84, 112, 198, 255));
  P.BeginPath;
  P.SvgPath('M200 70 h30 v20 h-30 z m5 5 l20 0 l-10 10 z');
  P.FillPath(TyRGBA(145, 204, 117, 255), tfrEvenOdd);
end;

{ ---- textdash: a text's dashed stroke, a text box's dashed border ---- }

procedure TdHaloDash(P: TTyPainter);
var
  k: Integer;
begin
  for k := 0 to 2 do
  begin
    P.SaveState;
    P.ResetTransform;
    P.SetLineDash([4, 3], k * 2.5);
    P.BeginPath;
    Contour(P, 50 + k * 70, 50, 24, 16, 0.9);
    P.StrokePathKept(TyRGBA(84, 112, 198, 255), 2);
    P.RestoreState;
  end;
end;

procedure TdBoxBorder(P: TTyPainter);
var
  k: Integer;
begin
  for k := 0 to 2 do
  begin
    P.SaveState;
    P.SetLineDash([6, 3], k * 3);
    P.SetLineJoin(tljMiter);
    P.BeginPath;
    P.RectPath(10.5 + k * 80, 10.5, 80.5 + k * 80, 50.5);
    P.StrokePath(TyRGBA(51, 51, 51, 255), 1);
    P.RestoreState;
    P.DrawText(Rect(10 + k * 80, 10, 81 + k * 80, 51), 'Box ' + IntToStr(k), '', 9, 400,
      TyRGBA(51, 51, 51, 255), taCenter, tlCenter, False);
  end;
end;

{ ---- multiline ---- }

procedure MlCaptions(P: TTyPainter);
var
  s: string;
begin
  s := 'Sales' + #10 + U([$9500, $552E, $989D]) + #10 + '2024';
  P.DrawText(Rect(10, 10, 110, 90), s, '', 10, 400, TyRGBA(51, 51, 51, 255), taLeftJustify, tlTop,
    False, 0, False, True);
  P.DrawText(Rect(120, 10, 220, 90), s, '', 10, 400, TyRGBA(51, 51, 51, 255), taCenter, tlCenter,
    False, 0, False, True, 18);
  P.DrawText(Rect(230, 10, 330, 90), s, '', 10, 700, TyRGBA(51, 51, 51, 255), taRightJustify,
    tlBottom, False, 0, False, True);
end;

procedure MlTurned(P: TTyPainter);
begin
  { the chart lays a turned caption line by line, each along the turn }
  P.DrawTextRotated('first line', '', 11, 400, TyRGBA(51, 51, 51, 255), 60, 100, Pi / 6, taCenter, tlCenter);
  P.DrawTextRotated('second', '', 11, 400, TyRGBA(51, 51, 51, 255), 60 + 15 * Sin(Pi / 6),
    100 + 15 * Cos(Pi / 6), Pi / 6, taCenter, tlCenter);
  P.DrawTextRotated('axis name', '', 12, 700, TyRGBA(110, 112, 121, 255), 160, 100, Pi / 2, taCenter,
    tlCenter);
  P.DrawTextRotated('-45', '', 12, 400, TyRGBA(110, 112, 121, 255), 220, 60, -Pi / 4, taLeftJustify,
    tlTop);
end;

{ ---- fontstyle ---- }

procedure FsStyles(P: TTyPainter);
begin
  P.DrawText(Rect(10, 5, 300, 25), 'Regular ' + ZhWord, 'Segoe UI', 12, 400, TyRGBA(0, 0, 0, 255),
    taLeftJustify, tlCenter, False);
  P.DrawText(Rect(10, 25, 300, 45), 'Bold ' + ZhWord, 'Segoe UI', 12, 700, TyRGBA(0, 0, 0, 255),
    taLeftJustify, tlCenter, False);
  P.DrawText(Rect(10, 45, 300, 65), 'Italic ' + ZhWord, 'Segoe UI', 12, 400 or TyFontItalic,
    TyRGBA(0, 0, 0, 255), taLeftJustify, tlCenter, False);
  P.DrawText(Rect(10, 65, 300, 85), 'Bold italic', 'Segoe UI', 12, 700 or TyFontItalic,
    TyRGBA(0, 0, 160, 255), taLeftJustify, tlCenter, False);
  P.DrawText(Rect(10, 85, 300, 105), 'Underline', 'Segoe UI', 12, 400 or TyFontUnderline,
    TyRGBA(0, 0, 0, 255), taLeftJustify, tlCenter, False);
  P.DrawText(Rect(10, 105, 300, 125), 'Strike out', 'Segoe UI', 12, 400 or TyFontStrikeOut,
    TyRGBA(160, 0, 0, 255), taLeftJustify, tlCenter, False);
  P.DrawTextRotated('Italic turned', 'Segoe UI', 12, 400 or TyFontItalic, TyRGBA(0, 0, 0, 255),
    200, 140, Pi / 12, taLeftJustify, tlTop);
  P.DrawText(Rect(10, 125, 190, 145), 'Light 300', 'Segoe UI', 12, 300, TyRGBA(0, 0, 0, 255),
    taLeftJustify, tlCenter, False);
  P.DrawText(Rect(10, 145, 190, 165), 'Serif', 'Times New Roman', 13, 400, TyRGBA(0, 0, 0, 255),
    taLeftJustify, tlCenter, False);
end;

procedure AddChartScenes;
begin
  Group(96, 1, CWhite, True, True);
  Add('c_blend_half_fill', 300, 200, CbHalfFill);
  Add('c_blend_half_stroke', 400, 200, CbHalfStroke);
  Add('c_blend_two_half_fills', 220, 200, CbTwoHalfFills);
  Add('c_blend_edge', 300, 200, CbEdge);
  Add('c_blend_split_area', 400, 300, CbSplitArea);
  Group(96, 1, 0, False, False);
  Add('c_shadow_gauss20', 300, 300, ShGauss20);
  Add('c_shadow_gauss2', 100, 100, ShGauss2);
  Add('c_shadow_gauss1', 100, 100, ShGauss1);
  Add('c_shadow_boxes6', 300, 300, ShBoxes6);
  Add('c_shadow_wide64', 500, 300, ShWide64);
  Add('c_shadow_square40', 400, 400, ShSquare40);
  Add('c_shadow_square64', 400, 600, ShSquare64);
  Add('c_shadow_mask40', 400, 400, ShMask40);
  Add('c_shadow_offset_device', 300, 200, ShOffsetDevice);
  Add('c_shadow_star', 240, 240, ShStar);
  Add('c_shadow_ring_stroke', 200, 200, ShRingStroke);
  Add('c_shadow_ring_fill_stroke', 200, 200, ShRingFillStroke);
  Add('c_shadow_clip', 200, 100, ShClip);
  Add('c_shadow_alpha', 300, 300, ShAlpha);
  Add('c_shadow_none_alpha0', 120, 120, ShNoneAlpha0);
  Add('c_shadow_cleared', 120, 120, ShCleared);
  Add('c_shadow_mask', 100, 100, ShMask);
  Group(96, 1, CWhite, True, True);
  Add('c_lines_series', 400, 260, LnSeries);
  Add('c_lines_ripple', 320, 160, LnEffectRipple);
  Add('c_lines_label_box', 260, 130, LnLabelBox);
  Add('c_lines_axis_shadow', 300, 140, LnAxisPenShadow);
  Add('c_lines_polar', 300, 220, LnPolar);
  Add('c_lines_markline', 270, 120, LnMarkLine);
  Add('c_textdash_halo', 240, 100, TdHaloDash);
  Add('c_textdash_box', 260, 60, TdBoxBorder);
  Add('c_multiline_captions', 340, 100, MlCaptions);
  Add('c_multiline_turned', 260, 200, MlTurned);
  Add('c_fontstyle', 320, 180, FsStyles);
  { the chart on a transparent layer (a layer in motion), and at 144 PPI }
  Group(96, 1, 0, True, True);
  Add('c_lines_series_clear', 400, 260, LnSeries);
  Add('c_lines_label_box_clear', 260, 130, LnLabelBox);
  Group(144, 1, CWhite, True, True);
  Add('c_lines_series_144', 600, 390, LnSeries);
  Add('c_fontstyle_144', 480, 270, FsStyles);
  { and at 2x }
  Group(96, 2, CWhite, True, True);
  Add('c2_lines_series', 400, 260, LnSeries);
  Add('c2_lines_label_box', 260, 130, LnLabelBox);
  Add('c2_lines_polar', 300, 220, LnPolar);
  Add('c2_shadow_star', 240, 240, ShStar);
end;
