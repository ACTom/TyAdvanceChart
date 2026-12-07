{ THE TEXT TRANSCRIPT of the painter's text routines: the same calls in the same order under FPC
  (TyControls' tyControls.Painter) and Delphi (tyControls.PainterText, through tyControls.Painter), one
  line per answer, for a line-by-line comparison (scripts/delphi-probe.py --paint against
  delphi/tests/expected/paint.text.txt). A neutral include, after tyadvchart_paint.textcases.inc. The
  program supplies five hooks for the routines whose first parameter differs between the two (a canvas or
  a bitmap on Lazarus, a TTyTextFont on Delphi) or whose style set is another type:
    procedure TcWrapLines(const AText: string; AWidth, AFont, ASize, AWeight, APPI: Integer; ALines: TStrings);
    function TcEllipsisFit(const AText: string; AWidth, AFont, ASize, AWeight, APPI: Integer): string;
    function TcNaturalLineHeight(AFont, ASize, AWeight, APPI: Integer): Integer;
    function TcStyleBits(AWeight: Integer): Integer;  // TyFontStylesOf: bold 1, italic 2, underline 4, strikeout 8
    function TcWeightWithStyle(AWeight, AStyleBits: Integer): Integer;
  AFont indexes TextCaseFonts.

  The lines, by their first letter:
    H  TyFontHeightPx: size, PPI, height
    F  TyFontStylesOf as bits, and TyFontWeightWithStyle for each of the 16 style sets
    T  TyTextHasRTL; S TySingleLineText; P TyEllipsisPrefix at nine counts
    N  per font configuration: TyNaturalLineHeight
    M  per configuration and string: TyMeasureRenderedTextWidth, then TyMeasureTextBlock as width,height
       for (wrap 0, line height 0), (80, 0), (0, 20), (80, 20)
    W  TyWrapTextToWidth at a width; '=' when it is the C line's lines joined by CR LF and trimmed on
       the right (what it is made of), else the text
    C  TyWrapTextCJK at a width: the number of lines and the lines joined by '|'; '~' when the lines are
       those of the same string and width in the configuration before (each side compares with its own,
       and the line before was compared, so nothing is lost)
    E  TyEllipsisFit at a width: '=' when it is the whole text, else the text
    Z  the memo's counters
  and two sections at the end: the fallback font (B fallback) and the memo off (B nomemo). Text is
  escaped by TcEsc ('\' '|' TAB LF CR). }

function TcEsc(const S: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(S) do
    case S[i] of
      '\': Result := Result + '\\';
      '|': Result := Result + '\|';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
    else
      Result := Result + S[i];
    end;
end;

function TcCfg(f, s, w, p: Integer): string;
begin
  Result := IntToStr(f) + ',' + IntToStr(TextCaseSizes[s]) + ',' + IntToStr(TextCaseWeights[w])
    + ',' + IntToStr(TextCasePPIs[p]);
end;

procedure TcStats(AOut: TStrings; const ATag: string);
var
  hits, misses: Int64;
  entries: Integer;
begin
  TyTextMeasureCacheStats(hits, misses, entries);
  AOut.Add('Z'#9 + ATag + #9'hits=' + IntToStr(hits) + #9'misses=' + IntToStr(misses)
    + #9'entries=' + IntToStr(entries) + #9'generation=' + IntToStr(TyTextMeasureGeneration));
end;

procedure TcRun(AOut: TStrings);
const
  StyleWeights: array[0..12] of Integer = (0, 100, 400, 599, 600, 700, 900, 400 or $10000,
    700 or $20000, 400 or $40000, 900 or $70000, 65535, $7FFFFFFF);
  PrefixCounts: array[0..8] of Integer = (-1, 0, 1, 2, 3, 5, 8, 13, 1000);
var
  i, j, k, f, s, w, p, bw, bh: Integer;
  lines: TStringList;
  cfg, joined, crlf, wrapped, fitted, m: string;
  before: array of array of string;
begin
  TyResetTextMeasureCacheStats;
  SetLength(before, Length(TextCaseStrings), Length(TextCaseWidths));
  lines := TStringList.Create;
  try
    { TyFontHeightPx }
    for i := 0 to High(TextCaseHeightSizes) do
      for j := 0 to High(TextCaseHeightPPIs) do
        AOut.Add('H'#9 + IntToStr(TextCaseHeightSizes[i]) + #9 + IntToStr(TextCaseHeightPPIs[j])
          + #9 + IntToStr(TyFontHeightPx(TextCaseHeightSizes[i], TextCaseHeightPPIs[j])));
    { TyFontStylesOf, TyFontWeightWithStyle }
    for i := 0 to High(StyleWeights) do
    begin
      joined := '';
      for k := 0 to 15 do
        joined := joined + ' ' + IntToStr(TcWeightWithStyle(StyleWeights[i], k));
      AOut.Add('F'#9 + IntToStr(StyleWeights[i]) + #9 + IntToStr(TcStyleBits(StyleWeights[i]))
        + #9 + joined);
    end;
    { per string: the RTL test, the single line, the ellipsis prefix }
    for i := 0 to High(TextCaseStrings) do
    begin
      if TyTextHasRTL(TextCaseStrings[i]) then
        AOut.Add('T'#9 + IntToStr(i) + #9'1')
      else
        AOut.Add('T'#9 + IntToStr(i) + #9'0');
      AOut.Add('S'#9 + IntToStr(i) + #9 + TcEsc(TySingleLineText(TextCaseStrings[i])));
      for k := 0 to High(PrefixCounts) do
        AOut.Add('P'#9 + IntToStr(i) + #9 + IntToStr(PrefixCounts[k]) + #9
          + TcEsc(TyEllipsisPrefix(TextCaseStrings[i], PrefixCounts[k])));
    end;
    { per font: the line box; per string: measuring, wrapping, the ellipsis }
    for f := 0 to High(TextCaseFonts) do
      for s := 0 to High(TextCaseSizes) do
        for w := 0 to High(TextCaseWeights) do
          for p := 0 to High(TextCasePPIs) do
          begin
            cfg := TcCfg(f, s, w, p);
            AOut.Add('N'#9 + cfg + #9 + IntToStr(TcNaturalLineHeight(f, TextCaseSizes[s],
              TextCaseWeights[w], TextCasePPIs[p])));
            for i := 0 to High(TextCaseStrings) do
            begin
              m := 'M'#9 + cfg + #9 + IntToStr(i) + #9 + IntToStr(TyMeasureRenderedTextWidth(
                TextCaseStrings[i], TextCaseFonts[f], TextCaseSizes[s], TextCaseWeights[w],
                TextCasePPIs[p]));
              for j := 0 to 3 do
              begin
                TyMeasureTextBlock(TextCaseStrings[i], TextCaseFonts[f], TextCaseSizes[s],
                  TextCaseWeights[w], TextCasePPIs[p], (j and 1) * 80, (j shr 1) * 20, bw, bh);
                m := m + #9 + IntToStr(bw) + ',' + IntToStr(bh);
              end;
              AOut.Add(m);
              for k := 0 to High(TextCaseWidths) do
              begin
                wrapped := TyWrapTextToWidth(TextCaseStrings[i], TextCaseFonts[f],
                  TextCaseSizes[s], TextCaseWeights[w], TextCasePPIs[p], TextCaseWidths[k]);
                TcWrapLines(TextCaseStrings[i], TextCaseWidths[k], f, TextCaseSizes[s],
                  TextCaseWeights[w], TextCasePPIs[p], lines);
                joined := '';
                crlf := '';
                for j := 0 to lines.Count - 1 do
                begin
                  if j > 0 then
                  begin
                    joined := joined + '|';
                    crlf := crlf + #13#10;
                  end;
                  joined := joined + TcEsc(lines[j]);
                  crlf := crlf + lines[j];
                end;
                joined := IntToStr(lines.Count) + #9 + joined;
                if wrapped = TrimRight(crlf) then
                  AOut.Add('W'#9 + cfg + #9 + IntToStr(i) + #9 + IntToStr(TextCaseWidths[k]) + #9'=')
                else
                  AOut.Add('W'#9 + cfg + #9 + IntToStr(i) + #9 + IntToStr(TextCaseWidths[k]) + #9
                    + TcEsc(wrapped));
                if joined = before[i][k] then
                  AOut.Add('C'#9 + cfg + #9 + IntToStr(i) + #9 + IntToStr(TextCaseWidths[k]) + #9'~')
                else
                  AOut.Add('C'#9 + cfg + #9 + IntToStr(i) + #9 + IntToStr(TextCaseWidths[k]) + #9
                    + joined);
                before[i][k] := joined;
                fitted := TcEllipsisFit(TextCaseStrings[i], TextCaseWidths[k], f,
                  TextCaseSizes[s], TextCaseWeights[w], TextCasePPIs[p]);
                if fitted = TextCaseStrings[i] then
                  AOut.Add('E'#9 + cfg + #9 + IntToStr(i) + #9 + IntToStr(TextCaseWidths[k]) + #9'=')
                else
                  AOut.Add('E'#9 + cfg + #9 + IntToStr(i) + #9 + IntToStr(TextCaseWidths[k]) + #9
                    + TcEsc(fitted));
              end;
            end;
            TcStats(AOut, cfg);
          end;
    { the fallbacks: a font with no family and no size }
    TyFallbackFontName := 'Segoe UI';
    TyFallbackFontSize := 1001500;
    for i := 0 to High(TextCaseStrings) do
    begin
      TyMeasureTextBlock(TextCaseStrings[i], '', 0, 400, 96, 0, 0, bw, bh);
      AOut.Add('B'#9'fallback'#9 + IntToStr(i) + #9 + IntToStr(bw) + #9 + IntToStr(bh) + #9
        + IntToStr(TyMeasureRenderedTextWidth(TextCaseStrings[i], '', 0, 400, 96)) + #9
        + TcEsc(TyWrapTextToWidth(TextCaseStrings[i], '', 0, 400, 96, 60)));
    end;
    TyFallbackFontName := '';
    TyFallbackFontSize := 13;
    TcStats(AOut, 'fallback');
    { the memo off: the same answers }
    TyTextMeasureCacheEnabled := False;
    for i := 0 to High(TextCaseStrings) do
    begin
      TyMeasureTextBlock(TextCaseStrings[i], 'Segoe UI', 9, 700, 120, 50, 0, bw, bh);
      AOut.Add('B'#9'nomemo'#9 + IntToStr(i) + #9 + IntToStr(bw) + #9 + IntToStr(bh) + #9
        + IntToStr(TyMeasureRenderedTextWidth(TextCaseStrings[i], 'Segoe UI', 9, 700, 120)));
    end;
    TyTextMeasureCacheEnabled := True;
    TyInvalidateTextMeasureCache;
    TcStats(AOut, 'end');
  finally
    lines.Free;
  end;
end;
