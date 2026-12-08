{ THE WORKLOADS of the performance comparison (plan decision 13): seven frames at 1200 x 800 drawn as the
  chart draws -- on its white ground, Canvas2D.linearBlend on, FastStrokes on -- each three times to warm
  up, then fifteen times measured; the median of the fifteen, in milliseconds, from BeginPaintOnScaled to
  EndPaint (the ground is laid before the clock starts). The same calls on both sides; the numbers come
  from the same LCG.
  - frame: a typical chart frame: title, legend, grid, two axes with labels, a bar series with a ramp, a
    smooth line series with its area and symbols, a tooltip;
  - polylines: five polylines of 2000 points, 1.5 px, round joins;
  - scatter: 20000 circle symbols of radius 3 to 6, at alpha 0.8;
  - bars: 600 bars, filled, with a 1 px border;
  - texts: 300 captions at 12 px;
  - largebars: a bar series in large mode, 20,000 bars, through AdvanceChart.Render (its large-batch fast
    path: tyadvchart_paint.large.inc);
  - largescatter: a scatter series in large mode, 50,000 circles of size 5, the same way. }

const
  BenchW = 1200;
  BenchH = 800;
  BenchSeries: array[0..4] of TTyColor = ($FF5470C6, $FF91CC75, $FFFAC858, $FFEE6666, $FF73C0DE);

procedure BenchFrame(P: TTyPainter);
var
  i, k: Integer;
  x, y, h: Double;
  stops: array of TTyGradStop;
  f: TTyFill;
begin
  GLcg := 11;
  P.DrawText(Rect(0, 10, BenchW, 40), 'Monthly revenue by region ' + ZhWord, '', 1001800, 700,
    TyRGBA(51, 51, 51, 255), taCenter, tlCenter, False);
  for k := 0 to 3 do
  begin
    P.BeginPath;
    P.RoundRectPath(420 + k * 100, 50, 445 + k * 100, 64, 3);
    P.FillPath(BenchSeries[k]);
    P.DrawText(Rect(450 + k * 100, 47, 520 + k * 100, 67), 'Series ' + IntToStr(k), '', 12, 400,
      TyRGBA(51, 51, 51, 255), taLeftJustify, tlCenter, False);
  end;
  P.SaveState;
  P.SetLineDash([4, 4]);
  for i := 0 to 8 do
  begin
    P.BeginPath;
    P.MoveTo(80, 100.5 + i * 75);
    P.LineTo(1160, 100.5 + i * 75);
    P.StrokePath(TyRGBA(224, 230, 241, 255), 1);
  end;
  P.RestoreState;
  P.BeginPath;
  P.MoveTo(80, 700.5);
  P.LineTo(1160, 700.5);
  P.StrokePath(TyRGBA(110, 112, 121, 255), 1);
  for i := 0 to 8 do
    P.DrawText(Rect(0, 90 + i * 75, 72, 110 + i * 75), IntToStr((8 - i) * 250), '', 12, 400,
      TyRGBA(110, 112, 121, 255), taRightJustify, tlCenter, False);
  SetLength(stops, 2);
  stops[0] := Stop(0, TyRGBA(84, 112, 198, 255));
  stops[1] := Stop(1, TyRGBA(145, 204, 117, 255));
  for i := 0 to 23 do
  begin
    x := 95 + i * 45;
    h := 80 + Lcg * 500;
    P.BeginPath;
    P.RectPath(x, 700 - h, x + 18, 700);
    P.FillPathGradient(stops, 0, 100, 0, 700, 0);
    P.DrawText(Rect(Round(x) - 10, 705, Round(x) + 28, 725), 'M' + IntToStr(i + 1), '', 12, 400,
      TyRGBA(110, 112, 121, 255), taCenter, tlCenter, False);
  end;
  stops[0] := Stop(0, TyRGBA(238, 102, 102, 140));
  stops[1] := Stop(1, TyRGBA(238, 102, 102, 0));
  P.BeginPath;
  P.MoveTo(104, 700);
  for i := 0 to 23 do
  begin
    y := 200 + Lcg * 300;
    P.LineTo(104 + i * 45, y);
  end;
  P.LineTo(104 + 23 * 45, 700);
  P.ClosePath;
  P.FillPathGradient(stops, 0, 200, 0, 700, 0);
  GLcg := 12;
  P.SetLineJoin(tljRound);
  P.BeginPath;
  for i := 0 to 23 do
  begin
    y := 200 + Lcg * 300;
    if i = 0 then
      P.MoveTo(104, y)
    else
      P.CurveTo(104 + i * 45 - 30, y, 104 + i * 45 - 15, y, 104 + i * 45, y);
  end;
  P.StrokePath(TyRGBA(238, 102, 102, 255), 2);
  GLcg := 12;
  for i := 0 to 23 do
  begin
    y := 200 + Lcg * 300;
    P.BeginPath;
    P.CirclePath(104 + i * 45, y, 4);
    P.FillPath(TyRGBA(255, 255, 255, 255));
    P.StrokePath(TyRGBA(238, 102, 102, 255), 2);
  end;
  f := SolidFill(TyRGBA(255, 255, 255, 242));
  P.DropShadow(Rect(700, 150, 900, 250), 4, TyRGBA(0, 0, 0, 51), 10, Point(1, 2));
  P.FillBackground(Rect(700, 150, 900, 250), f, 4, True);
  P.StrokeBorder(Rect(700, 150, 900, 250), 4, 1, TyRGBA(238, 102, 102, 255));
  for k := 0 to 3 do
    P.DrawText(Rect(712, 158 + k * 21, 890, 178 + k * 21), 'Series ' + IntToStr(k) + '   ' + IntToStr(100 * k + 37),
      '', 12, 400, TyRGBA(102, 102, 102, 255), taLeftJustify, tlCenter, False);
