{ SCENES FROM TyControls' tests/test.devicescale.painter.pas (591575de) AT 2x: the draws of its
  DrawBoth / DrawAtBothScales cases that use the painter's members the chart uses (K = 1: layout
  coordinates on a 60 x 40 layout rect, the layer twice that), through BeginPaintOnScaled at a device
  scale of 2, as a Retina frame draws. Left out: the chrome the chart never calls (DrawEdge, glyphs,
  chevrons, corner gaps, EraseRect, pointer shapes, stars, glass, image slices, nine-slice from a
  theme image) and the caches' tests. Ink is the test's CInk. }

const
  SInk = TTyColor($FF202020);

procedure SFillSolid(P: TTyPainter);
begin
  P.FillBackground(Rect(4, 3, 50, 35), SolidFill(TyRGBA(30, 120, 220, 255)), 6);
  P.FillBackground(Rect(20, 10, 58, 30), SolidFill(TyRGBA(220, 40, 40, 150)), 0);
end;

procedure SFillGradient(P: TTyPainter);
var
  f: TTyFill;
begin
  f := Default(TTyFill);
  f.Kind := tfkLinearGradient;
  f.GradFrom := TyRGBA(255, 200, 0, 255);
  f.GradTo := TyRGBA(0, 80, 200, 255);
  SetLength(f.GradStops, 2);
  f.GradStops[0].Color := f.GradFrom;
  f.GradStops[0].Pos := 0;
  f.GradStops[1].Color := f.GradTo;
  f.GradStops[1].Pos := 1;
  f.GradAngleDeg := 30;
  P.FillBackground(Rect(2, 2, 58, 38), f, 4);
end;

procedure SFillPerCorner(P: TTyPainter);
begin
  P.FillBackground(Rect(5, 5, 55, 35), SolidFill(TyRGBA(10, 150, 90, 255)), TyCorners(0, 4, 9, 2));
end;

procedure SStrokes(P: TTyPainter);
begin
  P.StrokeBorder(Rect(2, 2, 30, 20), 0, 1, TyRGBA(0, 0, 0, 255));
  P.StrokeBorder(Rect(32, 2, 58, 20), 5, 1, TyRGBA(200, 0, 0, 255));
  P.StrokeBorder(Rect(2, 22, 30, 38), 0, 2, TyRGBA(0, 120, 0, 255));
  P.StrokeBorder(Rect(32, 22, 58, 38), TyCorners(5, 0, 3, 7), 2, TyRGBA(0, 0, 200, 255));
end;

procedure SShadow(P: TTyPainter);
begin
  P.DropShadow(Rect(10, 8, 40, 28), 4, TyRGBA(0, 0, 0, 120), 6, Point(2, 3));
end;

procedure STextAligns(P: TTyPainter);
const
  CH: array[0..2] of TAlignment = (taLeftJustify, taCenter, taRightJustify);
  CV: array[0..2] of TTextLayout = (tlTop, tlCenter, tlBottom);
var
  i, j: Integer;
begin
  for i := 0 to 2 do
    for j := 0 to 2 do
      P.DrawText(Rect(i * 20, j * 13, (i + 1) * 20, (j + 1) * 13), 'Ag', '', 9, 400, SInk, CH[i], CV[j],
        False);
end;

procedure STextEllipsis(P: TTyPainter);
begin
  P.DrawText(Rect(2, 2, 42, 18), 'A long English caption that will not fit', '', 9, 400, SInk,
    taLeftJustify, tlCenter, True);
  P.DrawText(Rect(2, 20, 58, 38), 'Bold, too', '', 11, 700, SInk, taCenter, tlCenter, True);
end;

procedure STextMultiLine(P: TTyPainter);
begin
  P.DrawText(Rect(0, 0, 30, 40), U([$7B2C, $4E00, $884C]) + #13#10'second', '', 9, 400, SInk,
    taLeftJustify, tlCenter, False, 0, False, True);
  P.DrawText(Rect(30, 0, 60, 40), U([$7B2C, $4E00, $884C]) + #13#10'second', '', 9, 400, SInk,
    taCenter, tlTop, False, 0, False, True, 20);
end;

procedure STextMnemonic(P: TTyPainter);
begin
  P.DrawText(Rect(2, 2, 58, 20), 'Open', '', 10, 400, SInk, taLeftJustify, tlCenter, False, 1);
  P.DrawText(Rect(2, 20, 58, 38), 'Save as', '', 10, 400, SInk, taCenter, tlCenter, False, 6);
end;

procedure STextRtl(P: TTyPainter);
begin
  P.DrawText(Rect(2, 2, 58, 20), U([$05E9, $05DC, $05D5, $05DD]) + ' world', '', 10, 400, SInk,
    taLeftJustify, tlCenter, False);
  P.DrawText(Rect(2, 20, 58, 38), U([$05E9, $05DC, $05D5, $05DD]) + ' abc', '', 10, 400, SInk,
    taLeftJustify, tlCenter, False);
end;

