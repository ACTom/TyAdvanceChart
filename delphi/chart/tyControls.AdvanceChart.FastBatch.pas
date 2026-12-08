unit tyControls.AdvanceChart.FastBatch;

{ THE LARGE-BATCH FAST PATH, Delphi's side. A large batch of flat colours (a series in large mode, one
  element of kind cskLarge) is drawn row by row, every row opaque, on a layer the size of what it reaches,
  and the layer is laid on the painter's bitmap once with the element's alpha (dmLinearBlend) -- as the
  Lazarus side of this unit (same name, source/lazarus/) does with BGRABitmap's own primitives. Render asks
  TyFastBatchAvailable before it takes this path (and its tiles, PaintLargeInTiles), and draws the batch
  through the painter's ordinary path otherwise: one path holding every row, which the antialiased filler
  crosses row by row (50,000 bars: two minutes a frame).

  WHAT EACH ROW IS DRAWN WITH, against the Lazarus side:
  - a bar, a square, a rect symbol, a boost square: TyFillRectAntialiasExact, ported byte for byte with
    its memo: BGRA's FillRectAntialias row by row (TFillRectangleInfo through FillShapeAntialias) laid with
    BGRA's solid brush in dmDrawWithTransparency (BGRASolidBrushDrawPixels: bgrablend.pas 197-227);
  - a circle filled: BGRA's FillEllipseAntialias, ported: TFillEllipseInfo (bgrafillinfo.pas 1425-1484)
    through FillShapeAntialias' curved branch (bgrapolygon.pas: every row's sixteen sub-scans, density256.inc's
    INCLUDE_FILLDENSITY and INCLUDE_RENDERDENSITY with the antialiasing factor) and the solid brush;
  - a circle stroked: BGRA's EllipseAntialias (bgradefaultbitmap.pas 2704-2737): a filled ellipse of the
    radius plus half the pen when the radius is no more than half the pen, otherwise TFillBorderEllipseInfo
    (1486-1537) through the same branch -- where BGRA hands that ring to its multishape filler, which
    blends its own way: an approximation;
  - a rect or a square stroked, a round rect, any other symbol, a line, a polyline, a candle's line:
    through the painter's raster (tyControls.Raster) on the layer -- a path filled by the non-zero rule or
    stroked with a butt cap and a bevel join (a TBGRABitmap's pen: TBGRAPenStroker's default join, the
    Lazarus side sets only the cap) -- where Lazarus calls
    RectangleAntialias, RoundRectAntialias, FillRoundRectAntialias, DrawPolyLineAntialias,
    DrawPolygonAntialias, FillPolyAntialias and DrawLineAntialias: the same shapes through the canvas'
    filler and pen (ports of BGRA's too), an approximation.
  The approximations are judged by plan decision 12 on the paint program's large scenes
  (delphi/tests/tyadvchart_paint.large.inc). BGRA's primitives take pixel-centred coordinates (0, 0 is a
  pixel's centre), the raster the canvas' (0, 0 is a pixel's corner): half a pixel apart.

  The arithmetic follows BGRA's types (Single coordinates, single-precision steps written out, Word
  densities) as the painter's filler does. Translated from BGRABitmap 11.6.6 (LGPL-3.0 with the linking
  exception, kept by this translation; see THIRD-PARTY-NOTICES.md). }

{$EXCESSPRECISION OFF}
{$POINTERMATH ON}

interface

uses
  System.SysUtils, System.Classes, System.Types, System.Math,
  tyControls.Types, tyControls.AdvanceChart.Types, tyControls.AdvanceChart.Shape,
  tyControls.AdvanceChart.Paint, tyControls.Bitmap, tyControls.Painter;

{ whether the fast path is there: True }
function TyFastBatchAvailable: Boolean;

