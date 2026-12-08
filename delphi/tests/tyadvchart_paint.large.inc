{ THE CHART'S LARGE BATCHES (scenes l_ and l2_), drawn through AdvanceChart.Render's TyRenderElement as the
  chart draws them. A series in large mode is one element of kind cskLarge (AdvanceChart.Large), and Render
  draws such a batch of flat colours, under no transform but the device scale's, row by row on a layer laid
  on the bitmap once: the large-batch fast path, tyControls.AdvanceChart.FastBatch -- on Lazarus BGRABitmap's
  own primitives (source/lazarus/), on Delphi ports of them and the painter's raster (delphi/chart/). Each
  scene builds its rows by hand, as AdvanceChart.Marks writes them (Float32 numbers, device pixels), on the
  chart's white. }

{ one batch as an element: AFill 0 is no fill, APen 0 no stroke }
function LargeElement(const AGeom: TTyLargeGeom; AFill, AStroke: Cardinal; APen, AAlpha: Double):
  TTyChartElement;
var
  sh: TTyChartShape;
  g: TTyLargeGeom;
begin
  g := AGeom;
  TyLargeSetBox(g);
  sh := Default(TTyChartShape);
  sh.Kind := cskLarge;
  sh.Large := g;
  Result := TyChartElement(sh);
  Result.Style.HasFill := AFill <> 0;
  Result.Style.FillColor := TTyChartColor(AFill);
  Result.Style.StrokeColor := TTyChartColor(AStroke);
  Result.Style.StrokeWidthLogical := APen;
  Result.Style.Alpha := AAlpha;
end;

{ AN bars of width ABarW, AStep apart from AX0 along the base axis, standing on ABase and reaching up to
  AMaxH from it (BaseDim 0: x is the base axis, the bars grow up; 1: y is, they grow right) }
function LargeBars(AN: Integer; AX0, AStep, ABase, AMaxH, ABarW: Double; ABaseDim: Integer;
  ASeed: LongWord): TTyLargeGeom;
var
  i: Integer;
begin
  Result := Default(TTyLargeGeom);
  Result.Kind := lgkBar;
  Result.BaseDim := ABaseDim;
  Result.BarW := ABarW;
  SetLength(Result.Pts, AN * 3);
  SetLength(Result.Idx, AN);
  GLcg := ASeed;
  for i := 0 to AN - 1 do
  begin
    if ABaseDim = 0 then
    begin
      Result.Pts[i * 3] := TyLargeF32(AX0 + i * AStep);
      Result.Pts[i * 3 + 1] := TyLargeF32(ABase);
      Result.Pts[i * 3 + 2] := TyLargeF32(-(4 + Lcg * AMaxH));
    end
    else
    begin
      Result.Pts[i * 3] := TyLargeF32(ABase);
      Result.Pts[i * 3 + 1] := TyLargeF32(AX0 + i * AStep);
      Result.Pts[i * 3 + 2] := TyLargeF32(4 + Lcg * AMaxH);
    end;
    Result.Idx[i] := i;
  end;
end;

{ AN symbols of AKind, AW x AH, scattered over AAreaW x AAreaH less a margin of 8 }
function LargeSymbols(AN: Integer; AKind: TTySymbolKind; AW, AH: Double; ABoost: Boolean;
  AAreaW, AAreaH: Double; ASeed: LongWord): TTyLargeGeom;
var
  i: Integer;
begin
  Result := Default(TTyLargeGeom);
  Result.Kind := lgkSymbol;
  Result.SymKind := Ord(AKind);
  Result.SymW := AW;
  Result.SymH := AH;
  Result.Boost := ABoost;
  Result.HitMin := 4;
  SetLength(Result.Pts, AN * 2);
  GLcg := ASeed;
  for i := 0 to AN - 1 do
  begin
    Result.Pts[i * 2] := TyLargeF32(8 + Lcg * (AAreaW - 16));
    Result.Pts[i * 2 + 1] := TyLargeF32(8 + Lcg * (AAreaH - 16));
  end;
end;

{ AN lines across AAreaW x AAreaH: two points each, or (APoly) polylines of 5; ACurve the curveness }
function LargeLines(AN: Integer; APoly: Boolean; ACurve, AAreaW, AAreaH: Double; ASeed: LongWord):
  TTyLargeGeom;
var
  i, k, n: Integer;
begin
  Result := Default(TTyLargeGeom);
  Result.Kind := lgkLines;
  Result.LinesPoly := APoly;
  Result.LinesCurve := ACurve;
  Result.LineW := 1;
  GLcg := ASeed;
  n := 0;
  for i := 0 to AN - 1 do
    if APoly then
    begin
      SetLength(Result.Pts, n + 11);
      Result.Pts[n] := 5;
      for k := 0 to 4 do
      begin
        Result.Pts[n + 1 + k * 2] := TyLargeF32(8 + Lcg * (AAreaW - 16));
        Result.Pts[n + 2 + k * 2] := TyLargeF32(8 + Lcg * (AAreaH - 16));
      end;
      Inc(n, 11);
    end
    else
    begin
      SetLength(Result.Pts, n + 4);
      for k := 0 to 3 do
        if k mod 2 = 0 then Result.Pts[n + k] := TyLargeF32(8 + Lcg * (AAreaW - 16))
        else Result.Pts[n + k] := TyLargeF32(8 + Lcg * (AAreaH - 16));
      Inc(n, 4);
    end;
  TyLargeLinesIndex(Result);
end;

{ AN candles' lines from low to high, every other one of the sign drawn }
function LargeCandles(AN: Integer; AAreaW, AAreaH: Double; ASeed: LongWord): TTyLargeGeom;
var
  i: Integer;
  y0, y1: Double;
begin
  Result := Default(TTyLargeGeom);
  Result.Kind := lgkCandle;
  Result.Sign := 1;
  SetLength(Result.Pts, AN * 4);
  GLcg := ASeed;
  for i := 0 to AN - 1 do
  begin
    if i mod 2 = 0 then Result.Pts[i * 4] := 1 else Result.Pts[i * 4] := -1;
    Result.Pts[i * 4 + 1] := TyLargeF32(8 + i * (AAreaW - 16) / AN);
    y0 := 8 + Lcg * (AAreaH - 16);
    y1 := 8 + Lcg * (AAreaH - 16);
    Result.Pts[i * 4 + 2] := TyLargeF32(Min(y0, y1));
    Result.Pts[i * 4 + 3] := TyLargeF32(Max(y0, y1));
  end;
end;

const
  CLargeBlue = $FF5470C6;
  CLargeGreen = $FF91CC75;
  CLargeDark = $FF333333;
  CLargeRed = $FFEE6666;

procedure LBarsThin(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeBars(300, 10, 0.73, 132, 118, 0.55, 0, 81), CLargeBlue, 0, 0, 1));
end;

procedure LBarsWide(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeBars(18, 6.3, 12.4, 132, 118, 9.37, 0, 82), CLargeGreen, 0, 0, 1));
end;

