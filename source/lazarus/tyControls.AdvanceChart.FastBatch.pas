unit tyControls.AdvanceChart.FastBatch;
{$I ../tyControls.AdvanceChart.Compiler.inc}
{ THE LARGE-BATCH FAST PATH, Lazarus' side [Batch 117] [R2-L]: a large batch
  of flat colours drawn on a layer with BGRABitmap's own antialiased
  primitives (an ellipse, a rect, a polygon, a line -- no path machinery, no
  edge table), the layer laid on the bitmap once with the element's alpha;
  and a rect filled as BGRA's FillRectAntialias fills it, byte for byte,
  without the scanline filler's per-row intersection objects.

  Moved out of AdvanceChart.Render as it stood: it is BGRA's brush engine and
  primitives through and through. Render asks TyFastBatchAvailable before it
  takes the path and draws the batch through the painter's own path
  otherwise. The Delphi twin of this unit (same name, delphi/chart/) draws
  the same way, with ports of these primitives and the painter's raster. }
interface

uses
  SysUtils, Math, Types, Classes, Graphics,
  tyControls.Types, tyControls.AdvanceChart.Types, tyControls.AdvanceChart.Shape,
  tyControls.AdvanceChart.Paint,
  BGRABitmap,
  tyControls.Painter,
  { last, as it stood in AdvanceChart.Render: the brush and pixel types
    TyFillRectAntialiasExact is declared in [R2-L] }
  BGRABitmapTypes;

{ whether the fast path is there: True (Lazarus) }
function TyFastBatchAvailable: Boolean;

{ A LARGE BATCH OF FLAT COLOURS ON A LAYER [Batch 117]: AElement's fill
  (AStroke False) or its pen, every row of it drawn opaque on a layer and the
  layer laid on P's bitmap once with the element's alpha (AdvanceChart.Render's
  PaintLargeOnLayer, which counts it). For a cskLarge element with neither a
  ramp nor a pattern nor a dash, no shadow and no blend mode, under no transform
  but the device scale's. }
procedure TyFastBatchPaintLargeOnLayer(P: TTyPainter; const AElement: TTyChartElement;
  AStroke: Boolean);

{ [R2-L] BGRA's ABmp.FillRectAntialias(x, y, x2, y2, AColor) -- pixel-centred,
  in the bitmap's antialiasing draw mode -- byte for byte, the same brush
  calls in the same order, without the scanline filler's per-row
  intersection objects: what a large batch's bars and boost squares are
  drawn with (see the implementation for the rows it follows). }
procedure TyFillRectAntialiasExact(ABmp: TBGRABitmap; x, y, x2, y2: Single;
  const AColor: TBGRAPixel; AMemo: TObject = nil);

{ [R2-L] a memo of what the brush made of a pixel at a coverage: handed to
  every TyFillRectAntialiasExact of one colour (it forgets itself when the
  colour or the draw mode is another) }
function TyRectFillMemoNew: TObject;

implementation

uses tyControls.AdvanceChart.Large, tyControls.AdvanceChart.Symbol,
  { the rows of a large batch (LargeRowBox and the like) }
  tyControls.AdvanceChart.Render;

function TyFastBatchAvailable: Boolean;
begin
  Result := True;
end;

{ WHAT BGRA DOES WITH A RECTANGLE (BGRAPolygon.FillShapeAntialias over a
  TFillRectangleInfo, fmAlternate), row by row, and nothing else. The shape
  is the rect ordered and moved half a pixel (pixel-centred); its rows and
  columns those of floor(x1) .. floor(x2) and floor(y1) .. floor(y2), cut
  to the clip. A scan line at cury meets it, at x1 and x2, when
  y1 <= cury <= y2. Each row is scanned at yb + 1/256 and yb + 255/256:
  - both meet it (or neither does): the "optimised" row -- the two
    intersections are the same, so it is drawn straight from x1 .. x2 (the
    first and last pixel partly covered, as 65535ths), or not at all;
  - one does and the other does not: the row's sixteen sub-scans at
    yb + (2c + 1) / 32, each meeting it adding the same densities (256 a
    full pixel, the partial ends in 256ths), rendered as sixteen-fold
    densities.
  The arithmetic is BGRA's own, in its own types (Single coordinates,
  Int64 rounding, Word densities). A rectangle has no curved segment and
  no third intersection, so nothing else of the filler applies. }
{ A SOLID BRUSH'S PIXEL is a function of the pixel it lands on and the
  coverage alone (BGRASolidBrushDrawPixels: the colour's expanded value
  blended by the coverage's alpha; a coverage of 128 or less leaves it):
  the memo keeps, per colour and draw mode, the last pixels and coverages
  met and what the brush made of them. A batch of thin bars lands the same
  coverage on the same pixel value row after row. }
const
  cRectMemoSize = 4096;

type
  TTyRectFillMemo = class
    Color: TBGRAPixel;
    Mode: TDrawMode;
    Ready: Boolean;
    Keys: array[0..cRectMemoSize - 1] of UInt64;
    Res: array[0..cRectMemoSize - 1] of Cardinal;
  end;

function TyRectFillMemoNew: TObject;
begin
  Result := TTyRectFillMemo.Create;
end;

procedure TyFillRectAntialiasExact(ABmp: TBGRABitmap; x, y, x2, y2: Single;
  const AColor: TBGRAPixel; AMemo: TObject);
const
  cPrec = 16;  { BGRAFillInfo.AntialiasPrecision }
  cShift = 4;  { AntialiasPrecisionShift }
var
  brush: TUniversalBrush;
  ctx: TUniBrushContext;
  fx1, fy1, fx2, fy2, temp, x1, xr, cy: Single;
  minx, miny, maxx, maxy, yb, yc, k, ix1, ix2, densMinX, densMaxX, xb, drawCount, j: Integer;
  bounds, clip: TRect;
  tempDensity: UInt32or64;
  dens: array of Word;
  inA, inB: Boolean;
  pDest: PByte;
  d0, dEnd, dMid: Integer;
  memo: TTyRectFillMemo;
  segDone: Boolean;
  segN, q, cnt: Integer;
  segX, segCount: array[0..2] of Integer;
  segAlpha: array[0..2] of Word;
  { the last pixel value each segment met and what it became: down a bar's
    column the same value comes back row after row }
  segIn, segOut: array[0..2] of Cardinal;
  segHas: array[0..2] of Boolean;
  pl: PLongWord;
  v: Cardinal;

  { the brush on one pixel, through the memo }
  procedure PutOne(P: PLongWord; AAlpha: Word; AX, AY: Integer);
  var
    key: UInt64;
    h: Cardinal;
  begin
    key := UInt64(P^) or (UInt64(AAlpha) shl 32) or (UInt64(1) shl 48);
    h := (P^ xor (P^ shr 15) xor (Cardinal(AAlpha) * 2654435761)) and (cRectMemoSize - 1);
    if memo.Keys[h] = key then
    begin
      P^ := memo.Res[h];
      Exit;
    end;
    brush.MoveTo(@ctx, P, AX, AY);
    brush.PutNextPixels(@ctx, AAlpha, 1);
    memo.Keys[h] := key;
    memo.Res[h] := P^;
  end;

begin
  ABmp.SolidBrush(brush, AColor, ABmp.AntialiasingDrawMode);
  if brush.DoesNothing then Exit;
  { the memo for this colour and mode; a solid brush in the bitmap's own
    pixel format only }
  memo := nil;
  if (AMemo is TTyRectFillMemo) and (ABmp.Colorspace = TBGRAPixelColorspace) then
  begin
    memo := TTyRectFillMemo(AMemo);
    if not memo.Ready or (Cardinal(memo.Color) <> Cardinal(AColor))
      or (memo.Mode <> ABmp.AntialiasingDrawMode) then
    begin
      FillChar(memo.Keys, SizeOf(memo.Keys), 0);
      memo.Color := AColor;
      memo.Mode := ABmp.AntialiasingDrawMode;
      memo.Ready := True;
    end;
  end;
  segDone := False;
  segN := 0;
  segHas[0] := False;
  segHas[1] := False;
  segHas[2] := False;
  { TFillRectangleInfo.Create }
  if y > y2 then
  begin
    temp := y;
    y := y2;
    y2 := temp;
  end;
  if x > x2 then
  begin
    temp := x;
    x := x2;
    x2 := temp;
  end;
  fx1 := x + 0.5;
  fy1 := y + 0.5;
  fx2 := x2 + 0.5;
  fy2 := y2 + 0.5;
  { BGRAShapeComputeMinMax }
  bounds := Rect(Floor(fx1), Floor(fy1), Floor(fx2) + 1, Floor(fy2) + 1);
  if (bounds.Right <= bounds.Left) or (bounds.Bottom <= bounds.Top) then Exit;
  clip := ABmp.ClipRect;
  miny := bounds.Top;
  maxy := bounds.Bottom - 1;
  minx := bounds.Left;
  maxx := bounds.Right - 1;
  if minx < clip.Left then minx := clip.Left;
  if maxx < clip.Left then Exit;
  if maxx > clip.Right - 1 then maxx := clip.Right - 1;
  if minx > clip.Right - 1 then Exit;
  if miny < clip.Top then miny := clip.Top;
  if maxy < clip.Top then Exit;
  if maxy > clip.Bottom - 1 then maxy := clip.Bottom - 1;
  if miny > clip.Bottom - 1 then Exit;
  ABmp.LoadFromBitmapIfNeeded;
  dens := nil;
  for yb := miny to maxy do
  begin
    cy := yb + 1/256;
    inA := (cy >= fy1) and (cy <= fy2);
    cy := yb + 255/256;
    inB := (cy >= fy1) and (cy <= fy2);
    if inA = inB then
    begin
      { the optimised row: nothing, or straight from x1 .. x2 }
      if not inA then Continue;
      { [R2-L] THROUGH THE MEMO: every such row makes the same calls, so
        they are worked out once -- (first pixel, count, coverage) at most
        three times -- and each pixel goes through the memo }
      if memo <> nil then
      begin
        if not segDone then
        begin
          segDone := True;
          segN := 0;
          x1 := (fx1 + fx1) * 0.5;
          xr := (fx2 + fx2) * 0.5;
          if x1 < minx then x1 := minx;
          ix1 := Floor(x1);
          if xr >= maxx + 1 then
          begin
            xr := maxx + 1;
            ix2 := maxx;
          end
          else
            ix2 := Floor(xr);
          if ix2 > maxx then ix2 := maxx;
          if ix1 <= ix2 then
          begin
            if ix1 = ix2 then
            begin
              tempDensity := Round((xr - x1) * 65535);
              segX[0] := ix1; segCount[0] := 1; segAlpha[0] := tempDensity;
              segN := 1;
            end
            else
            begin
              tempDensity := Round((ix1 + 1 - x1) * 65535);
              segX[0] := ix1; segCount[0] := 1; segAlpha[0] := tempDensity;
              segN := 1;
              Inc(ix1);
              tempDensity := Round((xr - ix2) * 65535);
              if tempDensity < 65535 then
              begin
                Dec(ix2);
                if ix2 >= ix1 then
                begin
                  segX[segN] := ix1; segCount[segN] := ix2 - ix1 + 1; segAlpha[segN] := 65535;
                  Inc(segN);
                end;
                segX[segN] := ix2 + 1; segCount[segN] := 1; segAlpha[segN] := tempDensity;
                Inc(segN);
              end
              else
              begin
                segX[segN] := ix1; segCount[segN] := ix2 - ix1 + 1; segAlpha[segN] := 65535;
                Inc(segN);
              end;
            end;
          end;
        end;
        for q := 0 to segN - 1 do
        begin
          { the brush leaves a pixel this faint as it is }
          if segAlpha[q] <= $80 then Continue;
          pl := PLongWord(ABmp.GetPixelAddress(segX[q], yb));
          for cnt := 0 to segCount[q] - 1 do
          begin
            v := pl^;
            if segHas[q] and (v = segIn[q]) then
              pl^ := segOut[q]
            else
            begin
              PutOne(pl, segAlpha[q], segX[q] + cnt, yb);
              segIn[q] := v;
              segOut[q] := pl^;
              segHas[q] := True;
            end;
            Inc(pl);
          end;
        end;
        Continue;
      end;
      x1 := (fx1 + fx1) * 0.5;
      xr := (fx2 + fx2) * 0.5;
      if x1 < minx then x1 := minx;
      ix1 := Floor(x1);
      if xr >= maxx + 1 then
      begin
        xr := maxx + 1;
        ix2 := maxx;
      end
      else
        ix2 := Floor(xr);
      if ix2 > maxx then ix2 := maxx;
      if ix1 > ix2 then Continue;
      pDest := ABmp.GetPixelAddress(ix1, yb);
      brush.MoveTo(@ctx, pDest, ix1, yb);
      if ix1 = ix2 then
      begin
        tempDensity := Round((xr - x1) * 65535);
        brush.PutNextPixels(@ctx, tempDensity, 1);
      end
      else
      begin
        tempDensity := Round((ix1 + 1 - x1) * 65535);
        brush.PutNextPixels(@ctx, tempDensity, 1);
        Inc(ix1);
        tempDensity := Round((xr - ix2) * 65535);
        if tempDensity < 65535 then
        begin
          Dec(ix2);
          if ix2 >= ix1 then brush.PutNextPixels(@ctx, 65535, ix2 - ix1 + 1);
          brush.PutNextPixels(@ctx, tempDensity, 1);
        end
        else
          brush.PutNextPixels(@ctx, 65535, ix2 - ix1 + 1);
      end;
      Continue;
    end;
    { the sixteen sub-scans: how many meet the rect }
    k := 0;
    for yc := 0 to cPrec - 1 do
    begin
      cy := yb + (yc * 2 + 1) / (cPrec * 2);
      if (cy >= fy1) and (cy <= fy2) then Inc(k);
    end;
    if k = 0 then Continue;
    { one sub-scan's densities (density256.inc, INCLUDE_FILLDENSITY) }
    x1 := fx1;
    xr := fx2;
    if not ((x1 <> xr) and (x1 < maxx + 1) and (xr >= minx)) then Continue;
    if x1 < minx then x1 := minx;
    if xr >= maxx + 1 then xr := maxx + 1;
    ix1 := Floor(x1);
    ix2 := Floor(xr);
    densMinX := ix1;
    densMaxX := ix2;
    if Length(dens) < maxx - minx + 2 then SetLength(dens, maxx - minx + 2);
    FillChar(dens[0], (maxx - minx + 2) * SizeOf(Word), 0);
    if ix1 = ix2 then
    begin
      d0 := Round((xr - ix2) * 256) - Round((x1 - ix1) * 256);
      dens[ix1 - minx] := Word(dens[ix1 - minx] + d0 * k);
    end
    else
    begin
      d0 := 256 - Round((x1 - ix1) * 256);
      dens[ix1 - minx] := Word(dens[ix1 - minx] + d0 * k);
      if ix2 <= maxx then
      begin
        dEnd := Round((xr - ix2) * 256);
        dens[ix2 - minx] := Word(dens[ix2 - minx] + dEnd * k);
      end;
    end;
    if ix2 > ix1 + 1 then
    begin
      dMid := 256 * k;
      for j := ix1 + 1 - minx to ix2 - 1 - minx do
        dens[j] := Word(dens[j] + dMid);
    end;
    { INCLUDE_RENDERDENSITY with PARAM_ANTIALIASINGFACTOR }
    if densMinX < minx then densMinX := minx;
    if densMaxX > maxx then densMaxX := maxx;
    if densMinX > densMaxX then Continue;
    xb := densMinX;
    j := densMinX - minx;
    pDest := ABmp.GetPixelAddress(densMinX, yb);
    brush.MoveTo(@ctx, pDest, xb, yb);
    while xb <= densMaxX do
    begin
      tempDensity := dens[j];
      Inc(j);
      Inc(xb);
      drawCount := 1;
      if tempDensity >= 256 shl cShift then
      begin
        while (xb <= densMaxX) and (dens[j] >= 256 shl cShift) do
        begin
          Inc(xb);
          Inc(j);
          Inc(drawCount);
        end;
        brush.PutNextPixels(@ctx, 65535, drawCount);
      end
      else
      begin
        while (xb <= densMaxX) and (dens[j] = tempDensity) do
        begin
          Inc(xb);
          Inc(j);
          Inc(drawCount);
        end;
        if tempDensity = 0 then
          brush.PutNextPixels(@ctx, 0, drawCount)
        else
        begin
          Dec(tempDensity);
          brush.PutNextPixels(@ctx, (tempDensity shl (8 - cShift))
            + (tempDensity shr (2 * cShift)), drawCount);
        end;
      end;
    end;
  end;
  ABmp.InvalidateBitmap;
end;

{ a lines row as layer points: its own, or its quadratic in 16 steps;
  AScl the layer's pixels per device px }
function LinesRowPoints(const AG: TTyLargeGeom; ARow: Integer;
  AOX, AOY, AScl: Double): ArrayOfTPointF;
var first, cnt, k: Integer; cx, cy, t, u: Double;
begin
  Result := nil;
  if not LinesRow(AG, ARow, first, cnt) then Exit;
  if LinesCP(AG, first, cx, cy) then
  begin
    SetLength(Result, 17);
    for k := 0 to 16 do
    begin
      t := k / 16;
      u := 1 - t;
      Result[k] := PointF((u * u * AG.Pts[first] + 2 * u * t * cx + t * t * AG.Pts[first + 2]) * AScl - AOX,
        (u * u * AG.Pts[first + 1] + 2 * u * t * cy + t * t * AG.Pts[first + 3]) * AScl - AOY);
    end;
    Exit;
  end;
  SetLength(Result, cnt);
  for k := 0 to cnt - 1 do
    Result[k] := PointF(AG.Pts[first + k * 2] * AScl - AOX, AG.Pts[first + k * 2 + 1] * AScl - AOY);
end;

procedure TyFastBatchPaintLargeOnLayer(P: TTyPainter; const AElement: TTyChartElement;
  AStroke: Boolean);
var
  g: TTyLargeGeom;
  spec: TTySymbolSpec;
  bmp, layer: TBGRABitmap;
  n, i, j, op: Integer;
  x0, y0, x1, y1, bx0, by0, bx1, by1, ox, oy, w, h, r, pen, reach, s: Double;
  any: Boolean;
  area: TRect;
  c: TBGRAPixel;
  sub: TTyChartShape;
  pts: ArrayOfTPointF;
  memo: TObject;

  { a row's polygon with BGRA's generator pinned (TyPinBgraRandom) }
  procedure PinnedPoly(AKind: Integer);
  var
    saved: Cardinal;
  begin
    saved := TyPinBgraRandom;
    try
      case AKind of
        0: layer.DrawPolyLineAntialias(pts, c, pen);
        1: layer.DrawPolygonAntialias(pts, c, pen);
      else
        layer.FillPolyAntialias(pts, c);
      end;
    finally
      TyUnpinBgraRandom(saved);
    end;
  end;

begin
  g := AElement.Shape.Large;
  spec := LargeSymbolSpec(g);
  bmp := P.Bitmap;
  n := LargeRowCount(g);
  { ON THE LAYER: its pixels are the device scale times device px (#83) --
    every coordinate, size and pen below is in them }
  s := P.DeviceScale;
  if AStroke then pen := AElement.Style.StrokeWidthLogical * P.PPI / 96 * s
  else pen := 0;
  reach := 2 + pen / 2;
  { the extent actually drawn, cut to the bitmap's clip and the element's }
  any := False;
  bx0 := 0; by0 := 0; bx1 := 0; by1 := 0;
  for i := 0 to n - 1 do
  begin
    if not LargeRowBox(g, i, x0, y0, x1, y1) then Continue;
    x0 := x0 * s; y0 := y0 * s; x1 := x1 * s; y1 := y1 * s;
    if not any then
    begin
      bx0 := x0; by0 := y0; bx1 := x1; by1 := y1;
      any := True;
    end
    else
    begin
      if x0 < bx0 then bx0 := x0;
      if y0 < by0 then by0 := y0;
      if x1 > bx1 then bx1 := x1;
      if y1 > by1 then by1 := y1;
    end;
  end;
  if not any then Exit;
  area := bmp.ClipRect;
  if AElement.HasClip then
    area := Rect(Max(area.Left, Floor(AElement.ClipRect.Left * s)),
      Max(area.Top, Floor(AElement.ClipRect.Top * s)),
      Min(area.Right, Ceil(AElement.ClipRect.Right * s)),
      Min(area.Bottom, Ceil(AElement.ClipRect.Bottom * s)));
  { the antialiased edge and half the pen; far off the bitmap is no matter }
  if bx0 - reach > area.Left then area.Left := Floor(bx0 - reach);
  if by0 - reach > area.Top then area.Top := Floor(by0 - reach);
  if bx1 + reach < area.Right then area.Right := Ceil(bx1 + reach);
  if by1 + reach < area.Bottom then area.Bottom := Ceil(by1 + reach);
  if (area.Right <= area.Left) or (area.Bottom <= area.Top) then Exit;
  if AStroke then c := TyColorToBGRA(TTyColor(AElement.Style.StrokeColor))
  else c := TyColorToBGRA(TTyColor(AElement.Style.FillColor));
  op := Round(Max(Double(0.0), Min(Double(1.0), AElement.Style.Alpha)) * c.alpha);
  if op <= 0 then Exit;
  c.alpha := 255;
  { pixel-centred primitives: the canvas' (0, 0) is a pixel's corner }
  ox := area.Left + 0.5;
  oy := area.Top + 0.5;
  layer := TBGRABitmap.Create(area.Right - area.Left, area.Bottom - area.Top,
    BGRAPixelTransparent);
  { what the brush made of a pixel, for every rect of this one colour }
  memo := TyRectFillMemoNew;
  try
    layer.LineCap := pecFlat;
    for i := 0 to n - 1 do
    begin
      if not LargeRowBox(g, i, x0, y0, x1, y1) then Continue;
      x0 := x0 * s; y0 := y0 * s; x1 := x1 * s; y1 := y1 * s;
      if (x1 < area.Left - reach) or (x0 > area.Right + reach)
        or (y1 < area.Top - reach) or (y0 > area.Bottom + reach) then Continue;
      if g.Kind = lgkCandle then
      begin
        if AStroke then
          layer.DrawLineAntialias(x0 - ox, g.Pts[i * 4 + 2] * s - oy, x0 - ox,
            g.Pts[i * 4 + 3] * s - oy, c, pen, False);
        Continue;
      end;
      { a lines row: its polyline, a curve sampled [Batch 121] }
      if g.Kind = lgkLines then
      begin
        if AStroke then
        begin
          pts := LinesRowPoints(g, i, ox, oy, s);
          if Length(pts) >= 2 then PinnedPoly(0);
        end;
        Continue;
      end;
      if (g.Kind = lgkBar) or g.Boost or (TTySymbolKind(g.SymKind) = tsyRect) then
      begin
        if AStroke then layer.RectangleAntialias(x0 - ox, y0 - oy, x1 - ox, y1 - oy, c, pen)
        else TyFillRectAntialiasExact(layer, x0 - ox, y0 - oy, x1 - ox, y1 - oy, c, memo);
        Continue;
      end;
      w := g.SymW * s;
      h := g.SymH * s;
      case TTySymbolKind(g.SymKind) of
        tsyNone, tsyImage: ;
        tsyCircle:
          begin
            r := Min(w, h) / 2;
            if AStroke then
              layer.EllipseAntialias((x0 + x1) / 2 - ox, (y0 + y1) / 2 - oy, r, r, c, pen)
            else
              layer.FillEllipseAntialias((x0 + x1) / 2 - ox, (y0 + y1) / 2 - oy, r, r, c);
          end;
        tsySquare:
          begin
            r := Min(w, h);
            if AStroke then
              layer.RectangleAntialias(x0 - ox, y0 - oy, x0 + r - ox, y0 + r - oy, c, pen)
            else
              TyFillRectAntialiasExact(layer, x0 - ox, y0 - oy, x0 + r - ox, y0 + r - oy, c, memo);
          end;
        tsyRoundRect:
          begin
            r := Min(w, h) / 4;
            if AStroke then
              layer.RoundRectAntialias(x0 - ox, y0 - oy, x1 - ox, y1 - oy, r, r, c, pen)
            else
              layer.FillRoundRectAntialias(x0 - ox, y0 - oy, x1 - ox, y1 - oy, r, r, c);
          end;
      else
        begin
          { the symbol built in its device-px box, then onto the layer }
          sub := TyBuildSymbolInBox(spec, TyRectF(x0 / s, y0 / s, x1 / s, y1 / s));
          if (sub.Kind in [cskPolygon, cskPolyline]) and (Length(sub.Points) >= 2) then
          begin
            SetLength(pts, Length(sub.Points));
            for j := 0 to High(sub.Points) do
              pts[j] := PointF(sub.Points[j].X * s - ox, sub.Points[j].Y * s - oy);
            if AStroke then
            begin
              if sub.Kind = cskPolyline then PinnedPoly(0)
              else PinnedPoly(1);
            end
            else if sub.Kind = cskPolygon then
              PinnedPoly(2);
          end;
        end;
      end;
    end;
    bmp.PutImage(area.Left, area.Top, layer, dmLinearBlend, op);
  finally
    memo.Free;
    layer.Free;
  end;
end;

end.