{ A LARGE BATCH OF FLAT COLOURS ON A LAYER: AElement's fill (AStroke False) or its pen, every row of it
  drawn opaque on a layer and the layer laid on P's bitmap once with the element's alpha
  (AdvanceChart.Render's PaintLargeOnLayer, which counts it). For a cskLarge element with neither a ramp
  nor a pattern nor a dash, no shadow and no blend mode, under no transform but the device scale's. }
procedure TyFastBatchPaintLargeOnLayer(P: TTyPainter; const AElement: TTyChartElement;
  AStroke: Boolean);

implementation

uses tyControls.Raster, tyControls.AdvanceChart.Large, tyControls.AdvanceChart.Symbol,
  { the rows of a large batch (LargeRowBox and the like) }
  tyControls.AdvanceChart.Render;

function TyFastBatchAvailable: Boolean;
begin
  Result := True;
end;

type
  { BGRA's solid brush in dmDrawWithTransparency (BGRASolidBrushDrawPixels): a coverage of $80 or less
    leaves a pixel; otherwise the colour's expanded value blended in at FastRoundDiv257(alpha * coverage
    shr 16), or the colour itself at 255 }
  TSolidBrush = record
    C: TTyPixel;
    E: TTyExpandedPixel;
    procedure Init(const AColor: TTyPixel);
    procedure Put(ADest: PTyPixel; AAlpha: Cardinal; ACount: Integer);
  end;

procedure TSolidBrush.Init(const AColor: TTyPixel);
begin
  C := AColor;
  E := TyGammaExpansion(AColor);
end;

procedure TSolidBrush.Put(ADest: PTyPixel; AAlpha: Cardinal; ACount: Integer);
var
  b: Byte;
begin
  if AAlpha <= $80 then Exit;
  b := TyFastRoundDiv257((Cardinal(E.alpha) * AAlpha) shr 16);
  if b = 255 then
    while ACount > 0 do
    begin
      ADest^ := C;
      Inc(ADest);
      Dec(ACount);
    end
  else
    while ACount > 0 do
    begin
      TyDrawExpandedPixel(ADest, E, b);
      Inc(ADest);
      Dec(ACount);
    end;
end;

{ WHAT BGRA DOES WITH A RECTANGLE (BGRAPolygon.FillShapeAntialias over a TFillRectangleInfo, fmAlternate),
  row by row, and nothing else: the Lazarus side's TyFillRectAntialiasExact, line for line (see it for the
  rows it follows). The shape is the rect ordered and moved half a pixel (pixel-centred); its rows and
  columns those of floor(x1) .. floor(x2) and floor(y1) .. floor(y2), cut to the clip. A row both of whose
  probes (yb + 1/256, yb + 255/256) meet the rect is drawn straight from x1 .. x2; a row only one meets is
  its sixteen sub-scans' densities.

  A SOLID BRUSH'S PIXEL is a function of the pixel it lands on and the coverage alone: the memo keeps, per
  colour, the last pixels and coverages met and what the brush made of them. }
const
  cRectMemoSize = 4096;

type
  TRectFillMemo = class
    Color: Cardinal;
    Ready: Boolean;
    Keys: array[0..cRectMemoSize - 1] of UInt64;
    Res: array[0..cRectMemoSize - 1] of Cardinal;
  end;

procedure FillRectAntialiasExact(ABmp: TTyBitmap; x, y, x2, y2: Single; const AColor: TTyPixel;
  AMemo: TRectFillMemo);
const
  cPrec = 16;   { BGRAFillInfo.AntialiasPrecision }
  cShift = 4;   { AntialiasPrecisionShift }
  CHalf: Single = 0.5;
  CFull: Single = 65535;
  C256: Single = 256;
