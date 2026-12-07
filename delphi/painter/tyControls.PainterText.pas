unit tyControls.PainterText;

{ THE PAINTER'S TEXT ROUTINES, FOR DELPHI: wrapping (CJK-aware), the ellipsis, the right-to-left
  test, a font size as pixels, the font a style draws, and the caption-measurement entry points
  with their memo.

  TEMPORARY SECOND COPIES. Each routine here is the Delphi version of one in TyControls'
  tyControls.Painter (TyControls 591575de) that could not move into the shared tyControls.PainterMath
  without first changing TyControls: they measure on an LCL canvas or a BGRA bitmap, or read a
  string as UTF-8 bytes, and Delphi's string is UTF-16. Until TyControls itself gains Delphi support
  and the two can be merged into one, the Lazarus side keeps the original and this unit follows it
  line for line; each routine names the lines it follows, and the chart's paint check (delphi/tests,
  step 8 of plan 2026-12-07-delphi-phase2-painter) compares the two transcripts line by line.

  WHAT CHANGED, AND ONLY THAT:
    * text is UTF-16: a code point is one UTF-16 unit or a surrogate pair, where the original
      decodes UTF-8 bytes (TyTextHasRTL, TyWrapSegmentCJK, and UTF8Length / UTF8Copy in the
      ellipsis); for valid text the code points, and so every answer, are the same;
    * where the original measures on an LCL canvas (TCanvas.TextWidth, TextHeight) this unit asks
      tyControls.TextSource's TyTextExtent, and where it measures on a BGRA bitmap (TextSize)
      TyTextSize: the same GDI calls on the same font, so the same numbers;
    * the routines that take the canvas or the bitmap the font was configured on take the font
      itself (TTyTextFont) in its place: TyWrapTextCJK, TyNaturalLineHeight, TyEllipsisFit. The
      font they are given is TyTextFontOf's, which is the font TyConfigureTextFont and
      TyConfigureMeasureFont put on a surface; those two are not ported (there is no surface);
    * TyFontStylesOf and TyFontWeightWithStyle use System.UITypes' TFontStyles, the LCL's
      Graphics.TFontStyles' Delphi counterpart (same members, same order);
    * the memo's sorted lists compare keys ordinally (see MemoList): under Lazarus they compare
      with LazUTF8's UTF8CompareStr, which takes two keys for equal when the first code points
      in which they differ collate alike (a direction isolate against a letter, measured), and
      then answers one caption with another's width. Here every answer is its own key's.
  The routines that moved into tyControls.PainterMath (TyIsCJKCodepoint, TySplitTextLines,
  TyTextMeasureCacheList, TyTextMeasureKey) are used from there. }

{$EXCESSPRECISION OFF}
{$POINTERMATH ON}

interface

uses
  System.SysUtils, System.Types, System.Classes, System.UITypes, tyControls.TextSource;

var
  { tyControls.Painter 1134-1141: the concrete font used when a style provides no font-family
    ('' leaves it empty); the controller sets it from the real system font for GUI apps. }
  TyFallbackFontName: string;
  { 1143-1148: the logical size used when a resolved style has a font-size <= 0. }
  TyFallbackFontSize: Integer = 13;
  { 1150-1160: the caption-measurement memo's off switch; turning it off never changes an
    answer, only how long it takes. }
  TyTextMeasureCacheEnabled: Boolean = True;

{ tyControls.Painter 740-757, 1707-1717: the height, in device pixels, of a theme font size at
  APPI -- the em height (BGRA's FontHeight, the LCL's negative Font.Height); never below 1. A size
  in CSS px (tyControls.FontUnits) is Round(px * APPI / 96); a size in points is the LCL's
  MulDiv(Round(pt * 96 / 72), APPI, 96), which rounds half away from zero. }
function TyFontHeightPx(AFontSizeLogical, APPI: Integer): Integer;

{ 763-773, 3044-3065: the font style a style's FontWeight draws (bold from 600; italic, underline,
  strikeout from the flags above the CSS weight), and the weight with a font style laid over it. }
function TyFontStylesOf(AWeight: Integer): TFontStyles;
function TyFontWeightWithStyle(AWeight: Integer; AStyle: TFontStyles): Integer;

