{ The core transcript: what the copied TyControls core units give for a fixed set of inputs, one line per
  result. scripts/core-copy-check.py builds it with FPC against the pristine tree (TyControls as it is) and
  against the overlay tree (TyControls with the copy over it), requires the two outputs to be equal, and
  keeps the output as delphi/tests/expected/core.txt; so under FPC it uses nothing that only the copy has.
  scripts/delphi-probe.py --core builds it with dcc32 and dcc64 and compares. Lines that start with '~ ' are
  informational: those that differ under a Delphi compiler must be the ones pinned in
  delphi/tests/expected/core.dcc32.txt and core.dcc64.txt.

      tyadvchart_core <fixture folder> [--detail]

  The fixture folder is delphi/tests/core-fixtures. --detail also prints every line the theme section's
  checksums are taken over (about 29,000 lines), for finding the line that differs.

  The format:
  - every input prints a line '== <section> <number>', then its result lines;
  - every string is written as its UTF-8 bytes: $20..$7E except '\' as they are, any other byte as \xHH (two
    upper-case hexadecimal digits), and so is a blank that is the first or the last byte of a line. FPC's
    strings hold those bytes already; under Delphi a UTF-16 string is encoded here, an unpaired surrogate
    as the three bytes it would take;
  - the fixture folder is written <fx>/, so that no line depends on where the repository is;
  - no line depends on the machine's language either: FixFormatSettings sets what the routines read from the
    format settings, and text that comes from the operating system is not printed;
  - an exception prints 'raises <class name>' and, on an informational line, its message; for EFOpenError
    only the file's name, because the rest of that message is the operating system's;
  - an informational line starts with '~ ';
  - the last line is CORE TRANSCRIPT END.

  The sections blur, blend and hairline run routines of tyControls.PainterMath, the copy's own unit (the routines
  of TyControls' painter that touch no backend, delphi/core/PAINTER-MOVES), which TyControls as it is does not
  have: the program prints them only when TY_PAINTERMATH is defined. dcc's side always defines it, and
  scripts/core-copy-check.py run defines it on the overlay tree only and compares the pristine tree's output
  with the overlay's without those sections. Their values computed in floating point are informational lines.

  This file is ASCII: non-ASCII text is built from code points by U. }
program tyadvchart_core;

{$IFDEF FPC}{$mode delphi}{$H+}{$ENDIF}
{$APPTYPE CONSOLE}
{$Q-}{$R-}
{$IFNDEF FPC}{$DEFINE TY_PAINTERMATH}{$ENDIF}

uses
  {$IFDEF FPC}Interfaces,{$ENDIF}
  SysUtils,
  Classes,
  tyControls.Types,
  tyControls.Css.Tokens,
  tyControls.Css.Lexer,
  tyControls.Css.Values,
  tyControls.Css.Catalog,
  tyControls.Css.AddOns,
  tyControls.StyleModel,
  tyControls.BuiltinThemes,
  tyControls.ThemeBundle,
  tyControls.StrConsts,
  tyControls.SubPixel,
  tyControls.FontUnits{$IFNDEF FPC},
  tyControls.RtlCompat{$ENDIF}{$IFDEF TY_PAINTERMATH},
  tyControls.PainterMath{$ENDIF};

const
  FnvOffset: UInt64 = $CBF29CE484222325;
  FnvPrime: UInt64 = $00000100000001B3;

var
  GFixtures: string;
  GDetail: Boolean;
  GSection: string;
  GCase: Integer;
  GInfo: Boolean;

{ ---- strings ---------------------------------------------------------------------------------- }

{ A string from code points: UTF-8 bytes under FPC, UTF-16 under Delphi. }
function U(const A: array of Integer): string;
var
  i, c: Integer;
begin
  Result := '';
  for i := 0 to High(A) do
  begin
    c := A[i];
    {$IFDEF FPC}
    if c < $80 then
      Result := Result + Chr(c)
    else if c < $800 then
      Result := Result + Chr($C0 or (c shr 6)) + Chr($80 or (c and $3F))
    else if c < $10000 then
      Result := Result + Chr($E0 or (c shr 12)) + Chr($80 or ((c shr 6) and $3F)) + Chr($80 or (c and $3F))
    else
      Result := Result + Chr($F0 or (c shr 18)) + Chr($80 or ((c shr 12) and $3F))
        + Chr($80 or ((c shr 6) and $3F)) + Chr($80 or (c and $3F));
    {$ELSE}
    if c < $10000 then
      Result := Result + Char(c)
    else
      Result := Result + Char($D800 + ((c - $10000) shr 10)) + Char($DC00 + ((c - $10000) and $3FF));
    {$ENDIF}
  end;
end;

function ZhFont: string;
begin
  Result := U([$5FAE, $8F6F, $96C5, $9ED1]);
end;

{ The UTF-8 bytes of S (see the header). }
function TextBytes(const S: string): TBytes;
{$IFDEF FPC}
begin
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;
{$ELSE}
var
  i, n, c: Integer;
begin
  SetLength(Result, Length(S) * 3);
  n := 0;
  i := 1;
  while i <= Length(S) do
  begin
    c := Ord(S[i]);
    Inc(i);
    if (c >= $D800) and (c < $DC00) and (i <= Length(S)) and (Ord(S[i]) >= $DC00) and (Ord(S[i]) < $E000) then
    begin
      c := $10000 + ((c - $D800) shl 10) + (Ord(S[i]) - $DC00);
      Inc(i);
    end;
    if c < $80 then
    begin
      Result[n] := c;
      Inc(n);
    end
    else if c < $800 then
    begin
      Result[n] := $C0 or (c shr 6);
      Result[n + 1] := $80 or (c and $3F);
      Inc(n, 2);
    end
    else if c < $10000 then
    begin
      Result[n] := $E0 or (c shr 12);
      Result[n + 1] := $80 or ((c shr 6) and $3F);
      Result[n + 2] := $80 or (c and $3F);
      Inc(n, 3);
    end
    else
    begin
      Result[n] := $F0 or (c shr 18);
      Result[n + 1] := $80 or ((c shr 12) and $3F);
      Result[n + 2] := $80 or ((c shr 6) and $3F);
      Result[n + 3] := $80 or (c and $3F);
      Inc(n, 4);
    end;
  end;
  SetLength(Result, n);