var
  brush: TSolidBrush;
  fx1, fy1, fx2, fy2, temp, x1, xr, cy, t: Single;
  minx, miny, maxx, maxy, yb, yc, k, ix1, ix2, densMinX, densMaxX, xb, drawCount, j: Integer;
  bounds, clip: TRect;
  tempDensity: Cardinal;
  dens: array of Word;
  inA, inB: Boolean;
  pDest: PTyPixel;
  d0, dEnd, dMid: Integer;
  memo: TRectFillMemo;
  segDone: Boolean;
  segN, q, cnt: Integer;
  segX, segCount: array[0..2] of Integer;
  segAlpha: array[0..2] of Word;
  segIn, segOut: array[0..2] of Cardinal;
  segHas: array[0..2] of Boolean;
  pl: PCardinal;
  v: Cardinal;

  { the brush on one pixel, through the memo }
  procedure PutOne(APx: PCardinal; AAlpha: Word);
  var
    key: UInt64;
    h: Cardinal;
  begin
    key := UInt64(APx^) or (UInt64(AAlpha) shl 32) or (UInt64(1) shl 48);
    { in 64 bits, as FPC computes it (2654435761 is an Int64 there): no overflow under $Q+, and the low
      bits the mask keeps are the same }
    h := Cardinal((UInt64(APx^) xor (UInt64(APx^) shr 15) xor (UInt64(AAlpha) * 2654435761))
      and (cRectMemoSize - 1));
    if memo.Keys[h] = key then
    begin
      APx^ := memo.Res[h];
      Exit;
    end;
    brush.Put(PTyPixel(APx), AAlpha, 1);
    memo.Keys[h] := key;
    memo.Res[h] := APx^;
  end;

begin
  brush.Init(AColor);
  if AColor.alpha = 0 then Exit;
  memo := AMemo;
  if memo <> nil then
    if not memo.Ready or (memo.Color <> PCardinal(@AColor)^) then
    begin
      FillChar(memo.Keys, SizeOf(memo.Keys), 0);
      memo.Color := PCardinal(@AColor)^;
      memo.Ready := True;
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
  fx1 := x + CHalf;
  fy1 := y + CHalf;
  fx2 := x2 + CHalf;
  fy2 := y2 + CHalf;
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
  dens := nil;
  for yb := miny to maxy do
  begin
    cy := yb + 1 / 256;
    inA := (cy >= fy1) and (cy <= fy2);
    cy := yb + 255 / 256;
    inB := (cy >= fy1) and (cy <= fy2);
    if inA = inB then
    begin
      { the optimised row: nothing, or straight from x1 .. x2 }
      if not inA then Continue;
      { through the memo: every such row makes the same calls, so they are worked out once -- (first
        pixel, count, coverage) at most three times -- and each pixel goes through the memo }
      if memo <> nil then
      begin
        if not segDone then
        begin
          segDone := True;
          segN := 0;
          t := fx1 + fx1;
          x1 := t * CHalf;
          t := fx2 + fx2;
          xr := t * CHalf;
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
              t := xr - x1;
              t := t * CFull;
              tempDensity := Round(t);
              segX[0] := ix1; segCount[0] := 1; segAlpha[0] := tempDensity;
              segN := 1;
            end
            else
            begin
              t := ix1 + 1 - x1;
              t := t * CFull;
              tempDensity := Round(t);
              segX[0] := ix1; segCount[0] := 1; segAlpha[0] := tempDensity;
              segN := 1;
              Inc(ix1);
              t := xr - ix2;
              t := t * CFull;
              tempDensity := Round(t);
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
          pl := PCardinal(ABmp.ScanLine[yb] + segX[q]);
          for cnt := 0 to segCount[q] - 1 do
          begin
            v := pl^;
            if segHas[q] and (v = segIn[q]) then
              pl^ := segOut[q]
            else
            begin
              PutOne(pl, segAlpha[q]);
              segIn[q] := v;
              segOut[q] := pl^;
              segHas[q] := True;
            end;
            Inc(pl);
          end;
        end;
        Continue;
      end;
      t := fx1 + fx1;
      x1 := t * CHalf;
      t := fx2 + fx2;
      xr := t * CHalf;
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
      pDest := ABmp.ScanLine[yb] + ix1;
      if ix1 = ix2 then
      begin
        t := xr - x1;
        t := t * CFull;
        brush.Put(pDest, Round(t), 1);
      end
      else
      begin
        t := ix1 + 1 - x1;
        t := t * CFull;
        brush.Put(pDest, Round(t), 1);
        Inc(pDest);
        Inc(ix1);
        t := xr - ix2;
        t := t * CFull;
        tempDensity := Round(t);
        if tempDensity < 65535 then
        begin
          Dec(ix2);
          if ix2 >= ix1 then
          begin
            brush.Put(pDest, 65535, ix2 - ix1 + 1);
            Inc(pDest, ix2 - ix1 + 1);
          end;
          brush.Put(pDest, tempDensity, 1);
        end
        else
          brush.Put(pDest, 65535, ix2 - ix1 + 1);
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
      t := xr - ix2;
      t := t * C256;
      d0 := Round(t);
      t := x1 - ix1;
      t := t * C256;
      d0 := d0 - Round(t);
      dens[ix1 - minx] := Word(dens[ix1 - minx] + d0 * k);
    end
    else
    begin
      t := x1 - ix1;
      t := t * C256;
      d0 := 256 - Round(t);
      dens[ix1 - minx] := Word(dens[ix1 - minx] + d0 * k);
      if ix2 <= maxx then
      begin
        t := xr - ix2;
        t := t * C256;
        dEnd := Round(t);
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
    pDest := ABmp.ScanLine[yb] + densMinX;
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
        brush.Put(pDest, 65535, drawCount);
      end
      else
      begin
        while (xb <= densMaxX) and (dens[j] = tempDensity) do
        begin
          Inc(xb);
          Inc(j);
          Inc(drawCount);
        end;
        if tempDensity <> 0 then
        begin
          Dec(tempDensity);
          brush.Put(pDest, (tempDensity shl (8 - cShift)) + (tempDensity shr (2 * cShift)), drawCount);
        end;
      end;
      Inc(pDest, drawCount);
    end;
  end;