procedure LBarsHorizontal(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeBars(40, 8, 3.1, 12.5, 200, 2.6, 1, 83), CLargeBlue, 0, 0, 1));
end;

procedure LBarsAlphaStroke(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeBars(30, 8, 7.6, 132, 118, 5.5, 0, 84), CLargeGreen, CLargeDark, 1,
    0.7));
end;

procedure LBarsClip(P: TTyPainter);
var
  el: TTyChartElement;
begin
  el := LargeElement(LargeBars(60, 8, 3.7, 132, 118, 2.2, 0, 85), CLargeRed, 0, 0, 1);
  el.HasClip := True;
  el.ClipRect := TyRectF(40.5, 30.25, 190.75, 120);
  TyRenderElement(P, el);
end;

procedure LCircles(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(160, tsyCircle, 7, 7, False, 240, 140, 91), CLargeBlue, 0,
    0, 1));
end;

procedure LCirclesStroke(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(90, tsyCircle, 10, 10, False, 240, 140, 92), CLargeGreen,
    CLargeDark, 1.5, 0.8));
end;

procedure LCirclesRing(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(70, tsyCircle, 12, 12, False, 240, 140, 93), 0, CLargeRed,
    2, 1));
end;

procedure LBoost(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(400, tsyCircle, 3, 3, True, 240, 140, 94), CLargeBlue, 0, 0,
    1));
end;

