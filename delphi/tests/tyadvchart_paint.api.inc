{ THE PAINTER'S OWN ANSWERS, after the text cases in the text transcript: MeasureText and TextBaseline
  (the text the chart lays out by), Scale and ScaleF, the frame's DeviceScale, PPI and Opacity,
  PathBounds and PathContains (test.painter.vector's hit tests, and at 2x test.devicescale.painter's),
  the canvas helpers with no canvas (TyCanvasDeviceScale, TyCanvasRect, TyDrawRasterBitmap: phase 3
  brings the framework's canvases), TyColorToBGRA, FastStrokes and StrokePathByDistance on another
  thread, a fill whose edges share their y by the hundred thousand, and how often the chart's large-batch
  fast path draws (tyadvchart_paint.large.inc). One line each, 'A' and a tab first; numbers that
  are not whole with four decimals. }

function ApiF(AValue: Double): string;
begin
  Result := Format('%.4f', [AValue]);
end;

function ApiB(AValue: Boolean): string;
begin
  if AValue then Result := 'True' else Result := 'False';
end;

{ FastStrokes and StrokePathByDistance off the main thread. TyControls' painter takes its hairline and
  band rasterisers on the main thread only (FastStrokePen: GetCurrentThreadId <> MainThreadID; they keep
  process-global scratch), so on another thread thin strokes are the pen's with FastStrokes on or off,
  and a band by distance is StrokePathKept's stroke, byte for byte. On the main thread both differ from
  the pen's: that is what makes the comparison mean something. }
type
  TApiStrokeThread = class(TThread)
  protected
    procedure Execute; override;
  public
    Answer: string;
  end;

{ AKind 0: hairlines, FastStrokes off; 1: the same, FastStrokes on; 2: 3 px spokes by StrokePathKept;
  3: the same by StrokePathByDistance }
function ApiStrokes(AKind: Integer): TTyBitmap;
var
  p: TTyPainter;
  i: Integer;
  a: Double;
begin
  Result := NewBitmap(80, 60, TyRGBA(255, 255, 255, 255));
  p := TTyPainter.Create;
  try
    p.BeginPaintOn(nil, Rect(0, 0, 80, 60), 96, Result);
    p.FastStrokes := AKind = 1;
    p.BeginPath;
    for i := 0 to 7 do
    begin
      a := i * Pi / 8;
      p.MoveTo(40 + 5 * Cos(a), 30 + 5 * Sin(a));
      p.LineTo(40 + 28 * Cos(a), 30 + 28 * Sin(a));
    end;
    case AKind of
      0, 1: p.StrokePath(TyRGBA(30, 30, 30, 255), 0.5);
      2: p.StrokePathKept(TyRGBA(30, 30, 30, 255), 3);
    else
      p.StrokePathByDistance(TyRGBA(30, 30, 30, 255), 3);
    end;
    p.EndPaint;
  finally
    p.Free;
  end;
end;

function ApiSame(A, B: TTyBitmap): string;
var
  x, y: Integer;
  ca, cb: TTyPixel;
begin
  Result := 'same';
  for y := 0 to A.Height - 1 do
    for x := 0 to A.Width - 1 do
    begin
      ca := A.GetPixel(x, y);
      cb := B.GetPixel(x, y);
      if (ca.red <> cb.red) or (ca.green <> cb.green) or (ca.blue <> cb.blue) or (ca.alpha <> cb.alpha) then
      begin
        Result := 'differ';
        Exit;
      end;
    end;
end;

function ApiStrokeAnswers: string;
var
  b: array[0..3] of TTyBitmap;
  k: Integer;
begin
  for k := 0 to 3 do
    b[k] := nil;
  try
    for k := 0 to 3 do
      b[k] := ApiStrokes(k);
    Result := 'hairline ' + ApiSame(b[0], b[1]) + #9'band ' + ApiSame(b[2], b[3]);
  finally
    for k := 0 to 3 do
      b[k].Free;
  end;
end;

procedure TApiStrokeThread.Execute;
begin
  try
    Answer := ApiStrokeAnswers;
  except
    on E: Exception do
      Answer := 'raises ' + E.ClassName;
  end;
end;

{ A path whose edges share their y by the hundred thousand, as the bars of a large bar series share their
  foot. BGRA's edge sort (TOnePassFillPolyInfo.QuickSortByY) recurses once for each edge of such a run:
  FPC's stack holds it, Delphi's 1 MB did not (EStackOverflow). 60,001 copies of one rect: their
  240,004 corners sit on two rows, and the rect comes out filled under either fill rule. }
function ApiManyEqualY: string;
const
  N = 60001;
var
  bmp: TTyBitmap;
  p: TTyPainter;
  i, x, y, inked: Integer;
  c: TTyPixel;
begin
  bmp := NewBitmap(30, 8, TyRGBA(255, 255, 255, 255));
  try
    p := TTyPainter.Create;
    try
      p.BeginPaintOn(nil, Rect(0, 0, 30, 8), 96, bmp);
      p.BeginPath;
      for i := 1 to N do
        p.RectPath(10, 2, 20, 6);
      p.FillPath(TyRGBA(30, 30, 30, 255));
      p.EndPaint;
    finally
      p.Free;
    end;
    inked := 0;
    for y := 0 to bmp.Height - 1 do
      for x := 0 to bmp.Width - 1 do
      begin
        c := bmp.GetPixel(x, y);
        if (c.red <> 255) or (c.green <> 255) or (c.blue <> 255) then Inc(inked);
      end;
    c := bmp.GetPixel(15, 4);
    Result := IntToStr(N) + ' rects'#9 + IntToStr(inked) + ' px inked'#9'middle ' + IntToStr(c.red) + ','
      + IntToStr(c.green) + ',' + IntToStr(c.blue) + ',' + IntToStr(c.alpha);
  finally
    bmp.Free;
  end;
end;

{ How many times AdvanceChart.Render drew through the large-batch fast path (its layer: FastBatch) for one
  batch of bars that is filled and stroked: once for the fill, once for the pen. }
function ApiLargeFastPaths: string;
var
  bmp: TTyBitmap;
  p: TTyPainter;
  n0: Integer;
begin
  bmp := NewBitmap(60, 40, TyRGBA(255, 255, 255, 255));
  try
    p := TTyPainter.Create;
    try
      p.BeginPaintOn(nil, Rect(0, 0, 60, 40), 96, bmp);
      n0 := TyAdvChartLargeFastPathsForTest;
      TyRenderElement(p, LargeElement(LargeBars(10, 5, 5, 35, 25, 3, 0, 7), CLargeBlue, CLargeDark, 1, 1));
      Result := IntToStr(TyAdvChartLargeFastPathsForTest - n0);
      p.EndPaint;
    finally
      p.Free;
    end;
  finally
    bmp.Free;
  end;
end;

{ The large scenes (tyadvchart_paint.large.inc) drawn again as RunScene draws them, each answering how many
  times Render took the large-batch fast path for it: the scenes compare the pixels, this the path (the
  ordinary path draws most of them within the metric too). }
procedure ApiLargeScenes(AOut: TStrings);
var
  i, n0: Integer;
  bmp: TTyBitmap;
  p: TTyPainter;
  sc: TTyCanvasScale;
  S: TScene;
begin
  SetLength(GScenes, 0);
  AddLargeScenes;
  for i := 0 to High(GScenes) do
  begin
    S := GScenes[i];
    sc.Scale := S.Scale;
    sc.DeviceUnits := False;
    bmp := NewBitmap(S.W * S.Scale, S.H * S.Scale, S.Ground);
    p := TTyPainter.Create;
    try
      p.BeginPaintOnScaled(nil, Rect(0, 0, S.W, S.H), S.PPI, bmp, sc);
      if S.Linear then
        p.Bitmap.Canvas2D.linearBlend := True;
      p.FastStrokes := S.Fast;
      n0 := TyAdvChartLargeFastPathsForTest;
      S.Proc(p);
      AOut.Add('A'#9'largefastpaths'#9 + S.Name + #9 + IntToStr(TyAdvChartLargeFastPathsForTest - n0));
      p.EndPaint;
    finally
      p.Free;
      bmp.Free;
    end;
  end;
  SetLength(GScenes, 0);
end;

procedure ApiTranscript(AOut: TStrings);
const
  { 81 fonts in all (three PPIs, the last at 2x too: 96, 144, 192 raster), under BGRA's 100 (see the
    program's header) }
  CFonts: array[0..2] of string = ('', 'Segoe UI', 'Microsoft YaHei');
  CSizes: array[0..2] of Integer = (9, 1001400, 20);
  CWeights: array[0..2] of Integer = (400, 700, 400 or TyFontItalic);
  CPPIs: array[0..1] of Integer = (96, 144);
var
  p: TTyPainter;
  bmp: TTyBitmap;
  sc: TTyCanvasScale;
  f, s, w, k, m: Integer;
  saved: LongWord;
  sz: TSize;
  x, y, bw, bh: Double;
  r: TRect;
  c: TTyPixel;
  texts: array[0..3] of string;
  th: TApiStrokeThread;
begin
  texts[0] := 'Ag';
  texts[1] := 'Category 42';
  texts[2] := TxtChinese;
  texts[3] := TxtArabic + ' Q1';
  for k := 0 to High(CPPIs) do
    for m := 1 to 2 do
    begin
      { 96 x 1, 96 x 2, 144 x 1 }
      if (k = 1) and (m = 2) then Continue;
      sc.Scale := m;
      sc.DeviceUnits := False;
      bmp := NewBitmap(40 * sc.Scale, 30 * sc.Scale, 0);
      p := TTyPainter.Create;
      try
        p.BeginPaintOnScaled(nil, Rect(0, 0, 40, 30), CPPIs[k], bmp, sc);
        AOut.Add('A'#9'frame'#9 + IntToStr(CPPIs[k]) + 'x' + IntToStr(sc.Scale) + #9'DeviceScale='
          + IntToStr(p.DeviceScale) + #9'PPI=' + IntToStr(p.PPI) + #9'Opacity=' + ApiF(p.Opacity)
          + #9'Scale(1)=' + IntToStr(p.Scale(1)) + #9'Scale(7)=' + IntToStr(p.Scale(7))
          + #9'ScaleF(1)=' + ApiF(p.ScaleF(1)) + #9'ScaleF(2.5)=' + ApiF(p.ScaleF(2.5)));
        for f := 0 to High(CFonts) do
          for s := 0 to High(CSizes) do
            for w := 0 to High(CWeights) do
            begin
              AOut.Add('A'#9'baseline'#9 + IntToStr(CPPIs[k]) + 'x' + IntToStr(sc.Scale) + #9 + CFonts[f]
                + #9 + IntToStr(CSizes[s]) + #9 + IntToStr(CWeights[w]) + #9
                + ApiF(p.TextBaseline(CFonts[f], CSizes[s], CWeights[w])));
              sz := p.MeasureText(texts[(f + s + w) mod 4], CFonts[f], CSizes[s], CWeights[w]);
              AOut.Add('A'#9'measure'#9 + IntToStr(CPPIs[k]) + 'x' + IntToStr(sc.Scale) + #9 + CFonts[f]
                + #9 + IntToStr(CSizes[s]) + #9 + IntToStr(CWeights[w]) + #9 + IntToStr((f + s + w) mod 4)
                + #9 + IntToStr(sz.cx) + 'x' + IntToStr(sz.cy));
            end;
        { the hit tests: a translated rect, a ring by both rules (TestPathContainsRespectsTheTransform,
          TestTheHitTestUsesTheRuleItWasGiven), its bounds }
        p.SaveState;
        p.Translate(10, 0);
        p.BeginPath;
        p.RectPath(0, 0, 8, 30);
        AOut.Add('A'#9'contains'#9 + IntToStr(CPPIs[k]) + 'x' + IntToStr(sc.Scale) + #9'translated'#9
          + ApiB(p.PathContains(14, 15)) + #9 + ApiB(p.PathContains(4, 15)));
        p.RestoreState;
        p.BeginPath;
        p.MoveTo(20 + 14, 15);
        p.ArcTo(20, 15, 14, 0, 2 * Pi, False);
        p.ClosePath;
        p.MoveTo(20 + 7, 15);
        p.ArcTo(20, 15, 7, 0, 2 * Pi, False);
        p.ClosePath;
        AOut.Add('A'#9'contains'#9 + IntToStr(CPPIs[k]) + 'x' + IntToStr(sc.Scale) + #9'ring'#9
          + ApiB(p.PathContains(20, 15 - 10, tfrEvenOdd)) + #9 + ApiB(p.PathContains(20, 15, tfrEvenOdd))
          + #9 + ApiB(p.PathContains(20, 15, tfrNonZero)) + #9 + ApiB(p.PathContains(20.5, 1.5))
          + #9 + ApiB(p.PathContains(20, 0.5)));
        if p.PathBounds(x, y, bw, bh) then
          AOut.Add('A'#9'bounds'#9 + IntToStr(CPPIs[k]) + 'x' + IntToStr(sc.Scale) + #9 + ApiF(x) + #9
            + ApiF(y) + #9 + ApiF(bw) + #9 + ApiF(bh))
        else
          AOut.Add('A'#9'bounds'#9 + IntToStr(CPPIs[k]) + 'x' + IntToStr(sc.Scale) + #9'none');
        p.FillPath(TyRGBA(255, 0, 0, 255), tfrNonZero);
        p.BeginPath;
        if p.PathBounds(x, y, bw, bh) then
          AOut.Add('A'#9'bounds'#9'empty'#9'some')
        else
          AOut.Add('A'#9'bounds'#9'empty'#9'none');
        p.BeginPath;
        p.MoveTo(3, 4);
        p.CurveTo(10, -6, 20, 30, 33, 9);
        p.QuadTo(36, 28, 5, 20);
        if p.PathBounds(x, y, bw, bh) then
          AOut.Add('A'#9'bounds'#9'curves'#9 + ApiF(x) + #9 + ApiF(y) + #9 + ApiF(bw) + #9 + ApiF(bh));
        p.BeginPath;
        p.SvgPathIn('M0,0 L10,0 L5,10 Z', Rect(5, 5, 35, 25));
        if p.PathBounds(x, y, bw, bh) then
          AOut.Add('A'#9'bounds'#9'svg'#9 + ApiF(x) + #9 + ApiF(y) + #9 + ApiF(bw) + #9 + ApiF(bh));
        p.EndPaint;
      finally
        p.Free;
        bmp.Free;
      end;
    end;
  { no canvas: one times, the rect as it is, nothing drawn }
  sc := TyCanvasDeviceScale(nil);
  AOut.Add('A'#9'canvas'#9'TyCanvasDeviceScale(nil)'#9 + IntToStr(sc.Scale) + #9 + ApiB(sc.DeviceUnits));
  r := TyCanvasRect(nil, Rect(3, 4, 50, 60));
  AOut.Add('A'#9'canvas'#9'TyCanvasRect(nil)'#9 + IntToStr(r.Left) + ',' + IntToStr(r.Top) + ','
    + IntToStr(r.Right) + ',' + IntToStr(r.Bottom));
  bmp := NewBitmap(4, 4, TyRGBA(1, 2, 3, 4));
  try
    TyDrawRasterBitmap(nil, Rect(0, 0, 4, 4), bmp, True);
  finally
    bmp.Free;
  end;
  AOut.Add('A'#9'canvas'#9'TyDrawRasterBitmap(nil)'#9'returned');
  { the pin around a draw: on Lazarus BGRA's filler takes its pivots from Random; on Delphi nothing does }
  saved := TyPinBgraRandom;
  TyUnpinBgraRandom(saved);
  AOut.Add('A'#9'random'#9'TyPinBgraRandom/TyUnpinBgraRandom'#9'returned');
  for k := 0 to 4 do
  begin
    case k of
      0: c := TyColorToBGRA(TyRGBA(10, 20, 30, 40));
      1: c := TyColorToBGRA(TTyColor($FFFFFFFF));
      2: c := TyColorToBGRA(TTyColor(0));
      3: c := TyColorToBGRA(TTyColor($80FF8000));
    else
      c := TyColorToBGRA(TTyColor($01020304));
    end;
    AOut.Add('A'#9'color'#9 + IntToStr(k) + #9 + IntToStr(c.red) + ',' + IntToStr(c.green) + ','
      + IntToStr(c.blue) + ',' + IntToStr(c.alpha));
  end;
  { the fast strokes on this thread and on another (see TApiStrokeThread) }
  AOut.Add('A'#9'faststrokes'#9'main thread'#9 + ApiStrokeAnswers);
  th := TApiStrokeThread.Create(False);
  try
    th.WaitFor;
    AOut.Add('A'#9'faststrokes'#9'other thread'#9 + th.Answer);
  finally
    th.Free;
  end;
  AOut.Add('A'#9'manyequaly'#9 + ApiManyEqualY);
  AOut.Add('A'#9'largefastpaths'#9'a batch of bars filled and stroked'#9 + ApiLargeFastPaths);
  ApiLargeScenes(AOut);
end;