{ 912-924, 1295-1309: the font name and logical size a measurement or draw really uses: the
  caller's, or the fallbacks above when the caller has none. }
function TyEffectiveFontName(const AName: string): string;
function TyEffectiveFontSizeLogical(AFontSizeLogical: Integer): Integer;

{ NEW (no surface to configure): the font TyConfigureTextFont (2944-2954) puts on a BGRA bitmap
  and TyConfigureMeasureFont (1719-1733) on an LCL canvas -- the effective name, TyFontHeightPx of
  the effective size at APPI, TyFontStylesOf of the weight. Measure it with TyTextSize where the
  original measures on the bitmap, with TyTextExtent where it measures on the canvas. }
function TyTextFontOf(const AFontName: string; AFontSizeLogical, AWeight,
  APPI: Integer): TTyTextFont;

{ 926-932, 1538-1645, 1687-1705: greedy line wrap that understands both scripts. Authored breaks
  (CR, LF, CRLF) first; then western words break at spaces and tabs (runs collapse to one space)
  and every CJK code point is its own break opportunity. ALines is cleared and filled; widths are
  AFont's canvas extents (the original's ACanvas.TextWidth). AMaxWidthPx <= 0 wraps nothing. }
procedure TyWrapTextCJK(const AText: string; AMaxWidthPx: Integer;
  const AFont: TTyTextFont; ALines: TStrings);
{ 934-939, 2956-2972: the same wrap for a caller with a font and a width: AText with real line
  breaks (CRLF) inserted, trailing white space trimmed; AText itself when it is empty or the width
  is <= 0. }
function TyWrapTextToWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AMaxWidthPx: Integer): string;

