{ The paint scenes: the same drawing through TTyPainter under FPC (TyControls' own painter on BGRABitmap)
  and under Delphi (delphi/painter: ports of BGRA's filler and pen for the shapes, GDI for the text),
  written out for scripts/delphi-probe.py --paint to compare.

      tyadvchart_paint scenes <output folder>
      tyadvchart_paint text <output folder>
      tyadvchart_paint --bench

  scenes draws every scene and writes <scene>.rgba for each into the folder: the width and the height as
  two little-endian 32-bit integers, then the pixels row by row from the top, each as red, green, blue,
  alpha (not premultiplied). It prints one line per scene ('scene <name> <width>x<height>'), and a line
  'scene <name> raises <class>: <message>' for a scene that raised, and ends with PAINT END.

  text writes text.txt into the folder: the text transcript (UTF-8, one answer per line): the text cases
  of the painter's text routines (tyadvchart_paint.textcases.inc, tyadvchart_paint.texttranscript.inc)
  with the measuring memo off on both sides (TyControls' memo collates its keys, a TyControls bug; the
  Delphi one compares them ordinally), then what the painter answers through its own members
  (tyadvchart_paint.api.inc). It prints 'text <n> lines' and ends with PAINT END.

  The two run in processes of their own, so neither depends on what the other measured: BGRA keeps the
  metric of the last 100 fonts (bgratext.pas GetLCLFontPixelMetric), and once it has thrown some out it
  inserts a new one where its search found the place before the throwing out, so a later lookup can find
  another font's metric (TextBaseline answered 15, then 57, for fonts whose baseline is 26 and 20, after
  more than 100 fonts had been measured). A BGRA bug; the scenes and the painter's own answers stay under
  100 fonts each, and the answers are taken before the text cases.

  With --bench it draws the seven workloads of tyadvchart_paint.bench.inc, 1200 x 800 each, three times
  to warm up and fifteen times measured, and prints 'bench <workload> <median ms>' for each, then BENCH
  END.

  FPC builds it with tyadvchart_paint.lpi (lazbuild with a private configuration that links TyControls,
  whose painter it draws with, and the chart's own units from source/ and source/lazarus/ for the large
  batches); dcc32 and dcc64 build this file with the probe's paths (delphi/painter, delphi/chart, the core
  copy). So the source is neutral: the only per-compiler parts are the uses clause, the names
  of the bitmap and pixel types (BGRABitmap's on FPC, tyControls.Bitmap's on Delphi), the four hooks of
  the text transcript whose first parameter differs (an LCL canvas or a BGRA bitmap on Lazarus, a
  TTyTextFont on Delphi), the encoding of a string from code points, and the writing of the transcript
  as UTF-8. Every scene and every workload is the same text for both.

  The scenes come from TyControls' tests (test.painter.vector, test.devicescale.painter at 2x), the
  chart's (canvasblend, shadows, linescanvas, textdash, multiline, fontstyle) and fill what those leave
  out (tyadvchart_paint.gaps.inc); the chart's large batches go through its Render
  (tyadvchart_paint.large.inc); each file says where. The probe checks that every member of the
  painter the chart uses, and every blend operator, is named in these sources.

  This file is ASCII: non-ASCII text is built from code points by U. }
program tyadvchart_paint;

{$IFDEF FPC}{$mode delphi}{$H+}{$ENDIF}
{$APPTYPE CONSOLE}
{$Q-}{$R-}

