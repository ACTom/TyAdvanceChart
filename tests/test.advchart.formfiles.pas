unit test.advchart.formfiles;
{$mode objfpc}{$H+}

{ A form file saved before phase 1 of the Delphi port still loads.

  The repository's one form file is the example's, examples/advchart/umain.lfm, and building
  the example does not parse it. Here it is read the way the LCL reads a form: the text turned
  into the binary form, then a TReader reads it into a form made with CreateNew. Every class the
  file names must be found among the classes below, and every property it sets must exist on
  the class it is set on; either missing fails the read. Event handler names are let through
  (the form here has no methods). The second test renames one property and expects the read to
  fail, so the first one cannot pass by reading nothing.

  CFormClasses mirrors the classes umain.lfm names: a new class in that form must be added there.

  The form holds a TSynEdit and its highlighter, so the test runner requires SynEdit, as the
  example does. }

interface

uses
  Classes, SysUtils, fpcunit, testregistry, LResources, Controls, Forms, ExtCtrls,
  SynEdit, SynHighlighterJScript,
  tyControls.Form, tyControls.FormSurface, tyControls.Button, tyControls.ComboBox,
  tyControls.ToggleSwitch, tyControls.TyLabel, tyControls.ListBox, tyControls.TabSet,
  tyControls.AdvanceChart,
  test.support.rtl;

type
  TAdvChartFormFileTest = class(TTestCase)
  private
    FHandlers: TStringList;
    procedure FindMethod(AReader: TReader; const AMethodName: string; var AAddress: CodePointer;
      var AError: Boolean);
    procedure FindComponentClass(AReader: TReader; const AClassName: string;
      var AComponentClass: TComponentClass);
    procedure ReadForm(const AText: string; AForm: TForm);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheExampleFormLoads;
    procedure TestAnUnknownPropertyFails;
  end;

implementation

const
  { the classes umain.lfm names, but its own form's: TyControls', the chart's, the LCL's and SynEdit's }
  CFormClasses: array[0..11] of TComponentClass = (
    { the example's form still uses TTyFormSurface, which TyControls has deprecated }
    {$PUSH}{$WARN 5066 OFF}
    TTyFormSurface,
    {$POP}
    TTyTitleBar, TTyToggleSwitch, TTyComboBox, TTyTabSet, TTyListBox, TSynEdit, TSynJScriptSyn,
    TTyButton, TTyAdvanceChart, TTyLabel, TTimer);

function ExampleFormFile: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'examples' + PathDelim + 'advchart'
    + PathDelim + 'umain.lfm';
end;

{ how many lines of AText start, after their indent, with APrefix }
function CountLinesStarting(const AText, APrefix: string): Integer;
var
  lines: TStringList;
  i: Integer;
begin
  Result := 0;
  lines := TStringList.Create;
  try
    lines.Text := AText;
    for i := 0 to lines.Count - 1 do
      if Pos(APrefix, TrimLeft(lines[i])) = 1 then
        Inc(Result);
  finally
    lines.Free;
  end;
end;

procedure TAdvChartFormFileTest.SetUp;
begin
  FHandlers := TStringList.Create;
end;

procedure TAdvChartFormFileTest.TearDown;
begin
  FreeAndNil(FHandlers);
end;

procedure TAdvChartFormFileTest.FindMethod(AReader: TReader; const AMethodName: string;
  var AAddress: CodePointer; var AError: Boolean);
begin
  FHandlers.Add(AMethodName);
  AError := False;
end;

procedure TAdvChartFormFileTest.FindComponentClass(AReader: TReader; const AClassName: string;
  var AComponentClass: TComponentClass);
var
  i: Integer;
begin
  for i := Low(CFormClasses) to High(CFormClasses) do
    if CFormClasses[i].ClassNameIs(AClassName) then
    begin
      AComponentClass := CFormClasses[i];
      Exit;
    end;
end;

procedure TAdvChartFormFileTest.ReadForm(const AText: string; AForm: TForm);
var
  src: TStringStream;
  bin: TMemoryStream;
  reader: TReader;
begin
  src := TStringStream.Create(AText);
  bin := TMemoryStream.Create;
  try
    LRSObjectTextToBinary(src, bin);
    bin.Position := 0;
    reader := TReader.Create(bin, 4096);
    try
      reader.OnFindMethod := @FindMethod;
      reader.OnFindComponentClass := @FindComponentClass;
      reader.ReadRootComponent(AForm);
    finally
      reader.Free;
    end;
  finally
    bin.Free;
    src.Free;
  end;
end;

procedure TAdvChartFormFileTest.TestTheExampleFormLoads;
var
  text: string;
  form: TTyForm;
begin
  text := TyTestReadText(ExampleFormFile);
  form := TTyForm.CreateNew(nil);
  try
    ReadForm(text, form);
    AssertEquals('every object in the file is made, owned by the form',
      CountLinesStarting(text, 'object ') - 1, form.ComponentCount);
    AssertTrue('the chart is a TTyAdvanceChart', form.FindComponent('Chart') is TTyAdvanceChart);
    AssertTrue('the chart sits on the surface',
      TControl(form.FindComponent('Chart')).Parent = form.FindComponent('Surface'));
    AssertEquals('a property of a control two levels down', 'Dark',
      TTyToggleSwitch(form.FindComponent('DarkSwitch')).Caption);
    AssertTrue('the form''s TitleBar reference is resolved',
      form.TitleBar = form.FindComponent('TitleBar1'));
    AssertTrue('the editor''s Highlighter reference is resolved',
      TSynEdit(form.FindComponent('OptionEdit')).Highlighter = form.FindComponent('JsonHighlighter'));
    AssertEquals('every event handler name in the file was let through',
      CountLinesStarting(text, 'On'), FHandlers.Count);
  finally
    form.Free;
  end;
end;

procedure TAdvChartFormFileTest.TestAnUnknownPropertyFails;
const
  CProperty = 'MultiLine = True';
  CRenamed = 'MultiLines = True';
var
  text, msg: string;
  form: TTyForm;
begin
  text := TyTestReadText(ExampleFormFile);
  AssertEquals('the property renamed is set once in the file', 1,
    CountLinesStarting(text, CProperty));
  text := StringReplace(text, CProperty, CRenamed, []);
  msg := '';
  form := TTyForm.CreateNew(nil);
  try
    try
      ReadForm(text, form);
    except
      on E: EReadError do
        msg := E.Message;
    end;
  finally
    form.Free;
  end;
  AssertTrue('a property TTyTabSet does not have fails the read', msg <> '');
  AssertTrue('the failure names the property: ' + msg, Pos('MultiLines', msg) > 0);
end;

initialization
  RegisterTest(TAdvChartFormFileTest);
end.
