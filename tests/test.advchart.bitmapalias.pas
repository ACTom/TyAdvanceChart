unit test.advchart.bitmapalias;
{$mode objfpc}{$H+}
{ THE CHART'S NEUTRAL BITMAP NAMES ARE BGRABITMAP'S OWN ON LAZARUS [Delphi
  phase 2, step 4].

  The chart names its bitmap and pixel types, its draw modes and the text
  layout through tyControls.Bitmap, so that a Delphi painter can stand behind
  the same names. On Lazarus that unit is aliases and nothing else: the same
  types (the same type information), the same constant values, the same
  pixels. A host that wrote its OnResolveImage handler with TBGRABitmap keeps
  it: the handler below is assigned to the chart's event -- that it compiles
  is the proof -- and the chart calls it and draws the bitmap it answers. The
  event's type information still names the parameter's type TBGRABitmap, the
  name the form designer matches a handler by. }
interface
uses Classes, SysUtils, TypInfo, fpcunit, testregistry, Graphics, Forms,
     BGRABitmap, BGRABitmapTypes, tyControls.Bitmap,
     tyControls.Controller, tyControls.AdvanceChart;
type
  TAdvChartBitmapAliasTest = class(TTestCase)
  private
    FAsked: TStringList;
    procedure Resolve(Sender: TObject; const AUrl: string; var AImage: TBGRABitmap);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheTypesAreBgraBitmaps;
    procedure TestTheDrawModesAreBgras;
    procedure TestTheTextLayoutIsTheLcls;
    procedure TestThePixelsAreBgras;
    procedure TestAHandlerWrittenWithTBGRABitmapIsTheChartsEvent;
  end;

implementation

procedure TAdvChartBitmapAliasTest.SetUp;
begin
  inherited SetUp;
  FAsked := TStringList.Create;
end;

procedure TAdvChartBitmapAliasTest.TearDown;
begin
  FAsked.Free;
  inherited TearDown;
end;

procedure TAdvChartBitmapAliasTest.Resolve(Sender: TObject; const AUrl: string;
  var AImage: TBGRABitmap);
begin
  FAsked.Add(AUrl);
  AImage := TBGRABitmap.Create(10, 10, BGRA(255, 0, 0, 255));
end;

procedure TAdvChartBitmapAliasTest.TestTheTypesAreBgraBitmaps;
begin
  AssertTrue('TTyBitmap is TBGRABitmap', TypeInfo(TTyBitmap) = TypeInfo(TBGRABitmap));
  AssertTrue('TTyPixel is TBGRAPixel', TypeInfo(TTyPixel) = TypeInfo(TBGRAPixel));
  AssertTrue('TTyDrawMode is TDrawMode', TypeInfo(TTyDrawMode) = TypeInfo(TDrawMode));
  AssertEquals('PTyPixel points at a TBGRAPixel', SizeOf(TBGRAPixel), SizeOf(PTyPixel(nil)^));
  AssertTrue('a TTyBitmap is a TBGRABitmap', TTyBitmap.ClassType = TBGRABitmap);
end;

procedure TAdvChartBitmapAliasTest.TestTheDrawModesAreBgras;
begin
  AssertTrue('tydmSet', tydmSet = dmSet);
  AssertTrue('tydmLinearBlend', tydmLinearBlend = dmLinearBlend);
end;

procedure TAdvChartBitmapAliasTest.TestTheTextLayoutIsTheLcls;
begin
  AssertTrue('TTextLayout is the LCL''s',
    TypeInfo(tyControls.Bitmap.TTextLayout) = TypeInfo(Graphics.TTextLayout));
  AssertTrue('tlTop', tyControls.Bitmap.tlTop = Graphics.tlTop);
  AssertTrue('tlCenter', tyControls.Bitmap.tlCenter = Graphics.tlCenter);
  AssertTrue('tlBottom', tyControls.Bitmap.tlBottom = Graphics.tlBottom);
end;

procedure TAdvChartBitmapAliasTest.TestThePixelsAreBgras;
var
  a, b: TBGRAPixel;
begin
  AssertTrue('TyPixelTransparent, byte for byte',
    CompareMem(@TyPixelTransparent, @BGRAPixelTransparent, SizeOf(TBGRAPixel)));
  AssertTrue('TyPixelBlack, byte for byte',
    CompareMem(@TyPixelBlack, @BGRABlack, SizeOf(TBGRAPixel)));
  a := TyPixel(1, 2, 3, 4);
  b := BGRA(1, 2, 3, 4);
  AssertTrue('TyPixel(1, 2, 3, 4) is BGRA(1, 2, 3, 4), byte for byte',
    CompareMem(@a, @b, SizeOf(TBGRAPixel)));
end;

{ the type name the RTTI of a method type records for its parameter AParam
  (FPC's layout: per parameter its flags, its name, its type's name) }
function ParamTypeName(AInfo: PTypeInfo; const AParam: string): string;
var
  td: PTypeData;
  p: PByte;
  i: Integer;
  nm, tn: ShortString;
begin
  Result := '';
  td := GetTypeData(AInfo);
  p := PByte(@td^.ParamList[0]);
  for i := 0 to td^.ParamCount - 1 do
  begin
    Inc(p, SizeOf(TParamFlags));
    nm := PShortString(p)^;
    Inc(p, Length(nm) + 1);
    tn := PShortString(p)^;
    Inc(p, Length(tn) + 1);
    if SameText(nm, AParam) then
      Exit(tn);
  end;
end;

procedure TAdvChartBitmapAliasTest.TestAHandlerWrittenWithTBGRABitmapIsTheChartsEvent;
const
  cImage = '{"animation": false, "graphic": [{"type": "image", "left": 20, "top": 20,'
    + ' "style": {"image": "http://example.invalid/red.png", "width": 40, "height": 40}}]}';
var
  form: TForm;
  ctl: TTyStyleController;
  chart: TTyAdvanceChart;
  bmp: TTyBitmap;
  px: TBGRAPixel;
begin
  AssertEquals('the event''s RTTI names TBGRABitmap', 'TBGRABitmap',
    ParamTypeName(TypeInfo(TTyChartResolveImageEvent), 'AImage'));
  form := TForm.CreateNew(nil);
  ctl := TTyStyleController.Create(nil);
  try
    ctl.Mode := 'light';
    ctl.ThemeName := 'default';
    chart := TTyAdvanceChart.Create(form);
    chart.Parent := form;
    chart.Controller := ctl;
    chart.AnimationMode := camOff;
    chart.SetBounds(0, 0, 100, 100);
    chart.OnResolveImage := @Resolve;
    chart.Option := cImage;
    AssertEquals('the option parses', '', chart.OptionError);
    bmp := chart.RenderToBitmap('');
    try
      px := bmp.GetPixel(40, 40);
    finally
      bmp.Free;
    end;
    AssertEquals('the handler was asked once', 1, FAsked.Count);
    AssertEquals('by the URL', 'http://example.invalid/red.png', FAsked[0]);
    AssertEquals('its bitmap drawn: red', 255, Integer(px.red));
    AssertEquals('its bitmap drawn: not green', 0, Integer(px.green));
  finally
    form.Free;
    ctl.Free;
  end;
end;

initialization
  RegisterTest(TAdvChartBitmapAliasTest);
end.