procedure SAfterResetTransform(P: TTyPainter);
begin
  P.Translate(10, 5);
  P.ResetTransform;
  P.BeginPath;
  P.RectPath(4, 3, 40, 30);
  P.StrokePath(TyRGBA(200, 30, 60, 255), 2);
  P.BeginPath;
  P.CirclePath(48, 20, 8);
  P.FillPath(TyRGBA(30, 160, 90, 255));
end;

procedure SPatternFills(P: TTyPainter);
begin
  P.BeginPath;
  P.RectPath(2, 2, 28, 38);
  P.FillPathPattern(GTile, 'repeat', [1, 0, 0, 1, 0, 0]);
  P.BeginPath;
  P.RectPath(32, 2, 58, 38);
  P.FillPathPattern(GTile, 'repeat', [1.5, 0, 0, 1.5, 3, 1]);
end;

procedure SRotatedTexts(P: TTyPainter);
begin
  P.DrawTextRotated('Tilt', 'Segoe UI', 9, 400, TyRGBA(0, 0, 0, 255), 30, 20, Pi / 4, taCenter, tlCenter);
  P.DrawTextRotated('Up', 'Segoe UI', 9, 700, TyRGBA(20, 60, 200, 255), 8, 36, Pi / 2, taLeftJustify, tlTop);
end;

procedure SStretchedImagePath(P: TTyPainter);
var
  f: TTyFill;
begin
  f := Default(TTyFill);
  f.Kind := tfkImage;
  f.ImagePath := GCheckerFile;
  f.ImageMode := timStretch;
  P.BeginPath;
  P.RoundRectPath(4, 4, 56, 36, 6);
  P.FillPathWith(f, Rect(4, 4, 56, 36));
  { a colour fill after it: TyControls' FillPathWith frees the stretched copy of the image while the
    canvas' fill style still holds it, and freeing the bitmap later touched it (an access violation
    under FPC at 2x) }
  P.BeginPath;
  P.FillPath(TyRGBA(0, 0, 0, 0));
end;

{ the vector API at the device scale: a dash, a clip under a turn, a shadow and a blend }
procedure SVectorMix(P: TTyPainter);
begin
  P.SaveState;
  P.Translate(30, 20);
  P.RotateBy(0.3);
  P.ClipRect(Rect(-25, -12, 25, 12));
  P.SetLineDash([4, 2], 1.5);
  P.SetLineCap(tlcRound);
  P.BeginPath;
  P.MoveTo(-30, -8);
  P.LineTo(30, 8);
  P.StrokePath(TyRGBA(0, 90, 200, 255), 2.5);
  P.RestoreState;
  P.SetShadow(TyRGBA(0, 0, 0, 160), 4, 2, 2);
  P.BeginPath;
  P.CirclePath(12, 12, 7);
  P.FillPath(TyRGBA(240, 160, 20, 255));
  P.ClearShadow;
  P.SetBlendMode('multiply');
  P.BeginPath;
  P.RectPath(8, 8, 22, 30);
  P.FillPath(TyRGBA(60, 200, 220, 200));
  P.SetBlendMode('');
end;

procedure SFastHairlines(P: TTyPainter);
var
  i: Integer;
begin
  for i := 0 to 7 do
  begin
    P.BeginPath;
    P.MoveTo(2, 2 + i * 4.3);
    P.LineTo(58, 6 + i * 3.7);
    P.StrokePath(TyRGBA(20, 20, 20, 255), 0.4);
  end;
end;

procedure AddScaleScenes;
begin
  Group(96, 2, 0, False, False);
  Add('s2_fill_solid', 60, 40, SFillSolid);
  Add('s2_fill_gradient', 60, 40, SFillGradient);
  Add('s2_fill_per_corner', 60, 40, SFillPerCorner);
  Add('s2_strokes', 60, 40, SStrokes);
  Add('s2_shadow', 60, 40, SShadow);
  Add('s2_text_aligns', 60, 40, STextAligns);
  Add('s2_text_ellipsis', 60, 40, STextEllipsis);
  Add('s2_text_multiline', 60, 40, STextMultiLine);
  Add('s2_text_mnemonic', 60, 40, STextMnemonic);
  Add('s2_text_rtl', 60, 40, STextRtl);
  Add('s2_after_reset', 60, 40, SAfterResetTransform);
  Add('s2_pattern_fills', 60, 40, SPatternFills);
  Add('s2_rotated_texts', 60, 40, SRotatedTexts);
  Add('s2_stretched_image', 60, 40, SStretchedImagePath);
  Add('s2_vector_mix', 60, 40, SVectorMix);
  Group(96, 2, TyRGBA(255, 255, 255, 255), True, True);
  Add('s2_vector_mix_chart', 60, 40, SVectorMix);
  Add('s2_fast_hairlines', 60, 40, SFastHairlines);
  { the painter's own layer at 2x (BeginPaintScaled) }
  Group(96, 2, 0, False, False, sbScaled);
  Add('s2_begin_paint_scaled', 60, 40, SFillPerCorner);
end;