end;

{ AN ELLIPSE AS BGRA FILLS IT (TFillEllipseInfo: the centre moved half a pixel, the radii made positive),
  and a ring as TFillBorderEllipseInfo (the outer ellipse, and the inner one when both radii exceed half
  the pen) }
type
  TEllipseInfo = record
    FX, FY, FRX, FRY: Single;
  end;

function EllipseInfo(AX, AY, ARX, ARY: Single): TEllipseInfo;
const
  CHalf: Single = 0.5;
begin
  Result.FX := AX + CHalf;
  Result.FY := AY + CHalf;
  Result.FRX := Abs(ARX);
  Result.FRY := Abs(ARY);
end;

{ TFillEllipseInfo.ComputeIntersection: the two x at ACurY, appended }
procedure EllipseInters(const E: TEllipseInfo; ACurY: Single; var AX: array of Single; var AN: Integer);
var
  d, t: Single;
begin
  if (E.FRY <= 0) or (E.FRX <= 0) then Exit;
  t := ACurY - E.FY;
  t := t / E.FRY;
  d := t * t;
  if d < 1 then
  begin
    t := 1 - d;
    t := Sqrt(t);
    t := t * E.FRX;
    AX[AN] := E.FX - t;
    AX[AN + 1] := E.FX + t;
    Inc(AN, 2);
  end;
end;

{ FillShapeAntialias over a curved shape -- the outer ellipse, less the inner one when AHasInner -- by the
  even-odd rule, laid with ABrush: every row's sixteen sub-scans, the intersections sorted, their spans'
  densities (INCLUDE_FILLDENSITY) rendered with the antialiasing factor (INCLUDE_RENDERDENSITY) }
procedure FillEllipses(ABmp: TTyBitmap; const ABrush: TSolidBrush; const AOuter, AInner: TEllipseInfo;
  AHasInner: Boolean);
const
  cPrec = 16;
  cShift = 4;
  C256: Single = 256;
var
  t, x1, x2, cury, fminx, fmaxx1: Single;
  inter: array[0..3] of Single;
  n, i, j, yb, yc, ix1, ix2, minx, miny, maxx, maxy, densMinX, densMaxX, xb, drawCount, k: Integer;
  bounds, clip: TRect;
  density: array of Integer;
  d: Cardinal;
  pDest: PTyPixel;
