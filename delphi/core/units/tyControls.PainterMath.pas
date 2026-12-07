unit tyControls.PainterMath;
{$I tyControls.Compiler.inc}
{ The painter's arithmetic that touches no drawing backend: the separable and non-separable blend
  modes and Porter-Duff's factors of the compositing specification, the canvas shadow's blur, the
  hairline rasteriser's coverage, and a few helpers of text and scale. tyControls.Painter draws with
  them; they live apart so that a painter on another backend draws with the same code.

  Each routine is tyControls.Painter's text, moved, with only what FPC and Delphi both need to compile
  it changed. The four that tyControls.Painter declares in its interface (TyIsCJKCodepoint,
  TySplitTextLines, TyClampRadiusPx, TyDeviceScaleOf) stay declared there and call the ones here. }
interface

uses
  Classes, SysUtils, Types, Math;

{ ---- text ---- }

{ The measurement memo's sorted list, created on first use. }
function TyTextMeasureCacheList(var AList: TStringList): TStringList;
{ The measurement memo's key (see the body). }
function TyTextMeasureKey(const AText, AEffFontName: string;
  AEffFontSizeLogical, AWeight, APPI, AWrapWidthPx, ALineHeightLogical: Integer): string;
{ Split AText on CR, LF and CRLF; never nothing (tyControls.Painter's interface). }
procedure TySplitTextLines(const AText: string; ALines: TStrings);
{ Whether a codepoint breaks lines as CJK does (tyControls.Painter's interface). }
function TyIsCJKCodepoint(AValue: Cardinal): Boolean;

{ ---- scale and geometry ---- }

{ A corner radius clamped to half the shorter side (tyControls.Painter's interface). }
function TyClampRadiusPx(ARadiusPx, AWidthPx, AHeightPx: Integer): Integer;
{ A scale factor as whole device pixels, 1..4 (tyControls.Painter's interface). }
function TyDeviceScaleOf(AFactor: Double): Integer;

{ ---- hairlines ---- }

{ ONE SEGMENT of a hairline: along its major axis, pixel by pixel, the part of the pixel it
  spans (f) and the band its thickness covers across the minor axis at the middle of that
  part, each pixel of the band taking f times its share of the band, summed into the
  coverage (65535 full) and capped there; a pixel's first touch is written down.

  REGISTER VARIABLES here, as in the graph's force step: at the default level every Double
  local of the column loop lives on the stack. A 64-bit register holds a Double exactly as
  memory does; x86-64 only, where Doubles are SSE values. }
type
  THairCtx = record
    W: Double;               // the width, raster px
    Bw: Integer;             // the bitmap's width: a pixel's index is y * Bw + x
    Clip: TRect;
    NTouched: Integer;
  end;

{ HairSegment's scratch, which tyControls.Painter's hairline stroker sizes, reads and clears: a coverage
  per raster pixel (0 between strokes) and the pixels a stroke touched. }
var
  GHairCov: array of Word = nil;
  GHairTouched: array of Integer = nil;

procedure HairSegment(var C: THairCtx; AX0, AY0, AX1, AY1: Double);

{ ---- canvas shadows ---- }

function ShadowPad(ASigma: Double): Integer;
procedure ShadowBoxLine(ASrc, ADst: PSingle; ALen, AStride, ALeft, ARight: Integer);
procedure ShadowKernelLine(ASrc, ADst: PSingle; ALen, AStride: Integer;
  const AK: array of Double);
procedure ShadowBlur(var ABuf: array of Single; AW, AH: Integer; ASigma: Double);
function ShadowCellSize(ASigma: Double): Integer;

{ ---- blend modes and composite operations ---- }

function BlendChannel(AOp: Integer; Cb, Cs: Double): Double;
procedure BlendNonSeparable(AOp: Integer; BR, BG, BB, SR, SG, SB: Double;
  out ARR, ARG, ARB: Double);
procedure PorterDuffOf(AOp: Integer; ASa, ADa: Double; out AFa, AFb: Double);
function BlendClearsOutside(AOp: Integer): Boolean;
function BlendOpOf(const AMode: string): Integer;

implementation

function TyTextMeasureCacheList(var AList: TStringList): TStringList;
begin
  if AList = nil then
  begin
    AList := TStringList.Create;
    AList.CaseSensitive := True;     // font names and captions are case-significant
    AList.Sorted := True;            // IndexOf is a binary search, not a linear scan
    AList.Duplicates := dupIgnore;
  end;
  Result := AList;
end;

{ An INJECTIVE encoding of the key tuple -- distinct inputs can never collide onto one
  string. That is not pedantry: memory/index-keyed-string-sort-trap is this repo's record
  of a string key that silently merged two different things and destroyed data. The
  numeric fields are fixed-arity and delimited; the FONT NAME is length-prefixed (so a
  name containing the delimiter cannot eat into the next field); and the CAPTION is last,
  so nothing follows it that its own content could be mistaken for. }
function TyTextMeasureKey(const AText, AEffFontName: string;
  AEffFontSizeLogical, AWeight, APPI, AWrapWidthPx, ALineHeightLogical: Integer): string;
begin
  Result := IntToStr(AEffFontSizeLogical) + '|' + IntToStr(AWeight) + '|'
    + IntToStr(APPI) + '|' + IntToStr(AWrapWidthPx) + '|'
    + IntToStr(ALineHeightLogical) + '|' + IntToStr(Length(AEffFontName)) + '|'
    + AEffFontName + AText;
end;

procedure TySplitTextLines(const AText: string; ALines: TStrings);
begin
  ALines.Clear;
  if Pos(#10, AText) + Pos(#13, AText) = 0 then
  begin
    { No break at all — one line, even when the caption is empty. Returning an EMPTY list
      here would make an empty caption measure zero lines tall, and a control whose height
      floor is "lines x line height" would then be allowed to collapse. }
    ALines.Add(AText);
    Exit;
  end;
  ALines.Text := AText;         // splits on CR, LF and CRLF alike
  if ALines.Count = 0 then
    ALines.Add('');
end;

function TyIsCJKCodepoint(AValue: Cardinal): Boolean;
begin
  Result :=
    ((AValue >= $1100) and (AValue <= $11FF)) or   // Hangul Jamo
    ((AValue >= $2E80) and (AValue <= $A4CF)) or   // radicals..CJK punct..kana..Ext-A..Yi
    ((AValue >= $AC00) and (AValue <= $D7A3)) or   // Hangul syllables
    ((AValue >= $F900) and (AValue <= $FAFF)) or   // CJK compat ideographs
    ((AValue >= $FE30) and (AValue <= $FE4F)) or   // CJK compat forms
    ((AValue >= $FF00) and (AValue <= $FF60)) or   // fullwidth forms
    ((AValue >= $FFE0) and (AValue <= $FFE6)) or   // fullwidth signs
    ((AValue >= $20000) and (AValue <= $2FA1F));   // CJK Ext B-F (SMP)
end;

{ Clamp a device-px corner radius to half the shorter side of its target rect. A large radius
  (e.g. a "pill" progress bar with border-radius:100 on an 18px-tall track) would otherwise
  overshoot the corner arcs into a pointed LENS shape; clamping makes it a proper rounded pill. }
function TyClampRadiusPx(ARadiusPx, AWidthPx, AHeightPx: Integer): Integer;
var m: Integer;
begin
  Result := ARadiusPx;
  if Result < 0 then Result := 0;
  m := AWidthPx;
  if AHeightPx < m then m := AHeightPx;
  m := m div 2;
  if Result > m then Result := m;
end;

function TyDeviceScaleOf(AFactor: Double): Integer;
begin
  if IsNan(AFactor) or (AFactor <= 0) then Exit(1);
  if AFactor > 4 then Exit(4);
  Result := Round(AFactor);
  if Result < 1 then Result := 1;
end;

{$I tyControls.RegVars.inc}
procedure HairSegment(var C: THairCtx; AX0, AY0, AX1, AY1: Double);
var
  dx, dy, len, u0, u1, v0, v1, t, slope, lo, hi, cc, ht, vlo, vhi, f, a, z: Double;
  i0, i1, ii, j, j0, j1, uMin, uMax, vMin, vMax, kk, v, stepU, stepV: Integer;
  cov: PWord;
begin
  if not ((Abs(AX0) < 1e9) and (Abs(AY0) < 1e9) and (Abs(AX1) < 1e9) and (Abs(AY1) < 1e9)) then
    Exit;
  dx := AX1 - AX0;
  dy := AY1 - AY0;
  len := Sqrt(dx * dx + dy * dy);
  if len = 0 then Exit;
  if Abs(dx) >= Abs(dy) then
  begin
    u0 := AX0; u1 := AX1; v0 := AY0; v1 := AY1;
    uMin := C.Clip.Left; uMax := C.Clip.Right - 1; vMin := C.Clip.Top; vMax := C.Clip.Bottom - 1;
    stepU := 1;
    stepV := C.Bw;
  end
  else
  begin
    u0 := AY0; u1 := AY1; v0 := AX0; v1 := AX1;
    uMin := C.Clip.Top; uMax := C.Clip.Bottom - 1; vMin := C.Clip.Left; vMax := C.Clip.Right - 1;
    stepU := C.Bw;
    stepV := 1;
  end;
  if u1 < u0 then
  begin
    t := u0; u0 := u1; u1 := t;
    t := v0; v0 := v1; v1 := t;
  end;
  slope := (v1 - v0) / (u1 - u0);
  { the thickness across the minor axis: the width over the cosine }
  ht := C.W * len / (u1 - u0) / 2;
  { only the pixels inside the clip along the major axis }
  if u0 < uMin - 0.5 then
  begin
    v0 := v0 + (uMin - 0.5 - u0) * slope;
    u0 := uMin - 0.5;
  end;
  if u1 > uMax + 0.5 then u1 := uMax + 0.5;
  if u1 <= u0 then Exit;
  cov := @GHairCov[0];
  { floors of numbers above -4 }
  i0 := Trunc(u0 + 4.5) - 4;
  i1 := Trunc(u1 + 4.5) - 4;
  if i1 > uMax then i1 := uMax;
  for ii := i0 to i1 do
  begin
    lo := ii - 0.5;
    if u0 > lo then lo := u0;
    hi := ii + 0.5;
    if u1 < hi then hi := u1;
    f := hi - lo;
    if f <= 0 then Continue;
    cc := v0 + ((lo + hi) * 0.5 - u0) * slope;
    vlo := cc - ht;
    vhi := cc + ht;
    if (vhi <= vMin - 0.5) or (vlo >= vMax + 0.5) then Continue;
    { vlo and vhi lie within 2 of the clip here: a thickness under 1.5 }
    j0 := Trunc(vlo + 4.5) - 4;
    j1 := Trunc(vhi + 4.5) - 4;
    if j0 < vMin then j0 := vMin;
    if j1 > vMax then j1 := vMax;
    f := f * 65535;
    kk := ii * stepU + j0 * stepV;
    for j := j0 to j1 do
    begin
      a := j - 0.5;
      if vlo > a then a := vlo;
      z := j + 0.5;
      if vhi < z then z := vhi;
      if z > a then
      begin
        v := Trunc(f * (z - a) + 0.5);
        if v > 0 then
        begin
          if cov[kk] = 0 then
          begin
            if C.NTouched >= Length(GHairTouched) then
              SetLength(GHairTouched, 2 * C.NTouched + 4096);
            GHairTouched[C.NTouched] := kk;
            Inc(C.NTouched);
          end
          else
            v := v + cov[kk];
          if v > 65535 then v := 65535;
          cov[kk] := v;
        end;
      end;
      Inc(kk, stepV);
    end;
  end;
end;
{$I tyControls.RegVarsEnd.inc}

{ what a deviation needs around the ink: the box blurs' reach, or the kernel's }
function ShadowPad(ASigma: Double): Integer;
var d: Integer;
begin
  if not (ASigma > 0) then Exit(0);
  if ASigma < 2 then Exit(Ceil(3 * ASigma) + 1);
  d := Floor(ASigma * 3 * Sqrt(2 * Pi) / 4 + 0.5);
  Result := 3 * (d div 2) + 2;
end;

{ one box pass along a line of ALen values, AStride apart: each the mean of the values from
  ALeft before it to ARight after it, nought outside the line }
procedure ShadowBoxLine(ASrc, ADst: PSingle; ALen, AStride, ALeft, ARight: Integer);
var
  i, k: Integer;
  sum, inv: Double;
begin
  inv := 1 / (ALeft + ARight + 1);
  sum := 0;
  for k := 0 to Min(ARight, ALen - 1) do sum := sum + ASrc[k * AStride];
  for i := 0 to ALen - 1 do
  begin
    ADst[i * AStride] := sum * inv;
    k := i + 1 + ARight;
    if k < ALen then sum := sum + ASrc[k * AStride];
    k := i - ALeft;
    if k >= 0 then sum := sum - ASrc[k * AStride];
  end;
end;

{ one Gaussian pass along a line, the kernel AK (2 r + 1 weights) }
procedure ShadowKernelLine(ASrc, ADst: PSingle; ALen, AStride: Integer;
  const AK: array of Double);
var
  i, k, r, j: Integer;
  sum: Double;
begin
  r := High(AK) div 2;
  for i := 0 to ALen - 1 do
  begin
    sum := 0;
    for k := -r to r do
    begin
      j := i + k;
      if (j >= 0) and (j < ALen) then sum := sum + AK[k + r] * ASrc[j * AStride];
    end;
    ADst[i * AStride] := sum;
  end;
end;

{ THE BLUR, in place over AW x AH values: a Gaussian of deviation ASigma -- the canvas'
  shadowBlur / 2. From 2 up, the SVG specification's approximation (feGaussianBlur): three
  box blurs of d = floor(sigma * 3 * sqrt(2 pi) / 4 + 0.5) along x, then along y -- an
  even d two of d, one centred left of the pixel and one right, and one of d + 1; below 2,
  where the boxes are too coarse, the Gaussian itself over 3 sigma. }
procedure ShadowBlur(var ABuf: array of Single; AW, AH: Integer; ASigma: Double);
var
  tmp: array of Single;
  ls, rs: array[0..2] of Integer;
  ker: array of Double;
  d, p, x, y, r, k: Integer;
  sum: Double;
begin
  if not (ASigma > 0) or (AW <= 0) or (AH <= 0) then Exit;
  SetLength(tmp, AW * AH);
  if ASigma < 2 then
  begin
    r := Ceil(3 * ASigma);
    SetLength(ker, 2 * r + 1);
    sum := 0;
    for k := -r to r do
    begin
      ker[k + r] := Exp(-(k * k) / (2 * ASigma * ASigma));
      sum := sum + ker[k + r];
    end;
    for k := 0 to High(ker) do ker[k] := ker[k] / sum;
    for y := 0 to AH - 1 do
      ShadowKernelLine(@ABuf[y * AW], @tmp[y * AW], AW, 1, ker);
    for x := 0 to AW - 1 do
      ShadowKernelLine(@tmp[x], @ABuf[x], AH, AW, ker);
    Exit;
  end;
  d := Floor(ASigma * 3 * Sqrt(2 * Pi) / 4 + 0.5);
  if d < 1 then Exit;
  if Odd(d) then
    for p := 0 to 2 do
    begin
      ls[p] := (d - 1) div 2;
      rs[p] := (d - 1) div 2;
    end
  else
  begin
    ls[0] := d div 2;
    rs[0] := d div 2 - 1;
    ls[1] := d div 2 - 1;
    rs[1] := d div 2;
    ls[2] := d div 2;
    rs[2] := d div 2;
  end;
  for y := 0 to AH - 1 do
  begin
    ShadowBoxLine(@ABuf[y * AW], @tmp[y * AW], AW, 1, ls[0], rs[0]);
    ShadowBoxLine(@tmp[y * AW], @ABuf[y * AW], AW, 1, ls[1], rs[1]);
    ShadowBoxLine(@ABuf[y * AW], @tmp[y * AW], AW, 1, ls[2], rs[2]);
  end;
  for x := 0 to AW - 1 do
  begin
    ShadowBoxLine(@tmp[x], @ABuf[x], AH, AW, ls[0], rs[0]);
    ShadowBoxLine(@ABuf[x], @tmp[x], AH, AW, ls[1], rs[1]);
    ShadowBoxLine(@tmp[x], @ABuf[x], AH, AW, ls[2], rs[2]);
  end;
end;

{ [R5-A] THE CELL SIZE A BLUR OF DEVIATION ASigma IS COMPUTED ON (as Skia does for a large
  sigma): 1 below a deviation of 16; from there the power of two that leaves a deviation of
  8 to 16. The ink is averaged over s x s cells, blurred there and read back bilinearly --
  the averaging and the interpolation add a variance of about s^2 / 4 pixels, under 1 % of
  the blur's own, and the blur costs 1 / s^2 of the full one. }
function ShadowCellSize(ASigma: Double): Integer;
begin
  Result := 1;
  while ASigma / (2 * Result) >= 8 do Result := Result * 2;
end;

{ the separable blend functions of the compositing specification, over 0..1 }
function BlendChannel(AOp: Integer; Cb, Cs: Double): Double;
var d: Double;
begin
  case AOp of
    2: Result := Cb * Cs;                                   // multiply
    3: Result := Cb + Cs - Cb * Cs;                         // screen
    4: if Cb <= 0.5 then Result := Cs * 2 * Cb              // overlay: hard-light(Cs, Cb)
       else Result := Cs + (2 * Cb - 1) - Cs * (2 * Cb - 1);
    5: Result := Min(Cb, Cs);                               // darken
    6: Result := Max(Cb, Cs);                               // lighten
    7: if Cb = 0 then Result := 0                           // color-dodge
       else if Cs >= 1 then Result := 1
       else Result := Min(1.0, Cb / (1 - Cs));
    8: if Cb >= 1 then Result := 1                          // color-burn
       else if Cs <= 0 then Result := 0
       else Result := 1 - Min(1.0, (1 - Cb) / Cs);
    9: if Cs <= 0.5 then Result := Cb * 2 * Cs              // hard-light
       else Result := Cb + (2 * Cs - 1) - Cb * (2 * Cs - 1);
    10:                                                     // soft-light
      begin
        if Cb <= 0.25 then d := ((16 * Cb - 12) * Cb + 4) * Cb
        else d := Sqrt(Cb);
        if Cs <= 0.5 then Result := Cb - (1 - 2 * Cs) * Cb * (1 - Cb)
        else Result := Cb + (2 * Cs - 1) * (d - Cb);
      end;
    11: Result := Abs(Cb - Cs);                             // difference
    12: Result := Cb + Cs - 2 * Cb * Cs;                    // exclusion
  else
    Result := Cs;
  end;
end;

{ [R5-G] THE NON-SEPARABLE BLEND MODES of the compositing specification (Lum, ClipColor,
  SetLum, Sat, SetSat): AOp 13 hue, 14 saturation, 15 color, 16 luminosity, over the
  backdrop (BR, BG, BB) and the source (SR, SG, SB), 0..1 }
procedure BlendNonSeparable(AOp: Integer; BR, BG, BB, SR, SG, SB: Double;
  out ARR, ARG, ARB: Double);

  function Lum(R, G, B: Double): Double;
  begin
    Result := 0.3 * R + 0.59 * G + 0.11 * B;
  end;

  procedure ClipColor(var R, G, B: Double);
  var l, n, x: Double;
  begin
    l := Lum(R, G, B);
    n := Min(R, Min(G, B));
    x := Max(R, Max(G, B));
    if n < 0 then
    begin
      R := l + (R - l) * l / (l - n);
      G := l + (G - l) * l / (l - n);
      B := l + (B - l) * l / (l - n);
    end;
    if x > 1 then
    begin
      R := l + (R - l) * (1 - l) / (x - l);
      G := l + (G - l) * (1 - l) / (x - l);
      B := l + (B - l) * (1 - l) / (x - l);
    end;
  end;

  procedure SetLum(var R, G, B: Double; L: Double);
  var d: Double;
  begin
    d := L - Lum(R, G, B);
    R := R + d;
    G := G + d;
    B := B + d;
    ClipColor(R, G, B);
  end;

  function Sat(R, G, B: Double): Double;
  begin
    Result := Max(R, Max(G, B)) - Min(R, Min(G, B));
  end;

  { SetSat: the largest channel to S, the smallest to 0, the middle one in
    proportion -- all three 0 for a grey }
  procedure SetSat(var R, G, B: Double; S: Double);
  var
    c: array[0..2] of Double;
    imax, imin, imid, k: Integer;
  begin
    c[0] := R; c[1] := G; c[2] := B;
    imax := 0;
    for k := 1 to 2 do if c[k] > c[imax] then imax := k;
    imin := 0;
    for k := 1 to 2 do if c[k] < c[imin] then imin := k;
    if imin = imax then
    begin
      c[0] := 0; c[1] := 0; c[2] := 0;
    end
    else
    begin
      imid := 3 - imax - imin;
      c[imid] := (c[imid] - c[imin]) * S / (c[imax] - c[imin]);
      c[imax] := S;
      c[imin] := 0;
    end;
    R := c[0]; G := c[1]; B := c[2];
  end;

begin
  case AOp of
    13: begin                       // hue: SetLum(SetSat(Cs, Sat(Cb)), Lum(Cb))
          ARR := SR; ARG := SG; ARB := SB;
          SetSat(ARR, ARG, ARB, Sat(BR, BG, BB));
          SetLum(ARR, ARG, ARB, Lum(BR, BG, BB));
        end;
    14: begin                       // saturation: SetLum(SetSat(Cb, Sat(Cs)), Lum(Cb))
          ARR := BR; ARG := BG; ARB := BB;
          SetSat(ARR, ARG, ARB, Sat(SR, SG, SB));
          SetLum(ARR, ARG, ARB, Lum(BR, BG, BB));
        end;
    15: begin                       // color: SetLum(Cs, Lum(Cb))
          ARR := SR; ARG := SG; ARB := SB;
          SetLum(ARR, ARG, ARB, Lum(BR, BG, BB));
        end;
  else
    begin                           // luminosity: SetLum(Cb, Lum(Cs))
      ARR := BR; ARG := BG; ARB := BB;
      SetLum(ARR, ARG, ARB, Lum(SR, SG, SB));
    end;
  end;
end;

{ [R5-G] Porter-Duff's two factors for the operators 20..29 against the source's and the
  backdrop's alpha: co = cs * Fa + cb * Fb }
procedure PorterDuffOf(AOp: Integer; ASa, ADa: Double; out AFa, AFb: Double);
begin
  case AOp of
    21: begin AFa := ADa; AFb := 0; end;               // source-in
    22: begin AFa := 1 - ADa; AFb := 0; end;           // source-out
    23: begin AFa := ADa; AFb := 1 - ASa; end;         // source-atop
    24: begin AFa := 1 - ADa; AFb := 1; end;           // destination-over
    25: begin AFa := 0; AFb := ASa; end;               // destination-in
    26: begin AFa := 0; AFb := 1 - ASa; end;           // destination-out
    27: begin AFa := 1 - ADa; AFb := ASa; end;         // destination-atop
    28: begin AFa := 1 - ADa; AFb := 1 - ASa; end;     // xor
    29: begin AFa := 1; AFb := 0; end;                 // copy
  else
    begin AFa := 1; AFb := 1 - ASa; end;               // source-over
  end;
end;

{ [R5-G] an operator that keeps nothing of the backdrop where the source has no ink: it
  clears the whole clip, not only the shape's box }
function BlendClearsOutside(AOp: Integer): Boolean;
begin
  Result := AOp in [21, 22, 25, 27, 29];
end;

function BlendOpOf(const AMode: string): Integer;
var m: string;
begin
  m := LowerCase(Trim(AMode));
  if m = 'lighter' then Result := 1
  else if m = 'multiply' then Result := 2
  else if m = 'screen' then Result := 3
  else if m = 'overlay' then Result := 4
  else if m = 'darken' then Result := 5
  else if m = 'lighten' then Result := 6
  else if m = 'color-dodge' then Result := 7
  else if m = 'color-burn' then Result := 8
  else if m = 'hard-light' then Result := 9
  else if m = 'soft-light' then Result := 10
  else if m = 'difference' then Result := 11
  else if m = 'exclusion' then Result := 12
  { [R5-G] }
  else if m = 'hue' then Result := 13
  else if m = 'saturation' then Result := 14
  else if m = 'color' then Result := 15
  else if m = 'luminosity' then Result := 16
  else if m = 'source-in' then Result := 21
  else if m = 'source-out' then Result := 22
  else if m = 'source-atop' then Result := 23
  else if m = 'destination-over' then Result := 24
  else if m = 'destination-in' then Result := 25
  else if m = 'destination-out' then Result := 26
  else if m = 'destination-atop' then Result := 27
  else if m = 'xor' then Result := 28
  else if m = 'copy' then Result := 29
  else Result := 0;
end;

end.