{ 961-965, 1735-1739: the font's own line box, measured from 'Ag', at least 1. }
function TyNaturalLineHeight(const AFont: TTyTextFont): Integer;
{ 966-979, 1741-1828: a caption block: width = the widest line, height = lines x line height;
  AWrapWidthPx > 0 also wraps (TyWrapTextCJK); ALineHeightLogical > 0 is the theme's line height
  in logical px (MulDiv by APPI / 96), 0 the font's own. Memoised. }
procedure TyMeasureTextBlock(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AWrapWidthPx, ALineHeightLogical: Integer;
  out AWidthPx, AHeightPx: Integer);
{ 980-994, 2974-3042: the width the RENDERER reports for the widest line (TyTextSize per line).
  Memoised. }
function TyMeasureRenderedTextWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI: Integer): Integer;

{ 1059-1077, 1369-1411: drop every memoised measurement and what the text source keeps
  (TyTextDropKept); the memo's counters; how many times it has been dropped. }
procedure TyInvalidateTextMeasureCache;
procedure TyTextMeasureCacheStats(out AHits, AMisses: Int64; out AEntries: Integer);
procedure TyResetTextMeasureCacheStats;
function TyTextMeasureGeneration: Cardinal;

{ 1079-1084, 1473-1477: the first ACharCount CODE POINTS of AText ('' for 0 or less). }
function TyEllipsisPrefix(const AText: string; ACharCount: Integer): string;
{ 1086-1090, 1479-1487: AText up to its first line break, with '...' when there was more. }
function TySingleLineText(const AText: string): string;
{ 1092-1102, 1489-1536: AText fitted into AMaxWidthPx in AFont, as DrawText fits a caption:
  whole if it fits, else the longest code-point prefix that fits with '...' (one code point at the
  least); a text with a line break shows its first line with '...'. Widths are TyTextSize's. }
function TyEllipsisFit(const AFont: TTyTextFont; const AText: string;
  AMaxWidthPx: Integer): string;

{ 1107-1132, 1413-1468: True when AText holds a code point of a right-to-left script (Hebrew,
  Arabic, Syriac, Thaana, N'Ko, Samaritan, Mandaic, Adlam, the presentation forms) or a
  right-to-left mark, embedding, override or isolate. }
function TyTextHasRTL(const AText: string): Boolean;

implementation

uses
  System.Math, tyControls.Types, tyControls.FontUnits, tyControls.PainterMath;

{ ---- code points of a UTF-16 string ---- }

{ The code point at AText[AIndex] and how many UTF-16 units it takes: a surrogate pair is one
  code point of two units; any other unit, a lone surrogate included, is itself. }
function CodePointAt(const AText: string; AIndex: Integer; out ACodePoint: Cardinal): Integer;
var
  hi, lo: Cardinal;
begin
  hi := Ord(AText[AIndex]);
  if (hi >= $D800) and (hi <= $DBFF) and (AIndex < Length(AText)) then
  begin
    lo := Ord(AText[AIndex + 1]);
    if (lo >= $DC00) and (lo <= $DFFF) then
    begin
      ACodePoint := $10000 + ((hi - $D800) shl 10) + (lo - $DC00);
      Exit(2);
    end;
  end;
  ACodePoint := hi;
  Result := 1;
end;

{ LazUTF8's UTF8Length: the number of code points }
function CodePointLength(const AText: string): Integer;
var
  i: Integer;
  cp: Cardinal;
begin
  Result := 0;
  i := 1;
  while i <= Length(AText) do
  begin
    Inc(i, CodePointAt(AText, i, cp));
    Inc(Result);
  end;
end;

{ LazUTF8's UTF8Copy(AText, 1, ACount): the first ACount code points }
function CodePointCopy(const AText: string; ACount: Integer): string;
var
  i, n: Integer;
  cp: Cardinal;
begin
  i := 1;
  n := 0;
  while (i <= Length(AText)) and (n < ACount) do
  begin
    Inc(i, CodePointAt(AText, i, cp));
    Inc(n);
  end;
  Result := Copy(AText, 1, i - 1);
end;

{ LCLType's MulDiv (lcltype.pp 3049-3066), which TyFontHeightPx and TyMeasureTextBlock call:
  MathRound(Int64(a) * b / c), half away from zero, in Double. One Double operation per
  statement, so that dcc32 rounds as FPC for Win64 does. }
function LclMulDiv(nNumber, nNumerator, nDenominator: Integer): Integer;
var
  v: Double;
begin
  if nDenominator = 0 then
    Result := -1
  else if nNumerator = nDenominator then
    Result := nNumber
  else
  begin
    v := Int64(nNumber) * Int64(nNumerator);
    v := v / nDenominator;
    if v >= 0 then
      v := v + 0.5
    else
      v := v - 0.5;
    Result := Trunc(v);
  end;
end;

{ ---- fonts ---- }

function TyFontHeightPx(AFontSizeLogical, APPI: Integer): Integer;
var
  t: Double;
begin
  { an author size in CSS px (tyControls.FontUnits) is px at 96 PPI, not points }
  if TyFontSizeIsPx(AFontSizeLogical) then
  begin
    { Round(TyFontPxOf(AFontSizeLogical) * APPI / 96) }
    t := TyFontPxOf(AFontSizeLogical);
    t := t * APPI;
    t := t / 96;
    Result := Round(t);
  end
  else
  begin
    { MulDiv(Round(AFontSizeLogical * 96 / 72), APPI, 96) }
    t := AFontSizeLogical;
    t := t * 96;
    t := t / 72;
    Result := LclMulDiv(Round(t), APPI, 96);
  end;
  { Never 0: an LCL Font.Height of 0 does not mean "invisible", it means "the default size",
    which would measure a caption nobody is going to draw. }
  if Result < 1 then Result := 1;
end;

function TyFontStylesOf(AWeight: Integer): TFontStyles;
var
  css: Integer;
begin
  css := AWeight and TyFontWeightMask;
  Result := [];
  if css >= 600 then Include(Result, TFontStyle.fsBold);
  if (AWeight and TyFontItalic) <> 0 then Include(Result, TFontStyle.fsItalic);
  if (AWeight and TyFontUnderline) <> 0 then Include(Result, TFontStyle.fsUnderline);
  if (AWeight and TyFontStrikeOut) <> 0 then Include(Result, TFontStyle.fsStrikeOut);
end;

function TyFontWeightWithStyle(AWeight: Integer; AStyle: TFontStyles): Integer;
begin
  if TFontStyle.fsBold in AStyle then
    Result := 700
  else
    Result := AWeight and TyFontWeightMask;
  if TFontStyle.fsItalic in AStyle then Result := Result or TyFontItalic;
  if TFontStyle.fsUnderline in AStyle then Result := Result or TyFontUnderline;
  if TFontStyle.fsStrikeOut in AStyle then Result := Result or TyFontStrikeOut;
end;

function TyEffectiveFontName(const AName: string): string;
begin
  if (AName = '') and (TyFallbackFontName <> '') then
    Result := TyFallbackFontName
  else
    Result := AName;
end;

function TyEffectiveFontSizeLogical(AFontSizeLogical: Integer): Integer;
begin
  if AFontSizeLogical <= 0 then
    Result := TyFallbackFontSize
  else
    Result := AFontSizeLogical;
end;

function TyTextFontOf(const AFontName: string; AFontSizeLogical, AWeight,
  APPI: Integer): TTyTextFont;
begin
  { TyConfigureTextFont 2947-2953 / TyConfigureMeasureFont 1722-1732: a missing size falls
    back; the effective name; the pixel height; the style }
  AFontSizeLogical := TyEffectiveFontSizeLogical(AFontSizeLogical);
  Result := TyTextFont(TyEffectiveFontName(AFontName),
    TyFontHeightPx(AFontSizeLogical, APPI), TyFontStylesOf(AWeight));
end;

{ ---- wrapping ---- }

{ 1538-1645. Wraps ONE authored line (no CR/LF inside). ABase is ALines.Count at entry, so the
  "never return nothing" guard below is about THIS segment and not about lines an earlier
  segment already contributed. }
procedure TyWrapSegmentCJK(const AText: string; AMaxWidthPx: Integer;
  const AFont: TTyTextFont; ALines: TStrings; ABase: Integer);
var
  cur, buf: string;
  bufSpaceBefore, pendingSpace, firstAtom: Boolean;
  i, cpLen: Integer;
  cp: Cardinal;
  s: string;

  { Greedily append one atom (a western word or a single CJK glyph) to the
    current line, starting a new line when it would overflow AMaxWidthPx. }
  procedure PlaceAtom(const AAtom: string; ASpaceBefore: Boolean);
  var
    t: string;
  begin
    if cur = '' then
      t := AAtom
    else if ASpaceBefore then
      t := cur + ' ' + AAtom
    else
      t := cur + AAtom;
    if (AMaxWidthPx > 0) and (cur <> '') and (TyTextExtent(AFont, t).cx > AMaxWidthPx) then
    begin
      ALines.Add(cur);
      cur := AAtom;
    end
    else
      cur := t;
  end;

  procedure FlushBuf;
  begin
    if buf <> '' then
    begin
      PlaceAtom(buf, bufSpaceBefore);
      buf := '';
    end;
  end;

begin
  { NO Clear here: called once per authored line; emptying the list is the public entry
    point's job, once. }
  if AText = '' then
  begin
    ALines.Add('');
    Exit;
  end;
  cur := '';
  buf := '';
  bufSpaceBefore := False;
  pendingSpace := False;
  firstAtom := True;
  i := 1;
  while i <= Length(AText) do
  begin
    { DecodeCP 1549-1562, for UTF-16: one code point and its units }
    cpLen := CodePointAt(AText, i, cp);
    s := Copy(AText, i, cpLen);
    Inc(i, cpLen);
    if (cp = Ord(' ')) or (cp = 9) then          // ASCII space / tab: a break point
    begin
      FlushBuf;
      pendingSpace := True;
    end
    else if TyIsCJKCodepoint(cp) then            // each CJK glyph is its own atom
    begin
      FlushBuf;
      PlaceAtom(s, pendingSpace and not firstAtom);
      pendingSpace := False;
      firstAtom := False;
    end
    else                                         // grow the current western word
    begin
      if buf = '' then
        bufSpaceBefore := pendingSpace and not firstAtom;
      buf := buf + s;
      pendingSpace := False;
      firstAtom := False;
    end;
  end;
  FlushBuf;
  if cur <> '' then
    ALines.Add(cur);
  if ALines.Count = ABase then
    ALines.Add(AText);
end;

procedure TyWrapTextCJK(const AText: string; AMaxWidthPx: Integer;
  const AFont: TTyTextFont; ALines: TStrings);
var
  seg: TStringList;
  i: Integer;
begin
  { 1687-1705 }
  ALines.Clear;
  seg := TStringList.Create;
  try
    TySplitTextLines(AText, seg);
    for i := 0 to seg.Count - 1 do
      if seg[i] = '' then
        ALines.Add('')
      else
        TyWrapSegmentCJK(seg[i], AMaxWidthPx, AFont, ALines, ALines.Count);
  finally
    seg.Free;
  end;
end;

function TyWrapTextToWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AMaxWidthPx: Integer): string;
var
  lines: TStringList;
begin
  { 2956-2972, on the measuring font instead of the shared LCL scratch canvas }
  Result := AText;
  if (AText = '') or (AMaxWidthPx <= 0) then Exit;
  lines := TStringList.Create;
  try
    TyWrapTextCJK(AText, AMaxWidthPx,
      TyTextFontOf(AFontName, AFontSizeLogical, AWeight, APPI), lines);
    if lines.Count > 0 then Result := TrimRight(lines.Text);
  finally
    lines.Free;
  end;
end;

{ ---- the caption-measurement memo (1311-1411) ---- }

type
  { One memoised block measurement, boxed (1314-1321). }
  TTyTextBlockMeasure = class
    W, H: Integer;
  end;

const
  { 1323-1331: cleared, not evicted, past this }
  TY_TEXT_MEASURE_CACHE_MAX = 4096;

var
  GBlockCache: TStringList = nil;    // sorted; Objects[] OWN TTyTextBlockMeasure
  GRenderCache: TStringList = nil;   // sorted; Objects[] hold a plain Integer width
  GMeasHits: Int64 = 0;
  GMeasGeneration: Cardinal = 0;
  GMeasMisses: Int64 = 0;

{ TyTextMeasureCacheList (tyControls.PainterMath), with the locale-aware comparison turned off
  when the list is made. A sorted TStringList compares with the system's collation by default
  (Delphi's AnsiCompareStr; under Lazarus LazUTF8's UTF8CompareStr, which compares the first
  differing code points by collation), and collation takes some different strings for equal: the
  key of 'presentation ...' matched the key of a caption starting with U+2068 (FSI) under
  Lazarus, which then answered the first with the second's width. The memo's own contract is
  that it never changes an answer (1150-1160, 1352-1357); ordinal comparison keeps it. }
function MemoList(var AList: TStringList): TStringList;
begin
  if AList = nil then
  begin
    TyTextMeasureCacheList(AList);
    AList.UseLocale := False;
  end;
  Result := AList;
end;

procedure TyInvalidateTextMeasureCache;
var
  i: Integer;
begin
  { 1369-1391 }
  Inc(GMeasGeneration);
  if GBlockCache <> nil then
  begin
    for i := 0 to GBlockCache.Count - 1 do
      GBlockCache.Objects[i].Free;
    GBlockCache.Clear;
  end;
  if GRenderCache <> nil then
    GRenderCache.Clear;             // Objects[] here are plain ints, nothing to free
  { the original frees its two scratch surfaces here and the renderer's kept measuring and
    turning DCs: the text source's kept surfaces are those }
  TyTextDropKept;
end;

procedure TyTextMeasureCacheStats(out AHits, AMisses: Int64; out AEntries: Integer);
begin
  { 1393-1400 }
  AHits := GMeasHits;
  AMisses := GMeasMisses;
  AEntries := 0;
  if GBlockCache <> nil then Inc(AEntries, GBlockCache.Count);
  if GRenderCache <> nil then Inc(AEntries, GRenderCache.Count);
end;

function TyTextMeasureGeneration: Cardinal;
begin
  Result := GMeasGeneration;
end;

procedure TyResetTextMeasureCacheStats;
begin
  GMeasHits := 0;
  GMeasMisses := 0;
end;

function TyNaturalLineHeight(const AFont: TTyTextFont): Integer;
begin
  { 1735-1739: ACanvas.TextHeight('Ag') }
  Result := TyTextExtent(AFont, 'Ag').cy;
  if Result < 1 then Result := 1;
end;

procedure TyMeasureTextBlock(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AWrapWidthPx, ALineHeightLogical: Integer;
  out AWidthPx, AHeightPx: Integer);
var
  font: TTyTextFont;
  Lines: TStringList;
  i, w, lineH: Integer;
  key: string;
  idx: Integer;
  box: TTyTextBlockMeasure;
  cache: TStringList;
begin
  { 1741-1828 }
  AWidthPx := 0;
  AHeightPx := 0;

  { The memo, keyed on the EFFECTIVE font name and size (the configuration below applies the
    fallback to the RAW parameters, as the original does). }
  key := '';
  if TyTextMeasureCacheEnabled then
  begin
    key := TyTextMeasureKey(AText, TyEffectiveFontName(AFontName),
      TyEffectiveFontSizeLogical(AFontSizeLogical), AWeight, APPI,
      AWrapWidthPx, ALineHeightLogical);
    cache := MemoList(GBlockCache);
    idx := cache.IndexOf(key);
    if idx >= 0 then
    begin
      Inc(GMeasHits);
      box := TTyTextBlockMeasure(cache.Objects[idx]);
      AWidthPx := box.W;
      AHeightPx := box.H;
      Exit;
    end;
    Inc(GMeasMisses);
  end;

  Lines := TStringList.Create;
  try
    { TyConfigureMeasureFont on the LCL scratch canvas }
    font := TyTextFontOf(AFontName, AFontSizeLogical, AWeight, APPI);
    { The theme's line box wins when it set one, else the font's. }
    if ALineHeightLogical > 0 then
      lineH := LclMulDiv(ALineHeightLogical, APPI, 96)
    else
      lineH := TyNaturalLineHeight(font);
    if lineH < 1 then lineH := 1;

    if AWrapWidthPx > 0 then
      TyWrapTextCJK(AText, AWrapWidthPx, font, Lines)
    else
      TySplitTextLines(AText, Lines);

    for i := 0 to Lines.Count - 1 do
    begin
      w := TyTextExtent(font, Lines[i]).cx;    // Meas.Canvas.TextWidth
      if w > AWidthPx then AWidthPx := w;
    end;
    AHeightPx := Lines.Count * lineH;
  finally
    Lines.Free;
  end;

  if TyTextMeasureCacheEnabled then
  begin
    cache := MemoList(GBlockCache);
    if cache.Count >= TY_TEXT_MEASURE_CACHE_MAX then
      TyInvalidateTextMeasureCache;
    box := TTyTextBlockMeasure.Create;
    box.W := AWidthPx;
    box.H := AHeightPx;
    if cache.IndexOf(key) < 0 then
      cache.AddObject(key, box)
    else
      box.Free;
  end;
end;

function TyMeasureRenderedTextWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI: Integer): Integer;
var
  font: TTyTextFont;
  Lines: TStringList;
  i, w: Integer;
  key: string;
  idx: Integer;
  cache: TStringList;
begin
  { 2974-3042 }
  Result := 0;
  if AText = '' then Exit;

  key := '';
  if TyTextMeasureCacheEnabled then
  begin
    key := TyTextMeasureKey(AText, TyEffectiveFontName(AFontName),
      TyEffectiveFontSizeLogical(AFontSizeLogical), AWeight, APPI, 0, 0);
    cache := MemoList(GRenderCache);
    idx := cache.IndexOf(key);
    if idx >= 0 then
    begin
      Inc(GMeasHits);
      Exit(Integer(NativeInt(cache.Objects[idx])));
    end;
    Inc(GMeasMisses);
  end;

  { TyConfigureTextFont on the shared BGRA scratch; per line, then the widest }
  font := TyTextFontOf(AFontName, AFontSizeLogical, AWeight, APPI);
  Lines := TStringList.Create;
  try
    TySplitTextLines(AText, Lines);
    for i := 0 to Lines.Count - 1 do
    begin
      if Lines[i] = '' then Continue;
      w := TyTextSize(font, Lines[i]).cx;    // Meas.TextSize
      if w > Result then Result := w;
    end;
  finally
    Lines.Free;
  end;
  if Result < 0 then Result := 0;

  if TyTextMeasureCacheEnabled then
  begin
    cache := MemoList(GRenderCache);
    if cache.Count >= TY_TEXT_MEASURE_CACHE_MAX then
      TyInvalidateTextMeasureCache;
    if cache.IndexOf(key) < 0 then
      cache.AddObject(key, TObject(NativeInt(Result)));
  end;
end;

{ ---- the ellipsis ---- }

function TyEllipsisPrefix(const AText: string; ACharCount: Integer): string;
begin
  { 1473-1477 }
  if ACharCount <= 0 then Exit('');
  Result := CodePointCopy(AText, ACharCount);
end;

function TySingleLineText(const AText: string): string;
var
  i: Integer;
begin
  { 1479-1487 }
  for i := 1 to Length(AText) do
    if (AText[i] = #13) or (AText[i] = #10) then
      Exit(Copy(AText, 1, i - 1) + '...');
  Result := AText;
end;

function TyEllipsisFit(const AFont: TTyTextFont; const AText: string;
  AMaxWidthPx: Integer): string;
var
  line: string;
  cut: Boolean;
  i, n, lo, hi, mid, best: Integer;
begin
  { 1489-1536; ABmp.TextSize is TyTextSize on the font the bitmap was configured with }
  Result := AText;
  if AText = '' then Exit;
  line := AText;
  cut := False;
  for i := 1 to Length(AText) do
    if (AText[i] = #13) or (AText[i] = #10) then
    begin
      line := Copy(AText, 1, i - 1);
      cut := True;
      Break;
    end;
  if cut then
  begin
    { There is more than this line, so the ellipsis is always shown. }
    if line = '' then Exit('...');
    if TyTextSize(AFont, line + '...').cx <= AMaxWidthPx then Exit(line + '...');
  end
  else
  begin
    if TyTextSize(AFont, line).cx <= AMaxWidthPx then Exit(line);
    if CodePointLength(line) <= 1 then Exit(line);   // a lone code point is never ellipsised
  end;
  { The longest prefix of at most n-1 code points that fits with '...', and one code point
    when none does -- what the one-at-a-time loop found, top down. }
  n := CodePointLength(line) - 1;
  hi := n;
  if hi < 1 then hi := 1;
  lo := 1;
  best := 1;
  while lo <= hi do
  begin
    mid := (lo + hi) div 2;
    if TyTextSize(AFont, TyEllipsisPrefix(line, mid) + '...').cx <= AMaxWidthPx then
    begin
      best := mid;
      lo := mid + 1;
    end
    else
      hi := mid - 1;
  end;
  Result := TyEllipsisPrefix(line, best) + '...';
end;

{ ---- right to left ---- }

function TyTextHasRTL(const AText: string): Boolean;
var
  i, n: Integer;
  u: Cardinal;
begin
  { 1413-1468, by code point instead of by UTF-8 byte. The original rejects every code point
    whose UTF-8 lead byte cannot begin a right-to-left one; here every code point below U+0590
    (ASCII, Latin, Greek, Cyrillic, Armenian) is one compare, and the rest are tested against the
    same ranges. Every range lies inside the original's lead bytes ($D6..$DF, $E0, $E2, $EF,
    $F0), so for text that UTF-8 can hold the answers are the original's; a lone surrogate, which
    UTF-8 cannot hold, is no right-to-left code point. }
  n := Length(AText);
  i := 1;
  while i <= n do
  begin
    if Ord(AText[i]) < $0590 then             // the common case, one compare
    begin
      Inc(i);
      Continue;
    end;
    Inc(i, CodePointAt(AText, i, u));
    if ((u >= $0590) and (u <= $08FF)) or            // Hebrew .. Arabic Extended-A
       (u = $200F) or (u = $202B) or (u = $202E) or  // RLM, RLE, RLO
       (u = $2067) or (u = $2068) or                 // RLI, FSI
       ((u >= $FB1D) and (u <= $FDFF)) or            // Hebrew + Arabic presentation forms A
       ((u >= $FE70) and (u <= $FEFF)) or            // Arabic presentation forms B
       ((u >= $10800) and (u <= $10FFF)) or          // Cypriot .. Manichaean .. Hanifi
       ((u >= $1E800) and (u <= $1EFFF)) then        // Mende, Adlam, Arabic Mathematical
      Exit(True);
  end;
  Result := False;
end;

initialization
  { 9100-9104: no fallback family until the controller sets one }
  TyFallbackFontName := '';

finalization
  { 9117-9119 }
  TyInvalidateTextMeasureCache;   // frees the boxed block measurements
  FreeAndNil(GBlockCache);
  FreeAndNil(GRenderCache);

end.