begin
  if (AOuter.FRX = 0) or (AOuter.FRY = 0) then Exit;
  { TFillEllipseInfo.GetBounds, BGRAShapeComputeMinMax }
  t := AOuter.FX - AOuter.FRX;
  bounds.Left := Floor(t);
  t := AOuter.FY - AOuter.FRY;
  bounds.Top := Floor(t);
  t := AOuter.FX + AOuter.FRX;
  bounds.Right := Ceil(t);
  t := AOuter.FY + AOuter.FRY;
  bounds.Bottom := Ceil(t);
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
  SetLength(density, maxx - minx + 2);
  fminx := minx;
  fmaxx1 := maxx + 1;
  for yb := miny to maxy do
  begin
    FillChar(density[0], (maxx - minx + 1) * SizeOf(Integer), 0);
    densMinX := maxx + 1;
    densMaxX := minx - 1;
    for yc := 0 to cPrec - 1 do
    begin
      cury := yb + (yc * 2 + 1) / (cPrec * 2);
      n := 0;
      EllipseInters(AOuter, cury, inter, n);
      if AHasInner then EllipseInters(AInner, cury, inter, n);
      { SortIntersection: fewer than ten, the insertion sort }
      for i := 1 to n - 1 do
      begin
        t := inter[i];
        j := i;
        while (j > 0) and (t < inter[j - 1]) do
        begin
          inter[j] := inter[j - 1];
          Dec(j);
        end;
        inter[j] := t;
      end;
      for i := 0 to n div 2 - 1 do
      begin
        x1 := inter[i + i];
        x2 := inter[i + i + 1];
        if (x1 <> x2) and (x1 < fmaxx1) and (x2 >= fminx) then
        begin
          if x1 < fminx then x1 := fminx;
          if x2 >= fmaxx1 then x2 := fmaxx1;
          ix1 := Floor(x1);
          ix2 := Floor(x2);
          if ix1 < densMinX then densMinX := ix1;
          if ix2 > densMaxX then densMaxX := ix2;
          if ix1 = ix2 then
          begin
            t := x2 - ix2;
            t := t * C256;
            k := Round(t);
            t := x1 - ix1;
            t := t * C256;
            Inc(density[ix1 - minx], k - Round(t));
          end
          else
          begin
            t := x1 - ix1;
            t := t * C256;
            Inc(density[ix1 - minx], 256 - Round(t));
            if ix2 <= maxx then
            begin
              t := x2 - ix2;
              t := t * C256;
              Inc(density[ix2 - minx], Round(t));
            end;
          end;
          for k := ix1 + 1 to ix2 - 1 do
            Inc(density[k - minx], 256);
        end;
      end;
    end;
    { INCLUDE_RENDERDENSITY with PARAM_ANTIALIASINGFACTOR }
    if densMinX > densMaxX then Continue;
    if densMinX < minx then densMinX := minx;
    if densMaxX > maxx then densMaxX := maxx;
    xb := densMinX;
    pDest := ABmp.ScanLine[yb] + densMinX;
    while xb <= densMaxX do
    begin
      d := Cardinal(density[xb - minx]);
      drawCount := 1;
      Inc(xb);
      if d >= 256 shl cShift then
      begin
        while (xb <= densMaxX) and (Cardinal(density[xb - minx]) >= 256 shl cShift) do
        begin
          Inc(xb);
          Inc(drawCount);
        end;
        ABrush.Put(pDest, 65535, drawCount);
      end
      else
      begin
        while (xb <= densMaxX) and (Cardinal(density[xb - minx]) = d) do
        begin
          Inc(xb);
          Inc(drawCount);
        end;
        if d <> 0 then
        begin
          Dec(d);
          ABrush.Put(pDest, (d shl (8 - cShift)) + (d shr (2 * cShift)), drawCount);
        end;
      end;
      Inc(pDest, drawCount);
    end;
  end;
end;

