{ The conversions between numbers and text that the FCL ports in delphi/fcl make where FPC's units call
  Str, Val, FloatToStr, TryStrToFloat or StrToBool: every conversion between a floating-point number and
  text the ports make goes through these routines, and so does StrToBool. Delphi only (Lazarus builds with
  FPC's own units, which call those routines themselves).

  The bodies are FPC 3.2.2's own conversions as source/tyControls.NumberText.pas ports them, so that the
  ports read and print what FPC's units read and print, bit for bit; where FPC reads or prints with the
  current locale, these take FormatSettings' separators, as FPC takes its own. The ports call that unit's
  readers of integers (TyStrToInt, TyTextToInt64, ...) themselves. delphi/tests/tyadvchart_fcl.dpr's
  jsonnum section compares the results of FPC, dcc32 and dcc64. }
unit tyfclnum;

interface

{ what FPC's Val(S, AValue, Code) gives for a Double, Code = 0: the text of a JSON number -> Double;
  False when S is not a number (AValue is then +0, as Val leaves it) }
function TyFclTextToFloat(const S: string; out AValue: Double): Boolean;
{ what FPC's TryStrToFloat(S, AValue) gives: the text read with the current locale's decimal and
  thousand separators }
function TyFclLocaleTextToFloat(const S: string; out AValue: Double): Boolean;
{ what FPC's Str(AValue, S) gives for a Double, less the blank it puts before a value that is not
  negative (FPC's TJSONFloatNumber.GetAsString deletes it): 17 significant digits, 'E', a sign, three
  exponent digits; 'Nan', '+Inf', '-Inf' right-aligned in 23 characters (Str's field of 24, less that
  blank) }
function TyFclFloatToText(AValue: Double): string;
{ what FPC's FloatToStr(AValue) gives: the current locale's decimal separator }
function TyFclFloatToStr(AValue: Double): string;
{ what FPC's StrToBool(S) gives: TryStrToBool with the current locale's separators, and where that fails
  EConvertError with FPC 3.2.2's message, '"<S>" is not a valid boolean.' }
function TyFclStrToBool(const S: string): Boolean;

implementation

uses
  SysUtils, tyControls.NumberText;

const
  // FPC 3.2.2, rtl/objpas/sysconst.pp line 68: SInvalidBoolean
  cInvalidBoolean = '"%s" is not a valid boolean.';

function TyFclTextToFloat(const S: string; out AValue: Double): Boolean;
begin
  Result := TyValFloat(S, AValue) = 0;
end;

function TyFclLocaleTextToFloat(const S: string; out AValue: Double): Boolean;
begin
  Result := TyTextToFloat(S, AValue, FormatSettings.DecimalSeparator, FormatSettings.ThousandSeparator);
end;

function TyFclFloatToText(AValue: Double): string;
begin
  Result := TyStrFloat(AValue);
  if (Result <> '') and (Result[1] = ' ') then
    Delete(Result, 1, 1);
end;

function TyFclFloatToStr(AValue: Double): string;
begin
  Result := TyFloatToStr(AValue, FormatSettings.DecimalSeparator);
end;

function TyFclStrToBool(const S: string): Boolean;
begin
  if not TyTextToBool(S, Result, FormatSettings.DecimalSeparator, FormatSettings.ThousandSeparator) then
    raise EConvertError.CreateFmt(cInvalidBoolean, [S]);
end;

end.