uses
  {$IFDEF FPC}
  Interfaces,
  {$ENDIF}
  Windows,
  SysUtils,
  Classes,
  Types,
  Math,
  {$IFDEF FPC}
  Graphics,
  BGRABitmap,
  BGRABitmapTypes,
  {$ELSE}
  System.UITypes,
  tyControls.Bitmap,
  tyControls.TextSource,
  tyControls.TextSource.Gdi,
  tyControls.PainterText,
  {$ENDIF}
  { the chart's large batches (tyadvchart_paint.large.inc), before the painter so that its names win }
  tyControls.AdvanceChart.Types,
  tyControls.AdvanceChart.Shape,
  tyControls.AdvanceChart.Paint,
  tyControls.AdvanceChart.Large,
  tyControls.AdvanceChart.Symbol,
  tyControls.AdvanceChart.Render,
  tyControls.Types,
  tyControls.Painter;

{$IFDEF FPC}
type
  TTyBitmap = TBGRABitmap;
  TTyPixel = TBGRAPixel;

const
  tydmSet = dmSet;
  tydmLinearBlend = dmLinearBlend;
{$ENDIF}

type
  TSceneProc = procedure(P: TTyPainter);
  { how a scene begins its painter }
  TSceneBegin = (sbOnScaled, sbPaint, sbOn, sbScaled);
  TScene = record
    Name: string;
    W, H: Integer;          // the layout size; the bitmap is Scale times it
    PPI, Scale: Integer;
    Ground: TTyColor;       // what the bitmap holds before the scene draws (0: transparent)
    Linear: Boolean;        // Canvas2D.linearBlend, as the chart sets it on every layer (TyCanvasBlend)
    Fast: Boolean;          // FastStrokes, as the chart sets it unless asked for exact rendering
    How: TSceneBegin;
    Proc: TSceneProc;
  end;

var
  GOut: string;
  GScenes: array of TScene;
  GPPI, GScale: Integer;
  GGround: TTyColor;
  GLinear, GFast: Boolean;
  GHow: TSceneBegin;
  { the files and pictures scenes share: a 16 x 16 checker as a BMP file, an 8 x 8 pattern tile }
  GCheckerFile: string;
  GTile: TTyBitmap;
  { the text transcript, and the API lines after it }
  GText: TStringList;

{ ---- strings ------------------------------------------------------------------------------------ }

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

{ 'Chinese' as the chart's labels write it: zhong wen (two ideographs) }
function ZhWord: string;
begin
  Result := U([$4E2D, $6587]);
end;

{ ---- pixels and bitmaps ------------------------------------------------------------------------- }

function Px(R, G, B, A: Byte): TTyPixel;
begin
  {$IFDEF FPC}
  Result := BGRA(R, G, B, A);
  {$ELSE}
  Result := TyPixel(R, G, B, A);
  {$ENDIF}
end;

function PxOf(C: TTyColor): TTyPixel;
begin
  Result := Px(TyRedOf(C), TyGreenOf(C), TyBlueOf(C), TyAlphaOf(C));
end;

{ A bitmap of AW x AH, every pixel AColor (0: transparent). }
function NewBitmap(AW, AH: Integer; AColor: TTyColor): TTyBitmap;
begin
  Result := TTyBitmap.Create(AW, AH, PxOf(AColor));
end;

{ The scene's raster as <name>.rgba (see the header). }
procedure Dump(B: TTyBitmap; const AName: string);
var
  fs: TFileStream;
  hdr: array[0..1] of LongInt;
  row: array of Byte;
  x, y: Integer;
  c: TTyPixel;
begin
  fs := TFileStream.Create(GOut + AName + '.rgba', fmCreate);
  try
    hdr[0] := B.Width;
    hdr[1] := B.Height;
    fs.WriteBuffer(hdr[0], SizeOf(hdr));
    SetLength(row, B.Width * 4);
    for y := 0 to B.Height - 1 do
    begin
      for x := 0 to B.Width - 1 do
      begin
        c := B.GetPixel(x, y);
        row[x * 4] := c.red;
        row[x * 4 + 1] := c.green;
        row[x * 4 + 2] := c.blue;
        row[x * 4 + 3] := c.alpha;
      end;
      if B.Width > 0 then
        fs.WriteBuffer(row[0], Length(row));
    end;
  finally
    fs.Free;
  end;
end;

{ A 16 x 16 checker of red and blue with a green 4 x 4 corner at its origin (test.painter.vector's
  WriteCheckerPng, as a 24-bit BMP: the Delphi side reads BMP until phase 3 brings PNG). Written by
  hand, so both sides read the same bytes. }
procedure WriteChecker(const AFile: string);
var
  fs: TFileStream;
  hdr: array[0..53] of Byte;
  row: array[0..47] of Byte;
  x, y, r, g, b: Integer;

  procedure Put32(AAt: Integer; AValue: LongInt);
  begin
    hdr[AAt] := AValue and $FF;
    hdr[AAt + 1] := (AValue shr 8) and $FF;
    hdr[AAt + 2] := (AValue shr 16) and $FF;
    hdr[AAt + 3] := (AValue shr 24) and $FF;
  end;

begin
  FillChar(hdr, SizeOf(hdr), 0);
  hdr[0] := Ord('B');
  hdr[1] := Ord('M');
  Put32(2, 54 + 16 * 48);
  Put32(10, 54);
  Put32(14, 40);
  Put32(18, 16);
  Put32(22, 16);
  hdr[26] := 1;
  hdr[28] := 24;
  Put32(34, 16 * 48);
  fs := TFileStream.Create(AFile, fmCreate);
  try
    fs.WriteBuffer(hdr[0], SizeOf(hdr));
    for y := 15 downto 0 do
    begin
      for x := 0 to 15 do
      begin
        if (x < 4) and (y < 4) then
        begin
          r := 0; g := 255; b := 0;
        end
        else if (x < 8) = (y < 8) then
        begin
          r := 255; g := 0; b := 0;
        end
        else
        begin
          r := 0; g := 0; b := 255;
        end;
        row[x * 3] := b;
        row[x * 3 + 1] := g;
        row[x * 3 + 2] := r;
      end;
      fs.WriteBuffer(row[0], SizeOf(row));
    end;
  finally
    fs.Free;
  end;
end;

{ test.devicescale.painter's PatternImage: an 8 x 8 checker with a gradient, so a tile a pixel off shows }
function MakeTile: TTyBitmap;
var
  x, y: Integer;
begin
  Result := NewBitmap(8, 8, 0);
  for y := 0 to 7 do
    for x := 0 to 7 do
      if (x + y) mod 2 = 0 then
        Result.SetPixel(x, y, Px(x * 30, 40, y * 30, 255))
      else
        Result.SetPixel(x, y, Px(250, 250 - x * 20, 30, 255));
end;

{ ---- the scene list ------------------------------------------------------------------------------ }

{ the settings the scenes added next get }
procedure Group(APPI, AScale: Integer; AGround: TTyColor; ALinear, AFast: Boolean;
  AHow: TSceneBegin = sbOnScaled);
begin
  GPPI := APPI;
  GScale := AScale;
  GGround := AGround;
  GLinear := ALinear;
  GFast := AFast;
  GHow := AHow;
end;

procedure Add(const AName: string; AW, AH: Integer; AProc: TSceneProc);
var
  n: Integer;
begin
  n := Length(GScenes);
  SetLength(GScenes, n + 1);
  GScenes[n].Name := AName;
  GScenes[n].W := AW;
  GScenes[n].H := AH;
  GScenes[n].PPI := GPPI;
  GScenes[n].Scale := GScale;
  GScenes[n].Ground := GGround;
  GScenes[n].Linear := GLinear;
  GScenes[n].Fast := GFast;
  GScenes[n].How := GHow;
  GScenes[n].Proc := AProc;
end;

{ a star path: AN points, outer radius AR, inner AI, the first point straight up (TyControls' StarPath) }
procedure StarAt(P: TTyPainter; ACX, ACY, AR, AI: Double; AN: Integer);
var
  k: Integer;
  a, r: Double;
begin
  for k := 0 to 2 * AN - 1 do
  begin
    a := -Pi / 2 + k * Pi / AN;
    if k mod 2 = 0 then r := AR else r := AI;
    if k = 0 then
      P.MoveTo(ACX + r * Cos(a), ACY + r * Sin(a))
    else
      P.LineTo(ACX + r * Cos(a), ACY + r * Sin(a));
  end;
  P.ClosePath;
end;

{ deterministic numbers in [0, 1) (a linear congruential generator; the global Random is BGRA's) }
var
  GLcg: LongWord;

function Lcg: Double;
begin
  GLcg := GLcg * 1664525 + 1013904223;
  Result := (GLcg shr 8) / 16777216;
end;

function Stop(APos: Double; AColor: TTyColor): TTyGradStop;
begin
  Result.Pos := APos;
  Result.Color := AColor;
end;

function SolidFill(AColor: TTyColor): TTyFill;
begin
  Result := Default(TTyFill);
  Result.Kind := tfkSolid;
  Result.Color := AColor;
end;

{$I tyadvchart_paint.vector.inc}
{$I tyadvchart_paint.scale.inc}
{$I tyadvchart_paint.chart.inc}
{$I tyadvchart_paint.gaps.inc}
{$I tyadvchart_paint.text.inc}
{$I tyadvchart_paint.large.inc}

procedure RunScene(const S: TScene);
var
  bmp: TTyBitmap;
  p: TTyPainter;
  sc: TTyCanvasScale;
begin
  sc.Scale := S.Scale;
  sc.DeviceUnits := False;
  bmp := nil;
  if S.How in [sbOnScaled, sbOn] then
    bmp := NewBitmap(S.W * S.Scale, S.H * S.Scale, S.Ground);
  p := TTyPainter.Create;
  try
    case S.How of
      sbOnScaled: p.BeginPaintOnScaled(nil, Rect(0, 0, S.W, S.H), S.PPI, bmp, sc);
      sbOn: p.BeginPaintOn(nil, Rect(0, 0, S.W, S.H), S.PPI, bmp);
      sbPaint: p.BeginPaint(nil, Rect(0, 0, S.W, S.H), S.PPI);
      sbScaled: p.BeginPaintScaled(nil, Rect(0, 0, S.W, S.H), S.PPI, sc);
    end;
    if (S.How in [sbPaint, sbScaled]) and (S.Ground <> 0) then
      p.Bitmap.Fill(PxOf(S.Ground));
    if S.Linear then
      p.Bitmap.Canvas2D.linearBlend := True;
    p.FastStrokes := S.Fast;
    S.Proc(p);
    { a painter's own layer goes with EndPaint: written before it }
    if S.How in [sbPaint, sbScaled] then
      Dump(p.Bitmap, S.Name);
    p.EndPaint;
    if bmp <> nil then
      Dump(bmp, S.Name);
  finally
    p.Free;
    bmp.Free;
  end;
end;

{ ---- the text transcript ------------------------------------------------------------------------ }

{$I tyadvchart_paint.textcases.inc}

{$IFDEF FPC}
var
  GCanvasBmp: TBitmap;
  GBgra: TBGRABitmap;

procedure TcWrapLines(const AText: string; AWidth, AFont, ASize, AWeight, APPI: Integer;
  ALines: TStrings);
begin
  TyConfigureMeasureFont(GCanvasBmp.Canvas, TextCaseFonts[AFont], ASize, AWeight, APPI);
  TyWrapTextCJK(AText, AWidth, GCanvasBmp.Canvas, ALines);
end;

function TcEllipsisFit(const AText: string; AWidth, AFont, ASize, AWeight, APPI: Integer): string;
begin
  TyConfigureTextFont(GBgra, TextCaseFonts[AFont], ASize, AWeight, APPI);
  Result := TyEllipsisFit(GBgra, AText, AWidth);
end;

function TcNaturalLineHeight(AFont, ASize, AWeight, APPI: Integer): Integer;
begin
  TyConfigureMeasureFont(GCanvasBmp.Canvas, TextCaseFonts[AFont], ASize, AWeight, APPI);
  Result := TyNaturalLineHeight(GCanvasBmp.Canvas);
end;
{$ELSE}
procedure TcWrapLines(const AText: string; AWidth, AFont, ASize, AWeight, APPI: Integer;
  ALines: TStrings);
begin
  TyWrapTextCJK(AText, AWidth, TyTextFontOf(TextCaseFonts[AFont], ASize, AWeight, APPI), ALines);
end;

function TcEllipsisFit(const AText: string; AWidth, AFont, ASize, AWeight, APPI: Integer): string;
begin
  Result := TyEllipsisFit(TyTextFontOf(TextCaseFonts[AFont], ASize, AWeight, APPI), AText, AWidth);
end;

function TcNaturalLineHeight(AFont, ASize, AWeight, APPI: Integer): Integer;
begin
  Result := TyNaturalLineHeight(TyTextFontOf(TextCaseFonts[AFont], ASize, AWeight, APPI));
end;
{$ENDIF}

{ TyFontStylesOf as bits: bold 1, italic 2, underline 4, strikeout 8 (the set type is the LCL's on
  Lazarus, System.UITypes' on Delphi: the same names) }
function TcStyleBits(AWeight: Integer): Integer;
var
  st: TFontStyles;
begin
  st := TyFontStylesOf(AWeight);
  Result := 0;
  if TFontStyle.fsBold in st then Result := Result or 1;
  if TFontStyle.fsItalic in st then Result := Result or 2;
  if TFontStyle.fsUnderline in st then Result := Result or 4;
  if TFontStyle.fsStrikeOut in st then Result := Result or 8;
end;

function TcWeightWithStyle(AWeight, AStyleBits: Integer): Integer;
var
  st: TFontStyles;
begin
  st := [];
  if AStyleBits and 1 <> 0 then Include(st, TFontStyle.fsBold);
  if AStyleBits and 2 <> 0 then Include(st, TFontStyle.fsItalic);
  if AStyleBits and 4 <> 0 then Include(st, TFontStyle.fsUnderline);
  if AStyleBits and 8 <> 0 then Include(st, TFontStyle.fsStrikeOut);
  Result := TyFontWeightWithStyle(AWeight, st);
end;

{$I tyadvchart_paint.texttranscript.inc}

{$I tyadvchart_paint.api.inc}

procedure SaveText(AList: TStringList; const AFile: string);
begin
  {$IFDEF FPC}
  AList.SaveToFile(AFile);
  {$ELSE}
  AList.WriteBOM := False;
  AList.SaveToFile(AFile, TEncoding.UTF8);
  {$ENDIF}
end;

{ ---- the workloads ------------------------------------------------------------------------------- }

function Ticks: Int64;
var
  t: Int64;
begin
  QueryPerformanceCounter(t);
  Result := t;
end;

function TickFrequency: Int64;
var
  f: Int64;
begin
  QueryPerformanceFrequency(f);
  Result := f;
end;

{$I tyadvchart_paint.bench.inc}

procedure FixFormatSettings;
begin
  FormatSettings.DecimalSeparator := '.';
  FormatSettings.ThousandSeparator := ',';
end;

procedure ListScenes;
begin
  Group(96, 1, 0, False, False);
  AddVectorScenes;
  AddScaleScenes;
  AddChartScenes;
  AddGapScenes;
  AddTextScenes;
  AddLargeScenes;
end;

procedure RunScenes;
var
  i: Integer;
begin
  GCheckerFile := GOut + 'checker.bmp';
  WriteChecker(GCheckerFile);
  GTile := MakeTile;
  try
    { the memo off on both sides (see the header) }
    TyTextMeasureCacheEnabled := False;
    ListScenes;
    for i := 0 to High(GScenes) do
    begin
      try
        RunScene(GScenes[i]);
        Writeln('scene ', GScenes[i].Name, ' ', GScenes[i].W * GScenes[i].Scale, 'x',
          GScenes[i].H * GScenes[i].Scale);
      except
        on E: Exception do
          Writeln('scene ', GScenes[i].Name, ' raises ', E.ClassName, ': ', E.Message);
      end;
    end;
  finally
    GTile.Free;
  end;
end;

procedure RunText;
var
  api: TStringList;
begin
  api := TStringList.Create;
  GText := TStringList.Create;
  try
    { the memo off on both sides (see the header); the painter's own answers first (see the header) }
    TyTextMeasureCacheEnabled := False;
    ApiTranscript(api);
    TcRun(GText);
    GText.AddStrings(api);
    SaveText(GText, GOut + 'text.txt');
    Writeln('text ', GText.Count, ' lines');
  finally
    GText.Free;
    api.Free;
  end;
end;

begin
  try
    FixFormatSettings;
    {$IFDEF FPC}
    GCanvasBmp := TBitmap.Create;
    GCanvasBmp.SetSize(1, 1);
    GBgra := TBGRABitmap.Create(1, 1);
    {$ENDIF}
    if (ParamCount = 1) and (ParamStr(1) = '--bench') then
    begin
      RunBench;
      Writeln('BENCH END');
    end
    else if (ParamCount = 2) and ((ParamStr(1) = 'scenes') or (ParamStr(1) = 'text')) then
    begin
      GOut := IncludeTrailingPathDelimiter(ExpandFileName(ParamStr(2)));
      if ParamStr(1) = 'scenes' then RunScenes else RunText;
      Writeln('PAINT END');
    end
    else
    begin
      Writeln('usage: tyadvchart_paint scenes <output folder> | text <output folder> | --bench');
      Halt(2);
    end;
  except
    on E: Exception do
    begin
      Writeln('EXCEPTION ', E.ClassName, ': ', E.Message);
      Halt(1);
    end;
  end;
end.