end;
{$ENDIF}

function Esc(const S: string): string;
var
  b: TBytes;
  i, c: Integer;
begin
  b := TextBytes(S);
  Result := '';
  for i := 0 to High(b) do
  begin
    c := b[i];
    if (c >= $20) and (c <= $7E) and (c <> Ord('\')) and not ((c = $20) and ((i = 0) or (i = High(b)))) then
      Result := Result + Char(c)
    else
      Result := Result + '\x' + IntToHex(c, 2);
  end;
end;

function Hex8(C: Cardinal): string;
begin
  Result := IntToHex(Int64(C), 8);
end;

function SingleBits(V: Single): string;
var
  c: Cardinal;
begin
  Move(V, c, 4);
  Result := Hex8(c);
end;

function DoubleBits(V: Double): string;
var
  q: Int64;
begin
  Move(V, q, 8);
  Result := IntToHex(q, 16);
end;

function B(V: Boolean): string;
begin
  if V then
    Result := 'True'
  else
    Result := 'False';
end;

function I2S(V: Integer): string;
begin
  Result := IntToStr(V);
end;

function Joined(const A: array of string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(A) do
  begin
    if i > 0 then
      Result := Result + ' ';
    Result := Result + A[i];
  end;
end;

{ ---- the transcript ----------------------------------------------------------------------------- }

procedure Line(const S: string);
var
  text: string;
begin
  text := Esc(StringReplace(S, GFixtures, '<fx>/', [rfReplaceAll]));
  if GInfo then
    Writeln('~ ' + text)
  else
    Writeln(text);
end;

procedure Info(const S: string);
var
  was: Boolean;
begin
  was := GInfo;
  GInfo := True;
  Line(S);
  GInfo := was;
end;

{ The text between the first two double quotes of S, '' when there are none. }
function QuotedPart(const S: string): string;
var
  first, last: Integer;
begin
  Result := '';
  first := Pos('"', S);
  if first = 0 then
    Exit;
  last := first + 1;
  while (last <= Length(S)) and (S[last] <> '"') do
    Inc(last);
  if last <= Length(S) then
    Result := Copy(S, first + 1, last - first - 1);
end;

procedure Raised(E: Exception);
begin
  Line('raises ' + E.ClassName);
  if E is EFOpenError then
    Info('message file [' + QuotedPart(E.Message) + ']')
  else
    Info('message [' + E.Message + ']');
end;

procedure BeginSection(const AName: string);
begin
  GSection := AName;
  GCase := 0;
  GInfo := False;
end;

procedure NextCase;
begin
  Inc(GCase);
  GInfo := False;
  Writeln('== ' + GSection + ' ' + IntToStr(GCase));
end;

{ Sets everything the format settings hold to values of this program's own: number formatting and the date
  names below read them, and the machine's would otherwise show in the transcript. }
procedure FixFormatSettings;
var
  i: Integer;
begin
  FormatSettings.DecimalSeparator := '.';
  FormatSettings.ThousandSeparator := ',';
  FormatSettings.DateSeparator := '/';
  FormatSettings.TimeSeparator := ':';
  FormatSettings.ListSeparator := ',';
  FormatSettings.CurrencyString := '$';
  FormatSettings.CurrencyFormat := 0;
  FormatSettings.NegCurrFormat := 0;
  FormatSettings.CurrencyDecimals := 2;
  FormatSettings.ShortDateFormat := 'yyyy/m/d';
  FormatSettings.LongDateFormat := 'yyyy/m/d';
  FormatSettings.ShortTimeFormat := 'h:nn';
  FormatSettings.LongTimeFormat := 'h:nn:ss';
  FormatSettings.TimeAMString := 'AM';
  FormatSettings.TimePMString := 'PM';
  for i := 1 to 12 do
  begin
    FormatSettings.LongMonthNames[i] := 'LongMonth' + I2S(i);
    FormatSettings.ShortMonthNames[i] := 'Mon' + I2S(i);
  end;
  for i := 1 to 7 do
  begin
    FormatSettings.LongDayNames[i] := 'LongDay' + I2S(i);
    FormatSettings.ShortDayNames[i] := 'Day' + I2S(i);
  end;
end;

{ ---- 1. the lexer --------------------------------------------------------------------------------- }

const
  KindNames: array[TTyCssTokenKind] of string = ('ident', 'hash', 'number', 'percent', 'colon', 'semicolon',
    'lbrace', 'rbrace', 'dot', 'comma', 'lparen', 'rparen', 'string', 'function', 'at', 'delim', 'eof');

{ Every token with its kind, text, line and column. }
procedure LexAll(const ASource: string);
var
  lx: TTyCssLexer;
  t: TTyCssToken;
begin
  NextCase;
  lx := TTyCssLexer.Create(ASource);
  try
    repeat
      t := lx.Next;
      Line('lex ' + KindNames[t.Kind] + ' [' + t.Text + '] ' + I2S(t.Line) + ':' + I2S(t.Col));
    until t.Kind = ctkEOF;
  finally
    lx.Free;
  end;
end;

{ Non-ASCII inside strings or comments: kinds, texts and lines are compared; a column counts bytes under
  FPC and UTF-16 units under Delphi. }
procedure LexInStrings(const ASource: string);
var
  lx: TTyCssLexer;
  t: TTyCssToken;
begin
  NextCase;
  lx := TTyCssLexer.Create(ASource);
  try
    repeat
      t := lx.Next;
      Line('lex ' + KindNames[t.Kind] + ' [' + t.Text + '] line ' + I2S(t.Line));
      Info('col ' + I2S(t.Col));
    until t.Kind = ctkEOF;
  finally
    lx.Free;
  end;
end;

{ Non-ASCII outside strings: FPC makes one delimiter per byte, Delphi one per UTF-16 unit, so the tokens
  themselves differ; one informational line holds them all. }
procedure LexOutside(const ASource: string);
var
  lx: TTyCssLexer;
  t: TTyCssToken;
  s: string;
begin
  NextCase;
  s := '';
  lx := TTyCssLexer.Create(ASource);
  try
    repeat
      t := lx.Next;
      s := s + KindNames[t.Kind] + '[' + t.Text + ']' + I2S(t.Line) + ':' + I2S(t.Col) + ' ';
    until t.Kind = ctkEOF;
  finally
    lx.Free;
  end;
  Info('tokens ' + Trim(s));
end;

procedure SectionLexer;
var
  zh: string;
begin
  BeginSection('lexer');
  zh := U([$4E2D, $6587]);
  LexAll('TyButton.x:hover { color: #aBc; padding: 1.5px 12.50%; }');
  LexAll(':root {'#13#10'  --a: 1;'#10'  --b: url(x.png);'#13'}'#13#10);
  LexAll('/* c */ @import "a.tycss"; @mode dark { :root { --x: rgba(1, 2, 3, 0.5); } }');
  LexAll('''single'' "double" "unterminated');
  LexAll('/* unterminated');
  LexAll('');
  LexAll('.5 .x 5. -a --b _c $ ! ~ @ 1e3 #');
  LexInStrings('TyButton { font-family: "' + ZhFont + '"; color: #abc; }');
  LexInStrings('a: ''' + U([$1F600]) + '''; b: "' + zh + #10 + zh + '"; c: 1;');
  LexInStrings('/* ' + U([$00E9]) + zh + ' */ x /* ' + U([$1F600]) + ' */ y');
  LexOutside(zh + ' { a: 1; }');
  LexOutside('--' + zh + 'x: 1.5e3px; b: ' + ZhFont + ';');
  LexOutside(U([$1F600]) + U([$00E9]) + 'z');
end;

{ ---- 2. values ------------------------------------------------------------------------------------- }

const
  CColors: array[0..14] of string = ('#abc', '#AABBCC', '#11223344', 'rgb(1,2,3)', 'rgba(10, 20, 30, 0.5)',
    'lighten(var(--a), 12.5)', 'darken(var(--a), 33.3)', 'mix(#000, #fff, 37.5)', 'alpha(var(--a), 0.3)',
    'hsl(210, 50%, 40%)', 'transparent', 'bogus', 'on(#808080)', 'elevate(var(--a), 5)', 'var(--missing)');
  CLengths: array[0..7] of string = ('6px', '1.5px', '2.5px', '-3.5px', 'var(--len)', '1e2px', '0.49px', 'abc');
  CFloats: array[0..5] of string = ('0.5', '1.25', 'var(--n)', '1e-3', '.3', '3.');
  CFmts: array[0..7] of string = ('%d%%', '%.2f', '%x', '%s', '%5.1f', 'bad%', '%g', '%.0n');
  CVals: array[0..5] of Double = (0, 1.5, -2.5, 1e10, 0.125, 2.5);
  CPx: array[0..4] of Double = (16, 13.5, 0.4, 7.25, 100);

procedure SectionValues;
var
  vars: TStringList;
  i, j, a, c: Integer;
  x1, y1, x2, y2: Double;
begin
  BeginSection('values');
  vars := TStringList.Create;
  try
    vars.Values['a'] := '#336699';
    vars.Values['n'] := '0.25';
    vars.Values['len'] := '7px';
    for i := 0 to High(CColors) do
    begin
      NextCase;
      Line('color ' + CColors[i]);
      try
        Line('= ' + Hex8(TyEvalColor(CColors[i], vars)));
      except
        on E: Exception do Raised(E);
      end;
    end;
    for i := 0 to High(CLengths) do
    begin
      NextCase;
      Line('length ' + CLengths[i]);
      try
        Line('= ' + I2S(TyEvalLength(CLengths[i], vars)));
      except
        on E: Exception do Raised(E);
      end;
    end;
    for i := 0 to High(CFloats) do
    begin
      NextCase;
      Line('float ' + CFloats[i]);
      try
        Line('= ' + SingleBits(TyEvalFloat(CFloats[i], vars)));
      except
        on E: Exception do Raised(E);
      end;
    end;
    NextCase;
    Line('luminance ' + SingleBits(TyLuminance($FF336699)));
    NextCase;
    TyParseLineDash('4 2', a, c);
    Line('dash ' + I2S(a) + ' ' + I2S(c));
  finally
    vars.Free;
  end;
  for i := 0 to High(CFmts) do
    for j := 0 to High(CVals) do
    begin
      NextCase;
      Line('format ' + CFmts[i] + ' ' + I2S(j));
      try
        Line('= [' + TyFormatValue(CFmts[i], CVals[j]) + ']');
      except
        on E: Exception do Raised(E);
      end;
    end;
  for i := 0 to High(CPx) do
  begin
    NextCase;
    a := TyFontSizeFromPx(CPx[i]);
    Line('fontsize ' + I2S(i) + ' = ' + I2S(a) + ' ' + DoubleBits(TyFontPxOf(a)) + ' ' + B(TyFontSizeIsPx(a)));
  end;
  NextCase;
  x1 := 0.3; y1 := 1.7; x2 := 10.5; y2 := 1.7;
  TySubPixelLine(x1, y1, x2, y2, 1);
  Line('subpixel line ' + Joined([DoubleBits(x1), DoubleBits(y1), DoubleBits(x2), DoubleBits(y2)]));
  NextCase;
  x1 := 0.3; y1 := 1.7; x2 := 10.5; y2 := 2.1;
  TySubPixelRect(x1, y1, x2, y2, 1);
  Line('subpixel rect ' + Joined([DoubleBits(x1), DoubleBits(y1), DoubleBits(x2), DoubleBits(y2)]));
  NextCase;
  Line('subpixel snap ' + DoubleBits(TySubPixelSnap(3.25, 2, True)) + ' ' + DoubleBits(TySubPixelSnap(3.25, 3, False)));
end;

{ ---- 3. the built-in themes --------------------------------------------------------------------------- }

function FixedAccent: string;
begin
  Result := '#0A64C8';
end;

function FixedMode: string;
begin
  Result := 'light';
end;

procedure FnvAdd(var AHash: UInt64; const ALine: string);
var
  i: Integer;
begin
  for i := 1 to Length(ALine) do
    AHash := (AHash xor Ord(ALine[i])) * FnvPrime;
  AHash := (AHash xor 10) * FnvPrime;
end;

{ A line of the theme section: into the checksum, and printed when APrint. }
procedure ThemeLine(var AHash: UInt64; const S: string; APrint: Boolean);
var
  text: string;
begin
  text := Esc(S);
  FnvAdd(AHash, text);
  if APrint then
    Writeln(text);
end;

function HasDecimal(const S: string): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 2 to Length(S) - 1 do
    if (S[i] = '.') and (S[i - 1] >= '0') and (S[i - 1] <= '9') and (S[i + 1] >= '0') and (S[i + 1] <= '9') then
      Exit(True);
end;

function TokenText(AModel: TTyStyleModel; const APrefix, AKey: string): string;
var
  tok: string;
begin
  tok := '';
  Result := APrefix + ' ' + AKey;
  try
    tok := AModel.ResolveToken(AKey);
    Result := Result + ' tok=[' + tok + ']';
  except
    on E: Exception do Result := Result + ' tok raises ' + E.ClassName;
  end;
  try
    Result := Result + ' col=' + Hex8(AModel.ResolveColorToken(AKey, $DEADBEEF));
  except
    on E: Exception do Result := Result + ' col raises ' + E.ClassName;
  end;
  try
    Result := Result + ' met=' + I2S(AModel.ResolveMetric(AKey, -12345));
  except
    on E: Exception do Result := Result + ' met raises ' + E.ClassName;
  end;
  if HasDecimal(tok) then
    try
      Result := Result + ' dec=' + SingleBits(TyEvalFloat(tok, nil));
    except
      on E: Exception do Result := Result + ' dec raises ' + E.ClassName;
    end;
end;

function StyleText(const S: TTyStyleSet): string;
var
  p: TTyProp;
  i: Integer;
  bits, stops: string;
begin
  bits := '';
  for p := Low(TTyProp) to High(TTyProp) do
    if p in S.Present then
      bits := bits + '1'
    else
      bits := bits + '0';
  stops := '';
  for i := 0 to High(S.Background.GradStops) do
    stops := stops + Hex8(S.Background.GradStops[i].Color) + '@' + SingleBits(S.Background.GradStops[i].Pos) + ',';
  with S.Background do
    Result := 'present=' + bits + ' k=' + I2S(Ord(Kind)) + ' bg=' + Hex8(Color) + ' from=' + Hex8(GradFrom)
      + ' to=' + Hex8(GradTo) + ' stops=[' + stops + '] ga=' + SingleBits(GradAngleDeg)
      + ' img=[' + ImagePath + '] slice=' + I2S(SliceInsets.Left) + ',' + I2S(SliceInsets.Top) + ','
      + I2S(SliceInsets.Right) + ',' + I2S(SliceInsets.Bottom) + ' rep=' + B(SliceRepeat)
      + ' mode=' + I2S(Ord(ImageMode)) + ' blur=' + I2S(Blur) + ' glass=' + I2S(GlassBlur)
      + ' tint=' + Hex8(GlassTint);
  Result := Result + ' under=' + B(S.BackgroundUnderTitlebar) + ' wsh=' + B(S.WindowShadow)
    + ' tx=' + Hex8(S.TextColor) + ' bd=' + Hex8(S.BorderColor) + ' bw=' + I2S(S.BorderWidth)
    + ' bs=' + I2S(Ord(S.BorderStyle)) + ' rs=' + I2S(Ord(S.RenderStyle)) + ' br=' + I2S(S.BorderRadius)
    + ' corners=' + I2S(S.Radius.TL) + ',' + I2S(S.Radius.TR) + ',' + I2S(S.Radius.BR) + ',' + I2S(S.Radius.BL)
    + ' pad=' + I2S(S.Padding.Left) + ',' + I2S(S.Padding.Top) + ',' + I2S(S.Padding.Right) + ','
    + I2S(S.Padding.Bottom) + ' font=[' + S.FontName + '] fs=' + I2S(S.FontSize) + ' fw=' + I2S(S.FontWeight)
    + ' op=' + SingleBits(S.Opacity) + ' sh=' + Hex8(S.ShadowColor) + ' sb=' + I2S(S.ShadowBlur)
    + ' so=' + I2S(S.ShadowOffset.X) + ',' + I2S(S.ShadowOffset.Y) + ' oc=' + Hex8(S.OutlineColor)
    + ' ow=' + I2S(S.OutlineWidth) + ' oo=' + I2S(S.OutlineOffset);
end;

{ One theme in one mode: its token lines, its type key lines, then the summary. }
procedure ThemeMode(AModel: TTyStyleModel; const APrefix: string; APrint: Boolean);
var
  k: Integer;
  tokens, types: UInt64;
  st: TTyStyleSet;
begin
  tokens := FnvOffset;
  types := FnvOffset;
  for k := 0 to High(TyCatalogTokens) do
    ThemeLine(tokens, TokenText(AModel, APrefix, TyCatalogTokens[k]), APrint);
  for k := 0 to High(TyCatalogTypeKeys) do
    try
      st := AModel.ResolveStyle(TyCatalogTypeKeys[k], '', [tysHover]);
      ThemeLine(types, APrefix + ' ' + TyCatalogTypeKeys[k] + ' ' + StyleText(st), APrint);
    except
      on E: Exception do
        ThemeLine(types, APrefix + ' ' + TyCatalogTypeKeys[k] + ' raises ' + E.ClassName, APrint);
    end;
  Line('theme ' + APrefix + ' tokens ' + I2S(Length(TyCatalogTokens)) + ' ' + IntToHex(Int64(tokens), 16)
    + ' types ' + I2S(Length(TyCatalogTypeKeys)) + ' ' + IntToHex(Int64(types), 16));
end;

procedure SectionThemes;
var
  names, modes: TStringArray;
  i, m: Integer;
  model: TTyStyleModel;
  mode, def: string;
begin
  BeginSection('themes');
  names := TyBuiltinThemeNames;
  NextCase;
  Line('themes ' + I2S(Length(names)));
  for i := 0 to High(names) do
  begin
    NextCase;
    Line('name ' + names[i]);
    model := TTyStyleModel.Create;
    try
      try
        model.LoadFromCss(TyBuiltinThemeCss(names[i]));
      except
        on E: Exception do
        begin
          Raised(E);
          Continue;
        end;
      end;
      def := model.DefaultModeName;
      if def = '' then
        def := '-';
      modes := model.ModeNames;
      for m := -1 to High(modes) do
      begin
        if m >= 0 then
        begin
          model.SetMode(modes[m]);
          mode := modes[m];
        end
        else
          mode := '-';
        ThemeMode(model, names[i] + '/' + mode, GDetail or ((names[i] = 'default') and (mode = def)));
      end;
    finally
      model.Free;
    end;
  end;
end;

{ ---- 4. theme files --------------------------------------------------------------------------------- }

procedure ReportModel(AModel: TTyStyleModel);
begin
  try
    Line('var accent [' + AModel.RawVar('accent') + '] label [' + AModel.RawVar('label') + '] raw ['
      + AModel.RawVar('raw') + ']');
    Line('token label [' + AModel.ResolveToken('--label') + '] gap ' + I2S(AModel.ResolveMetric('--gap', -1))
      + ' ratio [' + AModel.ResolveToken('--ratio') + ']');
    Line('style ' + StyleText(AModel.ResolveStyle('TyButton', '', [])));
  except
    on E: Exception do Raised(E);
  end;
end;

{ A theme file: its text as a folder source reads it, then TTyStyleModel.LoadFromFile. @import is followed
  by the latter. With AInfo every line is informational. }
procedure FileCase(const AName: string; AInfo: Boolean);
var
  src: ITyThemeSource;
  model: TTyStyleModel;
  s: string;
begin
  NextCase;
  GInfo := AInfo;
  Line('file ' + AName);
  src := TTyThemeDirSource.Create(GFixtures + 'files');
  Line('found ' + B(src.ReadText(AName, s)));
  Line('text [' + s + ']');
  model := TTyStyleModel.Create;
  try
    try
      model.LoadFromFile(GFixtures + 'files' + PathDelim + AName);
      Line('loaded');
      ReportModel(model);
    except
      on E: Exception do Raised(E);
    end;
  finally
    model.Free;
  end;
end;

procedure SectionFiles;
const
  Compared: array[0..27] of string = ('lf.tycss', 'crlf.tycss', 'cr.tycss', 'mixed.tycss', 'no-final-newline.tycss',
    'final-cr.tycss', 'blank-lines.tycss', 'empty.tycss', 'only-newline.tycss', 'bom.tycss', 'bom-crlf.tycss',
    'bom-only.tycss', 'bom-twice.tycss', 'utf16le.tycss', 'utf16be.tycss', 'utf16le-only-bom.tycss',
    'utf16le-odd.tycss', 'nul-byte.tycss', 'non-ascii-selector.tycss', 'import-plain.tycss', 'import-bom.tycss',
    'import-cr.tycss', 'import-utf16.tycss', 'import-empty.tycss', 'import-sub.tycss', 'import-missing.tycss',
    'import-cycle-a.tycss', 'no-such-file.tycss');
  Informational: array[0..3] of string = ('invalid-utf8.tycss', 'unquoted-font.tycss', 'import-invalid.tycss',
    'import-unquoted.tycss');
var
  i: Integer;
begin
  BeginSection('files');
  for i := 0 to High(Compared) do
    FileCase(Compared[i], False);
  for i := 0 to High(Informational) do
    FileCase(Informational[i], True);
end;

{ ---- 4 and 5. theme sources ------------------------------------------------------------------------- }

procedure ManifestLine(const AManifest: TTyThemeManifest);
begin
  Line('manifest loaded=' + B(AManifest.Loaded) + ' name=[' + AManifest.Name + '] author=[' + AManifest.Author
    + '] version=[' + AManifest.Version + '] extends=[' + AManifest.Extends + '] entry=[' + AManifest.Entry
    + '] dual=' + B(AManifest.DualMode));
end;

procedure ReportSource(const ASource: ITyThemeSource);
var
  probes: array[0..13] of string;
  i: Integer;
  s, bytes: string;
  stm: TStream;
  b1: Byte;
  model: TTyStyleModel;
begin
  probes[0] := 'theme.json';
  probes[1] := 'theme.tycss';
  probes[2] := 'main.tycss';
  probes[3] := 'sub/notes.txt';
  probes[4] := 'SUB/NOTES.TXT';
  probes[5] := '/sub/notes.txt';
  probes[6] := 'sub\notes.txt';
  probes[7] := U([$5B50, $76EE, $5F55]) + '/' + U([$8D44, $6E90]) + '.txt';
  probes[8] := 'ab.txt';
  probes[9] := ' a b.txt';
  probes[10] := U([$00C9]) + '.txt';
  probes[11] := U([$00E9]) + '.txt';
  probes[12] := 'sub/';
  probes[13] := 'missing.txt';
  ManifestLine(ASource.Manifest);
  Line('rootname [' + ASource.RootName + '] assets [' + ASource.AssetBaseDir + ']');
  Line('rootcss [' + ASource.RootCss + ']');
  for i := 0 to High(probes) do
  begin
    Line('read [' + probes[i] + '] ' + B(ASource.ReadText(probes[i], s)) + ' [' + s + ']');
    if ASource.OpenAsset(probes[i], stm) then
      try
        bytes := '';
        while stm.Read(b1, 1) = 1 do
          bytes := bytes + IntToHex(b1, 2);
        Line('asset [' + probes[i] + '] ' + I2S(stm.Size) + ' ' + bytes);
      finally
        stm.Free;
      end;
  end;
  model := TTyStyleModel.Create;
  try
    try
      model.LoadFromSource(ASource);
      Line('loaded');
      ReportModel(model);
    except
      on E: Exception do Raised(E);
    end;
  finally
    model.Free;
  end;
end;

procedure BundleCase(const AName: string; AInfo: Boolean);
begin
  NextCase;
  GInfo := AInfo;
  Line('bundle ' + AName);
  try
    ReportSource(TTyThemeDirSource.Create(GFixtures + 'bundles' + PathDelim + AName));
  except
    on E: Exception do Raised(E);
  end;
end;

procedure ZipCase(const AName: string; AInfo: Boolean);
var
  src: ITyThemeSource;
begin
  NextCase;
  GInfo := AInfo;
  Line('zip ' + AName);
  src := nil;
  try
    src := TTyThemeZipSource.Create(GFixtures + 'zips' + PathDelim + AName + '.zip');
    Line('opened');
  except
    on E: Exception do Raised(E);
  end;
  if src <> nil then
    try
      ReportSource(src);
    except
      on E: Exception do Raised(E);
    end;
end;

procedure SectionManifests;

  procedure Parse(const AJson: string);
  begin
    NextCase;
    Line('json [' + AJson + ']');
    ManifestLine(TyParseThemeManifest(AJson, 'hint'));
  end;

  { A known class, and the only reason a theme's value is informational here: FPC 3.2.2's JSON scanner damages
    these escapes (a second escape loses bytes, a surrogate pair after one escape is dropped), and the port
    in delphi/fcl does not copy that defect (see delphi/README.md and group 7b of
    tyadvchart_fcl.jsonstr.inc). The input is compared. The manifest line, the theme's name in it, is
    informational and pinned per compiler, so a change on either side still fails. }
  procedure ParseKnownFpcDefect(const AJson: string);
  begin
    NextCase;
    Line('json [' + AJson + ']');
    GInfo := True;
    ManifestLine(TyParseThemeManifest(AJson, 'hint'));
    GInfo := False;
  end;

var
  zh: string;
begin
  BeginSection('manifests');
  zh := U([$6D4B, $8BD5]);
  Parse('{"name": "' + zh + '", "dualMode": true, "entry": "x.tycss"}');
  Parse('{"author": "' + zh + U([$1F600]) + '", "extends": "' + zh + '"}');
  Parse('{"name": "a\u6d4bb"}');
  Parse('{"entry": "  "}');
  Parse('[1]');
  Parse('nope');
  Parse('   ');
  Parse('');
  Parse(U([$FEFF]) + '{"name": "x"}');
  ParseKnownFpcDefect('{"name": "\u6d4b\u8bd5"}');
  ParseKnownFpcDefect('{"name": "\u6d4b\ud83d\ude00"}');
end;

procedure SectionBundles;
const
  Compared: array[0..9] of string = ('zh', 'bom', 'utf16', 'lines', 'no-manifest', 'bad-json', 'empty-json',
    'array-json', 'missing-entry', 'no-such-bundle');
var
  i: Integer;
begin
  BeginSection('bundles');
  for i := 0 to High(Compared) do
    BundleCase(Compared[i], False);
  BundleCase('invalid-json', True);
end;

procedure SectionZips;
const
  Compared: array[0..47] of string = ('stored', 'deflated', 'mixed-methods', 'zh-names', 'zh-names-no-flag',
    'no-manifest', 'bom', 'utf16', 'line-ends', 'bad-json', 'zero-length', 'comment', 'directories', 'attributes',
    'duplicate', 'case', 'spaces', 'backslash', 'zip64', 'not-a-zip', 'short', 'empty-file', 'empty-archive',
    'empty-archive-comment', 'junk-then-empty-archive', 'junk-before-archive', 'cut-in-directory', 'cut-in-data',
    'cut-in-end-record', 'bad-central-signature', 'bad-local-signature', 'bad-local-name-length', 'bad-offset',
    'bad-disk-count', 'bad-crc-local-deflated', 'bad-crc-central-deflated', 'bad-crc-stored', 'bad-data-stored',
    'bad-block-type', 'bad-data-deflated', 'bad-method', 'bad-method-central', 'flag-encrypted', 'flag-patch',
    'huge-stored-size', 'huge-zip64-size', 'negative-zip64-size', 'no-such-archive');
var
  i: Integer;
begin
  BeginSection('zips');
  for i := 0 to High(Compared) do
    ZipCase(Compared[i], False);
  ZipCase('invalid-utf8', True);
end;

{ ---- 6. add-ons ------------------------------------------------------------------------------------- }

{ IsWordCh is reached through TyCssVocabularyOf: it decides whether a 'Ty...' run stands on word
  boundaries, so a non-ASCII character next to the run keeps it from being a type key. }
procedure VocabularyCase(const ACss: string);
var
  v: TTyCssVocabulary;
begin
  NextCase;
  Line('css [' + ACss + ']');
  v := TyCssVocabularyOf(ACss);
  Line('tokens [' + Joined(v.Tokens) + ']');
  Line('keys [' + Joined(v.TypeKeys) + ']');
end;

function Listed(const AItems: array of string; const AItem: string): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to High(AItems) do
    if AItems[i] = AItem then
      Exit(True);
end;

procedure SectionAddOns;
var
  zh, css: string;
  model: TTyStyleModel;
begin
  BeginSection('addons');
  zh := U([$4E2D, $6587]);
  VocabularyCase('TyPlain { --tok-a: 1; --tok-b : 2; }');
  VocabularyCase(zh + 'TyAfterZh { } TyBeforeZh' + zh + ' { } ' + zh + ' TyAlone ' + zh);
  VocabularyCase('xTyNot { } TyYes-no { } _TyUnder { } TyDig1t { } Ty1 { } Tyx');
  VocabularyCase(U([$00E9]) + 'TyLatin ' + U([$0080]) + 'TyC1 ' + U([$07FF]) + 'Ty2B ' + U([$FFFD]) + 'TyRepl '
    + U([$FFFF]) + 'TyFFFF ' + U([$1F600]) + 'TyEmoji TyEnd' + U([$1F600]) + ' TyOk');
  VocabularyCase('/* TyComment ' + zh + ' */ TyAfterComment /* ' + zh + 'TyOpen');
  VocabularyCase('--a' + zh + ': 1; --b-' + zh + ': 2; --c' + #13#10 + ': 3; "' + zh + 'TyInString"');

  NextCase;
  css := ':root { --addon-zh: "' + ZhFont + '"; } /* ' + zh + ' */ TyAddOnQ { font-family: "' + ZhFont
    + '"; color: #123456; }';
  TyRegisterAddOnCss('addon-' + zh, css);
  try
    Line('names [' + Joined(TyAddOnNames) + ']');
    Line('text [' + TyAddOnCssOf('addon-' + zh) + ']');
    Line('in all keys ' + B(Listed(TyCatalogAllTypeKeys, 'TyAddOnQ')) + ' tokens '
      + B(Listed(TyCatalogAllTokens, '--addon-zh')));
    model := TTyStyleModel.Create;
    try
      Line('token [' + model.ResolveToken('--addon-zh') + ']');
      Line('style ' + StyleText(model.ResolveStyle('TyAddOnQ', '', [])));
    finally
      model.Free;
    end;
  finally
    TyUnregisterAddOnCss('addon-' + zh);
  end;
  Line('after [' + Joined(TyAddOnNames) + ']');

  NextCase;
  Line('refused');
  model := TTyStyleModel.Create;
  try
    try
      TyRegisterAddOnCss('bad', zh + ' { color: #000; }');
      Line('registered');
    except
      on E: Exception do Raised(E);
    end;
    Line('names [' + Joined(TyAddOnNames) + ']');
  finally
    model.Free;
  end;
end;

{ ---- 7. resource strings and date names --------------------------------------------------------------- }

procedure SectionStrings;
var
  fs: TFormatSettings;
  i: Integer;
  s: string;

  procedure Res(const AName, AValue: string);
  begin
    NextCase;
    Line(AName + ' [' + AValue + ']');
  end;

begin
  BeginSection('strings');
  Res('rsColorComboMore', rsColorComboMore);
  Res('rsDlgImgColAdd', rsDlgImgColAdd);
  Res('rsDlgImgColReplace', rsDlgImgColReplace);
  Res('rsDlgImgColRename', rsDlgImgColRename);
  Res('rsTySurfacePurpose', rsTySurfacePurpose);
  Res('rsCssImportMustPrecedeRules', rsCssImportMustPrecedeRules);
  Res('rsTyDateTimeNamesLang', rsTyDateTimeNamesLang);

  NextCase;
  Line('translated ' + B(TyDateTimeNamesTranslated));
  TyDateTimeNameSource := dnTranslation;
  fs := TyDateTimeNames;
  Line('translated ' + B(TyDateTimeNamesTranslated));
  s := '';
  for i := 1 to 12 do
    s := s + fs.LongMonthNames[i] + '/' + fs.ShortMonthNames[i] + ' ';
  Line('months ' + Trim(s));
  s := '';
  for i := 1 to 7 do
    s := s + fs.LongDayNames[i] + '/' + fs.ShortDayNames[i] + ' ';
  Line('days ' + Trim(s));

  NextCase;
  TyDateTimeNameSource := dnLocale;
  fs := TyDateTimeNames;
  Line('translated ' + B(TyDateTimeNamesTranslated));
  s := '';
  for i := 1 to 12 do
    s := s + fs.LongMonthNames[i] + '/' + fs.ShortMonthNames[i] + ' ';
  Line('months ' + Trim(s));
  s := '';
  for i := 1 to 7 do
    s := s + fs.LongDayNames[i] + '/' + fs.ShortDayNames[i] + ' ';
  Line('days ' + Trim(s));
  Line('separators [' + fs.DecimalSeparator + '] [' + fs.ThousandSeparator + '] [' + fs.DateSeparator + ']');
  TyDateTimeNameSource := dnAuto;
end;

{$IFDEF TY_PAINTERMATH}
{ ---- 8. the painter's arithmetic: tyControls.PainterMath ------------------------------------------------- }

{ Every input below is a multiple of 1/16, so that it is the same Double under every compiler; the outputs
  are summed up as FNV-1a 64 digests of their bit patterns, on informational lines. }

function Sixteenths(N: Integer): Double;
begin
  Result := N / 16;
end;

function DigestText(AHash: UInt64): string;
begin
  Result := IntToHex(Int64(AHash), 16);
end;

const
  BlurW = 13;
  BlurH = 9;
  { the deviations in quarters: the Gaussian kernel below 2, the three box blurs from 2, cells from 16 }
  BlurQuarters: array[0..7] of Integer = (2, 5, 7, 8, 13, 24, 70, 130);

{ ShadowBlur over a fixed 13 x 9 buffer of ink, with ShadowPad and ShadowCellSize of the same deviation. }
procedure SectionBlur;
var
  buf: array of Single;
  k, x, y, i: Integer;
  sigma: Double;
  h: UInt64;
begin
  BeginSection('blur');
  for k := 0 to High(BlurQuarters) do
  begin
    NextCase;
    sigma := BlurQuarters[k] / 4;
    SetLength(buf, 0);
    SetLength(buf, BlurW * BlurH);
    for y := 1 to BlurH - 2 do
      for x := 2 to BlurW - 3 do
        buf[y * BlurW + x] := ((x * 3 + y * 5) mod 9) / 8;
    Line('sigma ' + I2S(BlurQuarters[k]) + '/4 pad ' + I2S(ShadowPad(sigma)) + ' cell ' + I2S(ShadowCellSize(sigma)));
    ShadowBlur(buf, BlurW, BlurH, sigma);
    h := FnvOffset;
    for i := 0 to High(buf) do
      FnvAdd(h, SingleBits(buf[i]));
    Info('blur ' + DigestText(h) + ' centre ' + SingleBits(buf[(BlurH div 2) * BlurW + BlurW div 2]) + ' corner '
      + SingleBits(buf[0]));
  end;
end;

const
  { the 25 operators BlendOpOf knows, the default, and three spellings it must read or refuse: blanks and upper
    case are taken; a Kelvin sign for the k of darken is not a k (FPC's and Delphi's LowerCase both keep it) }
  BlendNames: array[0..25] of string = ('lighter', 'multiply', 'screen', 'overlay', 'darken', 'lighten',
    'color-dodge', 'color-burn', 'hard-light', 'soft-light', 'difference', 'exclusion', 'hue', 'saturation',
    'color', 'luminosity', 'source-in', 'source-out', 'source-atop', 'destination-over', 'destination-in',
    'destination-out', 'destination-atop', 'xor', 'copy', 'source-over');

{ One operator: its code and whether it clears outside the shape, as compared lines; then digests of the
  separable formula over an 11 x 11 grid of channels, of the non-separable one over 6 x 6 colours and of
  Porter-Duff's factors over 6 x 6 alphas, as an informational line. Each of the three runs for every operator,
  whichever of them the painter would call for it. }
procedure BlendCase(const AName: string);
const
  Channels: array[0..10] of Integer = (0, 1, 2, 4, 5, 8, 10, 12, 14, 15, 16);
  Colours: array[0..5, 0..2] of Integer = ((0, 0, 0), (16, 16, 16), (3, 6, 10), (14, 2, 5), (8, 8, 8),
    (12, 4, 16));
  Alphas: array[0..5] of Integer = (0, 2, 4, 8, 13, 16);
var
  op, i, j: Integer;
  hs, hn, hp: UInt64;
  red, green, blue, fa, fb: Double;
begin
  NextCase;
  op := BlendOpOf(AName);
  Line('mode [' + AName + '] op ' + I2S(op) + ' clears ' + B(BlendClearsOutside(op)));
  hs := FnvOffset;
  for i := 0 to High(Channels) do
    for j := 0 to High(Channels) do
      FnvAdd(hs, DoubleBits(BlendChannel(op, Sixteenths(Channels[i]), Sixteenths(Channels[j]))));
  hn := FnvOffset;
  for i := 0 to High(Colours) do
    for j := 0 to High(Colours) do
    begin
      BlendNonSeparable(op, Sixteenths(Colours[i, 0]), Sixteenths(Colours[i, 1]), Sixteenths(Colours[i, 2]),
        Sixteenths(Colours[j, 0]), Sixteenths(Colours[j, 1]), Sixteenths(Colours[j, 2]), red, green, blue);
      FnvAdd(hn, DoubleBits(red) + ' ' + DoubleBits(green) + ' ' + DoubleBits(blue));
    end;
  hp := FnvOffset;
  for i := 0 to High(Alphas) do
    for j := 0 to High(Alphas) do
    begin
      PorterDuffOf(op, Sixteenths(Alphas[i]), Sixteenths(Alphas[j]), fa, fb);
      FnvAdd(hp, DoubleBits(fa) + ' ' + DoubleBits(fb));
    end;
  Info('separable ' + DigestText(hs) + ' nonseparable ' + DigestText(hn) + ' porterduff ' + DigestText(hp));
end;

procedure SectionBlend;
var
  i: Integer;
begin
  BeginSection('blend');
  for i := 0 to High(BlendNames) do
    BlendCase(BlendNames[i]);
  BlendCase('  Soft-LIGHT ');
  BlendCase('DARKEN');
  BlendCase('dar' + U([$212A]) + 'en');
end;

const
  HairW = 32;
  HairH = 20;

{ HairSegment over a fresh 32 x 20 coverage: segments of AWidth sixteenths, each four sixteenths of
  coordinates (x0, y0, x1, y1), clipped to AClip; prints the pixels touched and a digest of their coverage. }
procedure HairCase(AWidth: Integer; const AClip: array of Integer; const ASegments: array of Integer);
var
  c: THairCtx;
  i: Integer;
  h: UInt64;
  sum: Int64;
begin
  NextCase;
  SetLength(GHairCov, 0);
  SetLength(GHairCov, HairW * HairH);
  SetLength(GHairTouched, 0);
  c.W := Sixteenths(AWidth);
  c.Bw := HairW;
  c.Clip.Left := AClip[0];
  c.Clip.Top := AClip[1];
  c.Clip.Right := AClip[2];
  c.Clip.Bottom := AClip[3];
  c.NTouched := 0;
  i := 0;
  while i + 3 <= High(ASegments) do
  begin
    HairSegment(c, Sixteenths(ASegments[i]), Sixteenths(ASegments[i + 1]), Sixteenths(ASegments[i + 2]),
      Sixteenths(ASegments[i + 3]));
    Inc(i, 4);
  end;
  h := FnvOffset;
  sum := 0;
  for i := 0 to c.NTouched - 1 do
  begin
    FnvAdd(h, I2S(GHairTouched[i]) + ' ' + I2S(GHairCov[GHairTouched[i]]));
    sum := sum + GHairCov[GHairTouched[i]];
  end;
  Line('segments ' + I2S(Length(ASegments) div 4) + ' width ' + I2S(AWidth) + '/16');
  Info('touched ' + I2S(c.NTouched) + ' coverage ' + IntToStr(sum) + ' ' + DigestText(h));
end;

procedure SectionHairline;
begin
  BeginSection('hairline');
  { along x, along y, a diagonal, a steep one, reversed }
  HairCase(16, [0, 0, HairW, HairH], [40, 56, 324, 56]);
  HairCase(16, [0, 0, HairW, HairH], [88, 16, 88, 252]);
  HairCase(16, [0, 0, HairW, HairH], [20, 28, 408, 290]);
  HairCase(8, [0, 0, HairW, HairH], [160, 8, 196, 312]);
  HairCase(16, [0, 0, HairW, HairH], [320, 160, 48, 64]);
  { wide, through a smaller clip from outside the bitmap }
  HairCase(22, [2, 1, 30, 18], [-80, 117, 640, 202]);
  { a closed star: crossings add up, and the coverage caps at 65535 }
  HairCase(20, [0, 0, HairW, HairH], [256, 32, 96, 288, 96, 288, 480, 112, 480, 112, 32, 112, 32, 112, 416, 288,
    416, 288, 256, 32, 256, 32, 256, 32]);
  { a point draws nothing; a segment that ends 1.3e8 px to the right is clipped }
  HairCase(16, [0, 0, HairW, HairH], [80, 80, 80, 80]);
  HairCase(16, [0, 0, HairW, HairH], [16, 16, MaxInt, 16]);
end;
{$ENDIF}

var
  i: Integer;
begin
  GFixtures := '';
  GDetail := False;
  for i := 1 to ParamCount do
    if ParamStr(i) = '--detail' then
      GDetail := True
    else
      GFixtures := IncludeTrailingPathDelimiter(ExpandFileName(ParamStr(i)));
  if GFixtures = '' then
  begin
    Writeln('usage: tyadvchart_core <fixture folder> [--detail]');
    Halt(2);
  end;
  { the theme "system" reads the operating system's accent colour: no line may depend on the machine }
  TySystemAccentHook := FixedAccent;
  TySystemModeHook := FixedMode;
  FixFormatSettings;
  SectionLexer;
  SectionValues;
  SectionThemes;
  SectionFiles;
  SectionManifests;
  SectionBundles;
  SectionZips;
  SectionAddOns;
  SectionStrings;
  {$IFDEF TY_PAINTERMATH}
  SectionBlur;
  SectionBlend;
  SectionHairline;
  {$ENDIF}
  Writeln('CORE TRANSCRIPT END');
end.
