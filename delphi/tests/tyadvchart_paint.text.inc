{ TEXT SCENES: what the chart draws as text through the painter (DrawText, DrawTextRotated) --
  Chinese, right-to-left (Hebrew, Arabic, mixed with Latin; the bidi layout's cases), turned,
  ellipsised, of several lines, bold and italic, the three alignments each way, a mnemonic -- on the
  chart's white ground and on a transparent layer, at 96 and 144 PPI and at 2x. }

function TxtArabic: string;
begin
  { marhaba bil-alam }
  Result := U([$0645, $0631, $062D, $0628, $0627, $0020, $0628, $0627, $0644, $0639, $0627, $0644, $0645]);
end;

function TxtHebrew: string;
begin
  Result := U([$05E9, $05DC, $05D5, $05DD, $0020, $05E2, $05D5, $05DC, $05DD]);
end;

function TxtChinese: string;
begin
  { shu ju ke shi hua tu biao 2024 nian }
  Result := U([$6570, $636E, $53EF, $89C6, $5316, $56FE, $8868]) + ' 2024' + U([$5E74]);
end;

function TxtJapanese: string;
begin
  Result := U([$65E5, $672C, $8A9E, $306E, $30C6, $30AD, $30B9, $30C8]);
end;

procedure TxtScripts(P: TTyPainter);
const
  CInk = TTyColor($FF333333);
begin
  P.DrawText(Rect(5, 5, 255, 25), 'The quick brown fox jumps over the lazy dog', '', 12, 400, CInk,
    taLeftJustify, tlCenter, False);
  P.DrawText(Rect(5, 25, 255, 45), TxtChinese, '', 12, 400, CInk, taLeftJustify, tlCenter, False);
  P.DrawText(Rect(5, 45, 255, 65), TxtChinese, 'Microsoft YaHei', 14, 700, CInk, taCenter, tlCenter, False);
  P.DrawText(Rect(5, 65, 255, 85), TxtJapanese, '', 12, 400, CInk, taRightJustify, tlCenter, False);
  P.DrawText(Rect(5, 85, 255, 105), TxtArabic, '', 12, 400, CInk, taLeftJustify, tlCenter, False);
  P.DrawText(Rect(5, 105, 255, 125), TxtHebrew + ' 2024', '', 12, 400, CInk, taRightJustify, tlCenter,
    False);
  P.DrawText(Rect(5, 125, 255, 145), 'Revenue ' + TxtArabic + ' Q1', '', 12, 400, CInk, taCenter,
    tlCenter, False);
  P.DrawText(Rect(5, 145, 255, 165), TxtArabic + ' Acme 42', '', 12, 400, CInk, taLeftJustify, tlCenter,
    False);
  P.DrawText(Rect(5, 165, 255, 185), U([$1F600]) + ' smile ' + U([$00E9, $00FC, $00DF]), 'Segoe UI', 12,
    400, CInk, taLeftJustify, tlCenter, False);
end;

procedure TxtEllipsis(P: TTyPainter);
const
  CInk = TTyColor($FF333333);
var
  i: Integer;
begin
  for i := 0 to 5 do
    P.DrawText(Rect(5, 5 + i * 18, 45 + i * 30, 23 + i * 18),
      'Category label number ' + IntToStr(i) + ' ' + ZhWord + ZhWord, '', 11, 400, CInk, taLeftJustify,
      tlCenter, True);
  P.DrawText(Rect(5, 115, 120, 133), TxtArabic + ' ' + TxtArabic, '', 11, 400, CInk, taLeftJustify,
    tlCenter, True);
  P.DrawText(Rect(130, 115, 250, 133), TxtChinese + TxtChinese, '', 11, 700, CInk, taRightJustify,
    tlCenter, True);
  P.DrawText(Rect(5, 135, 60, 153), 'first' + #13#10 + 'second', '', 11, 400, CInk, taLeftJustify,
    tlCenter, True);
end;

procedure TxtMultiLine(P: TTyPainter);
const
  CInk = TTyColor($FF333333);
var
  s: string;
begin
  s := 'Line one' + #13#10 + TxtChinese + #10 + #13#10 + 'after a blank' + #13 + 'last';
  P.DrawText(Rect(5, 5, 125, 135), s, '', 11, 400, CInk, taLeftJustify, tlTop, False, 0, False, True);
  P.DrawText(Rect(130, 5, 250, 135), s, '', 11, 400, CInk, taCenter, tlCenter, False, 0, False, True, 20);
  P.DrawText(Rect(255, 5, 375, 135), s, '', 11, 700 or TyFontItalic, CInk, taRightJustify, tlBottom,
    False, 0, False, True, 16);
end;

procedure TxtTurned(P: TTyPainter);
const
  CInk = TTyColor($FF333333);
var
  k: Integer;
begin
  for k := 0 to 7 do
    P.DrawTextRotated('Turned ' + IntToStr(k * 45), '', 11, 400, CInk, 120, 120, k * Pi / 4, taLeftJustify,
      tlCenter);
  P.DrawTextRotated(TxtChinese, 'Microsoft YaHei', 12, 400, TyRGBA(84, 112, 198, 255), 230, 120, Pi / 2,
    taCenter, tlCenter);
  P.DrawTextRotated(TxtArabic, '', 12, 400, TyRGBA(238, 102, 102, 255), 60, 220, Pi / 9, taRightJustify,
    tlBottom);
  P.DrawTextRotated('Bold -30', '', 13, 700, TyRGBA(0, 0, 0, 255), 160, 220, -Pi / 6, taCenter, tlTop);
end;

procedure TxtAlignGrid(P: TTyPainter);
const
  CH: array[0..2] of TAlignment = (taLeftJustify, taCenter, taRightJustify);
  CV: array[0..2] of TTextLayout = (tlTop, tlCenter, tlBottom);
var
  i, j: Integer;
begin
  for i := 0 to 2 do
    for j := 0 to 2 do
    begin
      P.BeginPath;
      P.RectPath(i * 80 + 0.5, j * 30 + 0.5, i * 80 + 79.5, j * 30 + 29.5);
      P.StrokePath(TyRGBA(220, 220, 220, 255), 1);
      P.DrawText(Rect(i * 80, j * 30, i * 80 + 80, j * 30 + 30), 'Ag ' + ZhWord, '', 10, 400,
        TyRGBA(30, 30, 30, 255), CH[i], CV[j], False);
    end;
  P.DrawText(Rect(0, 90, 240, 110), '&File and &Save', '', 10, 400, TyRGBA(30, 30, 30, 255),
    taLeftJustify, tlCenter, False, 1);
end;

procedure TxtColours(P: TTyPainter);
const
  CInks: array[0..5] of TTyColor = ($FF000000, $FFFFFFFF, $FF5470C6, $80EE6666, $FFFAC858, $FF91CC75);
var
  i: Integer;
begin
  { dark and light text on dark and light grounds: the renderer's two ways round }
  P.BeginPath;
  P.RectPath(0, 0, 120, 120);
  P.FillPath(TyRGBA(40, 40, 40, 255));
  for i := 0 to 5 do
  begin
    P.DrawText(Rect(5, 5 + i * 18, 120, 23 + i * 18), 'Ink ' + IntToStr(i), '', 12, 400, CInks[i],
      taLeftJustify, tlCenter, False);
    P.DrawText(Rect(125, 5 + i * 18, 240, 23 + i * 18), 'Ink ' + IntToStr(i), '', 12, 700, CInks[i],
      taLeftJustify, tlCenter, False);
  end;
end;

procedure TxtSmallCrisp(P: TTyPainter);
begin
  P.DrawText(Rect(5, 5, 200, 20), 'Small crisp 8pt', '', 8, 400, TyRGBA(0, 0, 0, 255), taLeftJustify,
    tlCenter, False, 0, True);
  P.DrawText(Rect(5, 20, 200, 35), 'Not crisp 8pt', '', 8, 400, TyRGBA(0, 0, 0, 255), taLeftJustify,
    tlCenter, False, 0, False);
  P.DrawText(Rect(5, 35, 200, 55), 'px size 13.5', '', 1001350, 400, TyRGBA(0, 0, 0, 255), taLeftJustify,
    tlCenter, False);
end;

procedure TxtBidi(P: TTyPainter);
const
  CInk = TTyColor($FF202020);
var
  heb, arb, tashkeel: string;
begin
  { the caption's bidi layout (BGRA's TBidiTextLayout): brackets, numbers, isolates, overrides,
    marks, joiners, tabs, and a mnemonic, whose underline the layout places (the first row: the
    original puts the underline at the part's bottom without the layout's top, so lower rows lose it
    to the clip) }
  heb := TxtHebrew;
  arb := TxtArabic;
  tashkeel := U([$0628, $0650, $0633, $0652, $0645, $0650, $0020, $0627, $0644, $0644, $0651, $064E, $0647]);
  P.DrawText(Rect(5, 0, 295, 18), 'Save ' + heb, '', 11, 400, CInk, taLeftJustify, tlTop, False, 1);
  P.DrawText(Rect(5, 18, 295, 38), arb + ' (abc) ' + arb, '', 11, 400, CInk, taLeftJustify, tlCenter,
    False);
  P.DrawText(Rect(5, 38, 295, 58), 'Total (' + heb + ') = 42%', '', 11, 400, CInk, taRightJustify,
    tlCenter, False);
  P.DrawText(Rect(5, 58, 295, 78), arb + ' ' + U([$0661, $0662, $0663]) + '% - 3.5 [x]', '', 11, 400, CInk,
    taCenter, tlCenter, False);
  P.DrawText(Rect(5, 78, 295, 98), U([$202E]) + 'abc def' + U([$202C]) + ' ' + heb + ' ' + U([$202B]) +
    'x1 y2' + U([$202C]), '', 11, 400, CInk, taLeftJustify, tlCenter, False);
  P.DrawText(Rect(5, 98, 295, 118), 'x ' + U([$2067]) + heb + ' 12' + U([$2069]) + ' y ' + U([$2068]) +
    'abc' + U([$2069]), '', 11, 400, CInk, taLeftJustify, tlCenter, False);
  P.DrawText(Rect(5, 118, 295, 138), U([$0628, $200D, $0627, $0020, $0644, $200C, $0627]) + ' ' + tashkeel, '',
    12, 400, CInk, taRightJustify, tlCenter, False);
  P.DrawText(Rect(5, 138, 295, 158), heb + #9 + 'abc' + #9 + arb, '', 11, 400, CInk, taLeftJustify,
    tlCenter, False);
  P.DrawText(Rect(5, 158, 295, 178), heb + U([$200E]) + '! C++' + U([$200F]) + ' ' + U([$05D0]) +
    ' 1/2 (3)', '', 11, 700, CInk, taLeftJustify, tlCenter, False);
  P.DrawText(Rect(5, 178, 295, 198), 'Open ' + arb, '', 11, 400, CInk, taLeftJustify, tlCenter, False,
    Length('Open ' + U([$0645, $0631])) + 1);
  P.DrawText(Rect(200, 0, 295, 26), arb, '', 9, 400, CInk, taRightJustify, tlTop, False,
    Length(U([$0645, $0631])) + 1);
end;

procedure AddTextScenes;
begin
  Group(96, 1, CWhite, True, True);
  Add('t_scripts', 260, 190, TxtScripts);
  Add('t_ellipsis', 260, 160, TxtEllipsis);
  Add('t_multiline', 380, 140, TxtMultiLine);
  Add('t_turned', 280, 260, TxtTurned);
  Add('t_align_grid', 240, 110, TxtAlignGrid);
  Add('t_colours', 240, 120, TxtColours);
  Add('t_small_crisp', 210, 60, TxtSmallCrisp);
  Add('t_bidi', 300, 200, TxtBidi);
  Group(96, 1, 0, False, False);
  Add('t_scripts_clear', 260, 190, TxtScripts);
  Add('t_turned_clear', 280, 260, TxtTurned);
  Add('t_colours_clear', 240, 120, TxtColours);
  Add('t_bidi_clear', 300, 200, TxtBidi);
  Group(144, 1, CWhite, True, True);
  Add('t_scripts_144', 390, 285, TxtScripts);
  Add('t_multiline_144', 570, 210, TxtMultiLine);
  Group(96, 2, CWhite, True, True);
  Add('t2_scripts', 260, 190, TxtScripts);
  Add('t2_ellipsis', 260, 160, TxtEllipsis);
  Add('t2_turned', 280, 260, TxtTurned);
  Add('t2_align_grid', 240, 110, TxtAlignGrid);
  Add('t2_bidi', 300, 200, TxtBidi);
end;