procedure LRects(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(120, tsyRect, 6, 4, False, 240, 140, 95), CLargeGreen,
    CLargeDark, 1, 1));
end;

procedure LSquares(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(120, tsySquare, 7, 5, False, 240, 140, 96), CLargeBlue, 0,
    0, 1));
end;

procedure LRoundRects(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(60, tsyRoundRect, 12, 8, False, 240, 140, 97), CLargeGreen,
    CLargeDark, 1, 1));
end;

procedure LTriangles(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(80, tsyTriangle, 9, 9, False, 240, 140, 98), CLargeRed, 0,
    0, 1));
end;

procedure LDiamonds(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(70, tsyDiamond, 10, 8, False, 240, 140, 99), CLargeBlue,
    CLargeDark, 1, 0.9));
end;

procedure LLines(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeLines(60, False, 0, 240, 140, 101), 0, CLargeBlue, 1, 1));
end;

procedure LLinesCurve(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeLines(40, False, 0.25, 240, 140, 102), 0, CLargeRed, 1.5, 0.8));
end;

procedure LLinesPoly(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeLines(25, True, 0, 240, 140, 103), 0, CLargeGreen, 1, 1));
end;

procedure LCandles(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeCandles(80, 240, 140, 104), 0, CLargeDark, 1, 1));
end;

{ pens wider than the rows' details: a rect's border and polylines at 3 px (their corners are the pen's
  join), thin bars with a pen wider than they are, circles of a radius no more than half the pen }
procedure LRectsPen3(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(60, tsyRect, 10, 7, False, 240, 140, 105), CLargeGreen,
    CLargeDark, 3, 1));
end;

procedure LLinesPolyPen3(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeLines(12, True, 0, 240, 140, 106), 0, CLargeBlue, 3, 1));
end;

procedure LBarsThinStroke(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeBars(60, 8, 3.7, 132, 118, 0.55, 0, 107), CLargeBlue, CLargeDark, 1,
    1));
end;

procedure LCirclesFatPen(P: TTyPainter);
begin
  TyRenderElement(P, LargeElement(LargeSymbols(80, tsyCircle, 2, 2, False, 240, 140, 108), CLargeRed,
    CLargeDark, 2.5, 1));
end;

procedure AddLargeScenes;
begin
  Group(96, 1, CWhite, True, True);
  Add('l_bars_thin', 240, 140, LBarsThin);
  Add('l_bars_wide', 240, 140, LBarsWide);
  Add('l_bars_horizontal', 240, 140, LBarsHorizontal);
  Add('l_bars_alpha_stroke', 240, 140, LBarsAlphaStroke);
  Add('l_bars_clip', 240, 140, LBarsClip);
  Add('l_circles', 240, 140, LCircles);
  Add('l_circles_stroke', 240, 140, LCirclesStroke);
  Add('l_circles_ring', 240, 140, LCirclesRing);
  Add('l_boost', 240, 140, LBoost);
  Add('l_rects', 240, 140, LRects);
  Add('l_squares', 240, 140, LSquares);
  Add('l_roundrects', 240, 140, LRoundRects);
  Add('l_triangles', 240, 140, LTriangles);
  Add('l_diamonds', 240, 140, LDiamonds);
  Add('l_lines', 240, 140, LLines);
  Add('l_lines_curve', 240, 140, LLinesCurve);
  Add('l_lines_poly', 240, 140, LLinesPoly);
  Add('l_candles', 240, 140, LCandles);
  Add('l_rects_pen3', 240, 140, LRectsPen3);
  Add('l_lines_poly_pen3', 240, 140, LLinesPolyPen3);
  Add('l_bars_thin_stroke', 240, 140, LBarsThinStroke);
  Add('l_circles_fat_pen', 240, 140, LCirclesFatPen);
  { at 2x: the layer is device pixels }
  Group(96, 2, CWhite, True, True);
  Add('l2_bars_thin', 240, 140, LBarsThin);
  Add('l2_circles_stroke', 240, 140, LCirclesStroke);
  Add('l2_lines_curve', 240, 140, LLinesCurve);
  Add('l2_rects', 240, 140, LRects);
  Add('l2_rects_pen3', 240, 140, LRectsPen3);
end;