end;

procedure BenchPolylines(P: TTyPainter);
var
  i, k: Integer;
  y: Double;
begin
  GLcg := 21;
  P.SetLineJoin(tljRound);
  for k := 0 to 4 do
  begin
    P.BeginPath;
    y := 150 + k * 120;
    P.MoveTo(10, y);
    for i := 1 to 1999 do
    begin
      y := y + (Lcg - 0.5) * 30;
      if y < 20 then y := 20;
      if y > 780 then y := 780;
      P.LineTo(10 + i * 0.59, y);
    end;
    P.StrokePath(BenchSeries[k], 1.5);
  end;
end;

procedure BenchScatter(P: TTyPainter);
var
  i: Integer;
  c: TTyColor;
begin
  GLcg := 31;
  for i := 0 to 19999 do
  begin
    c := (BenchSeries[i mod 5] and $00FFFFFF) or $CC000000;
    P.BeginPath;
    P.CirclePath(10 + Lcg * 1180, 10 + Lcg * 780, 3 + Lcg * 3);
    P.FillPath(c);
  end;
end;

procedure BenchBars(P: TTyPainter);
var
  i: Integer;
  x, h: Double;
begin
  GLcg := 41;
  for i := 0 to 599 do
  begin
    x := 10 + i * 1.95;
    h := 20 + Lcg * 740;
    P.BeginPath;
    P.RectPath(x, 790 - h, x + 1.5, 790);
    P.FillPath(BenchSeries[i mod 5]);
    P.StrokePath(TyRGBA(255, 255, 255, 255), 1);
  end;
end;

procedure BenchTexts(P: TTyPainter);
var
  i: Integer;
  x, y: Integer;
begin
  GLcg := 51;
  for i := 0 to 299 do
  begin
    x := Round(Lcg * 1100);
    y := Round(Lcg * 770);
    P.DrawText(Rect(x, y, x + 100, y + 20), 'Label ' + IntToStr(i * 37 mod 1000), '', 1001200, 400,
      TyRGBA(51, 51, 51, 255), taLeftJustify, tlCenter, False);
  end;
end;

{ one run of a workload, in ticks }
function BenchOnce(AProc: TSceneProc; ABmp: TTyBitmap): Int64;
var
  p: TTyPainter;
  sc: TTyCanvasScale;
  t0: Int64;
begin
  ABmp.Fill(Px(255, 255, 255, 255));
  sc.Scale := 1;
  sc.DeviceUnits := False;
  p := TTyPainter.Create;
  try
    t0 := Ticks;
    p.BeginPaintOnScaled(nil, Rect(0, 0, BenchW, BenchH), 96, ABmp, sc);
    p.Bitmap.Canvas2D.linearBlend := True;
    p.FastStrokes := True;
    AProc(p);
    p.EndPaint;
    Result := Ticks - t0;
  finally
    p.Free;
  end;
end;

procedure BenchOne(const AName: string; AProc: TSceneProc);
var
  bmp: TTyBitmap;
  runs: array[0..14] of Int64;
  i, j: Integer;
  t: Int64;
begin
  bmp := NewBitmap(BenchW, BenchH, TyRGBA(255, 255, 255, 255));
  try
    for i := 1 to 3 do
      BenchOnce(AProc, bmp);
    for i := 0 to 14 do
      runs[i] := BenchOnce(AProc, bmp);
  finally
    bmp.Free;
  end;
  for i := 1 to 14 do
  begin
    t := runs[i];
    j := i - 1;
    while (j >= 0) and (runs[j] > t) do
    begin
      runs[j + 1] := runs[j];
      Dec(j);
    end;
    runs[j + 1] := t;
  end;
  Writeln('bench ', AName, ' ', Format('%.3f', [runs[7] * 1000.0 / TickFrequency]));
end;

procedure BenchLargeBars(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeBars(20000, 50, 1100 / 20000, 780, 740, 0.7 * 1100 / 20000, 0, 111),
    Cardinal(BenchSeries[0]), 0, 0, 1));
end;

procedure BenchLargeScatter(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(50000, tsyCircle, 5, 5, False, BenchW, BenchH, 112),
    Cardinal(BenchSeries[1]), 0, 0, 1));
end;

procedure RunBench;
begin
  BenchOne('frame', BenchFrame);
  BenchOne('polylines', BenchPolylines);
  BenchOne('scatter', BenchScatter);
  BenchOne('bars', BenchBars);
  BenchOne('texts', BenchTexts);
  BenchOne('largebars', BenchLargeBars);
  BenchOne('largescatter', BenchLargeScatter);
end;