{ BGRA's FillEllipseAntialias (bgrapolygon.pas 1401-1410): nothing for a radius of nought }
procedure FillEllipseAntialias(ABmp: TTyBitmap; AX, AY, ARX, ARY: Single; const AColor: TTyPixel);
var
  brush: TSolidBrush;
  none: TEllipseInfo;
begin
  if (AColor.alpha = 0) or (ARX = 0) or (ARY = 0) then Exit;
  brush.Init(AColor);
  none := Default(TEllipseInfo);
  FillEllipses(ABmp, brush, EllipseInfo(AX, AY, ARX, ARY), none, False);
end;

{ BGRA's EllipseAntialias with a solid pen and no fill (bgradefaultbitmap.pas 2704-2737) }
procedure EllipseAntialias(ABmp: TTyBitmap; AX, AY, ARX, ARY, AW: Single; const AColor: TTyPixel);
const
  CHalf: Single = 0.5;
var
  brush: TSolidBrush;
  hw, t, u: Single;
  inner: TEllipseInfo;
  hasInner: Boolean;
begin
  if (AW = 0) or (AColor.alpha = 0) then Exit;
  ARX := Abs(ARX);
  ARY := Abs(ARY);
  hw := AW * CHalf;
  if (ARX <= hw) or (ARY <= hw) then
  begin
    t := ARX + hw;
    u := ARY + hw;
    FillEllipseAntialias(ABmp, AX, AY, t, u, AColor);
    Exit;
  end;
  { TFillBorderEllipseInfo.Create }
  brush.Init(AColor);
  hasInner := (ARX > hw) and (ARY > hw);
  inner := Default(TEllipseInfo);
  if hasInner then
  begin
    t := ARX - hw;
    u := ARY - hw;
    inner := EllipseInfo(AX, AY, t, u);
  end;
  t := ARX + hw;
  u := ARY + hw;
  FillEllipses(ABmp, brush, EllipseInfo(AX, AY, t, u), inner, hasInner);
end;

procedure TyFastBatchPaintLargeOnLayer(P: TTyPainter; const AElement: TTyChartElement;
  AStroke: Boolean);
var
  g: TTyLargeGeom;
  spec: TTySymbolSpec;
  bmp, layer: TTyBitmap;
  raster: TTyRaster;
  n, i, j, op, first, cnt: Integer;
  x0, y0, x1, y1, bx0, by0, bx1, by1, ox, oy, rox, roy, w, h, r, pen, reach, s, cx, cy, tt, u: Double;
  any: Boolean;
  area: TRect;
  c: TTyPixel;
  sub: TTyChartShape;
  memo: TRectFillMemo;

  { a lines row through the raster: its own points, or its quadratic in 16 steps (the Lazarus side's
    LinesRowPoints) }
  procedure LinesRowPath(ARow: Integer);
  var
    k: Integer;
    px, py: Double;
  begin
    if not LinesRow(g, ARow, first, cnt) then Exit;
    raster.BeginPath;
    if LinesCP(g, first, cx, cy) then
    begin
      for k := 0 to 16 do
      begin
        tt := k / 16;
        u := 1 - tt;
        px := (u * u * g.Pts[first] + 2 * u * tt * cx + tt * tt * g.Pts[first + 2]) * s - rox;
        py := (u * u * g.Pts[first + 1] + 2 * u * tt * cy + tt * tt * g.Pts[first + 3]) * s - roy;
        if k = 0 then raster.MoveTo(px, py) else raster.LineTo(px, py);
      end;
    end
    else
      for k := 0 to cnt - 1 do
      begin
        px := g.Pts[first + k * 2] * s - rox;
        py := g.Pts[first + k * 2 + 1] * s - roy;
        if k = 0 then raster.MoveTo(px, py) else raster.LineTo(px, py);
      end;
    if cnt >= 2 then raster.Stroke;
  end;

  { the row's box as a rect path through the raster }
  procedure RectPath(AL, AT, AR, AB: Double);
  begin
    raster.BeginPath;
    raster.Rect(AL - rox, AT - roy, AR - AL, AB - AT);
  end;

begin
  g := AElement.Shape.Large;
  spec := LargeSymbolSpec(g);
  bmp := P.Bitmap;
  n := LargeRowCount(g);
  { ON THE LAYER: its pixels are the device scale times device px -- every coordinate, size and pen
    below is in them }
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
  { pixel-centred primitives (BGRA's): (0, 0) is a pixel's centre; the raster's: its corner }
  ox := area.Left + 0.5;
  oy := area.Top + 0.5;
  rox := area.Left;
  roy := area.Top;
  layer := TTyBitmap.Create(area.Right - area.Left, area.Bottom - area.Top, TyPixelTransparent);
  { what the brush made of a pixel, for every rect of this one colour }
  memo := TRectFillMemo.Create;
  try
    raster := TTyRaster(layer.Canvas2D);
    raster.SetFillColor(c);
    raster.SetStrokeColor(c);
    raster.LineWidth := pen;
    { the Lazarus layer's pen: the flat cap it sets, and TBGRAPenStroker's default bevel join }
    raster.LineCap := rlcButt;
    raster.LineJoin := rljBevel;
    for i := 0 to n - 1 do
    begin
      if not LargeRowBox(g, i, x0, y0, x1, y1) then Continue;
      x0 := x0 * s; y0 := y0 * s; x1 := x1 * s; y1 := y1 * s;
      if (x1 < area.Left - reach) or (x0 > area.Right + reach)
        or (y1 < area.Top - reach) or (y0 > area.Bottom + reach) then Continue;
      if g.Kind = lgkCandle then
      begin
        if AStroke then
        begin
          raster.BeginPath;
          raster.MoveTo(x0 - rox, g.Pts[i * 4 + 2] * s - roy);
          raster.LineTo(x0 - rox, g.Pts[i * 4 + 3] * s - roy);
          raster.Stroke;
        end;
        Continue;
      end;
      { a lines row: its polyline, a curve sampled }
      if g.Kind = lgkLines then
      begin
        if AStroke then LinesRowPath(i);
        Continue;
      end;
      if (g.Kind = lgkBar) or g.Boost or (TTySymbolKind(g.SymKind) = tsyRect) then
      begin
        if AStroke then
        begin
          RectPath(x0, y0, x1, y1);
          raster.Stroke;
        end
        else
          FillRectAntialiasExact(layer, x0 - ox, y0 - oy, x1 - ox, y1 - oy, c, memo);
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
              EllipseAntialias(layer, (x0 + x1) / 2 - ox, (y0 + y1) / 2 - oy, r, r, pen, c)
            else
              FillEllipseAntialias(layer, (x0 + x1) / 2 - ox, (y0 + y1) / 2 - oy, r, r, c);
          end;
        tsySquare:
          begin
            r := Min(w, h);
            if AStroke then
            begin
              RectPath(x0, y0, x0 + r, y0 + r);
              raster.Stroke;
            end
            else
              FillRectAntialiasExact(layer, x0 - ox, y0 - oy, x0 + r - ox, y0 + r - oy, c, memo);
          end;
        tsyRoundRect:
          begin
            r := Min(w, h) / 4;
            raster.BeginPath;
            raster.RoundRect(x0 - rox, y0 - roy, x1 - x0, y1 - y0, r);
            if AStroke then raster.Stroke else raster.Fill(rfrNonZero);
          end;
      else
        begin
          { the symbol built in its device-px box, then onto the layer }
          sub := TyBuildSymbolInBox(spec, TyRectF(x0 / s, y0 / s, x1 / s, y1 / s));
          if (sub.Kind in [cskPolygon, cskPolyline]) and (Length(sub.Points) >= 2)
            and (AStroke or (sub.Kind = cskPolygon)) then
          begin
            raster.BeginPath;
            for j := 0 to High(sub.Points) do
              if j = 0 then raster.MoveTo(sub.Points[j].X * s - rox, sub.Points[j].Y * s - roy)
              else raster.LineTo(sub.Points[j].X * s - rox, sub.Points[j].Y * s - roy);
            if not AStroke then raster.Fill(rfrNonZero)
            else
            begin
              if sub.Kind = cskPolygon then raster.ClosePath;
              raster.Stroke;
            end;
          end;
        end;
      end;
    end;
    bmp.PutImage(area.Left, area.Top, layer, tydmLinearBlend, op);
  finally
    memo.Free;
    layer.Free;
  end;
end;

end.
