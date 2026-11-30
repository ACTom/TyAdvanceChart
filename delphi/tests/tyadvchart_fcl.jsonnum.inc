(* Section jsonnum: JSON numbers. Cases 1-79 read a literal with GetJSON (25-27 make their number with
  TJSONFloatNumber.Create instead) and print the same six lines: 'input', 'type' (the NumberType, or
  the exception), 'bits' (the 64 bits of AsFloat in hexadecimal), 'asjson', 'asstring', and 'roundtrip
  same' or 'roundtrip changed': whether the 64 bits of AsFloat survive AsJSON -> GetJSON -> AsFloat
  (an exception on the way counts as changed; '-' when the input raised).

  No line of this section is informational: the JSON ports read and write numbers with FPC's own
  conversions (delphi/fcl/tyfclnum.pas and source/tyControls.NumberText.pas), so dcc32 and dcc64 must
  print every line as FPC does, the float text, the bits and the out-of-range literals included.
  - 1-9: plain literals ('-0.0' among them).
  - 10-24: 1e999 and -1e999 (out of range: FPC reads them as +Inf and -Inf), 1e-999, the smallest
    subnormal, the largest Double, 18 digits, 2^53 + 1, the halfway and the hard cases of rounding.
  - 25-27: TJSONFloatNumber.Create(1/3), Create(NaN), Create(Infinity).
  - 28-67: 40 number literals of the gallery's option texts (examples/advchart/gallery/*.json in
    file-name order, from each file the first literal with a '.' not taken before).
  - 68-73: more out-of-range literals (1e309, 2e308, 1e400, -1e400, 1.8e308, 1e4000).
  - 74: 123456789012345678901234567890, an integer literal beyond QWord, which is read as a float.
  - 75-76: -1e309, and the largest subnormal.
  - 77-79: number literals of 255, 256 and 300 characters. FPC's Val reads at most 255 characters
    (code 256 beyond), so FPC's reader reads the first as a float and raises EJSONParser for the
    others.
  - 80-88: texts set as the AsString of each kind of number and read by a TJSONString's conversions,
    one line each, or the exception: 'setfloat', 'setinteger', 'setint64' and 'setqword' (the AsString
    of a TJSONFloatNumber, TJSONIntegerNumber, TJSONInt64Number and TJSONQWordNumber, then the 64 bits
    of its AsFloat or its integer), and 'asfloat' (the 64 bits), 'asinteger', 'asint64', 'asqword'
    and 'asboolean' of a TJSONString that holds the text. 80-82: the texts of 77-79. 83-88: '%101',
    '&17', '2147483648', '<tab>7', '7<LF>' and 'e5', shapes where FPC's conversions, built on Val,
    and Delphi's RTL do not agree. 'Nan' is left out: as a Boolean FPC raises EInvalidOp (invalid
    operations unmasked) and Delphi gives True, the plan's decision; the number transcript
    (tyadvchart_num.int.inc) pins that difference. *)

const
  cJsonNumPlain: array[0..8] of string = (
    '0.5', '1.5', '-2.25', '1e3', '1E+2', '0.1', '3.14', '-0.0', '1e0');
  { the first two are out of range }
  cJsonNumEdge: array[0..14] of string = (
    '1e999', '-1e999', '1e-999', '5e-324', '1.7976931348623157e308', '0.1e-5', '123456789012345678',
    '0.30000000000000004', '9007199254740993', '1.0000000000000002', '2.2250738585072014e-308', '4.35',
    '1e21', '1e22', '1e23');
  cJsonNumGallery: array[0..39] of string = (
    '0.6', '0.3', '144.79460245155357', '0.8', '7.557373003909573', '-8.901463875624668', '1.13', '0.5', '8.3',
    '-0.07', '1.2', '2.4', '917.54', '44.63431373', '45.12972', '39.54', '44.61', '43.36', '40.91', '36.58',
    '24.384', '37.67568', '25.8', '42.97564103', '48.6', '37.41086957', '29.93047652', '44.75', '45.21',
    '70.9124', '71.3262', '72.6', '71.3', '71.7', '55.21862745', '73.1', '60.51078431', '64.998', '66.336',
    '69.134');
  cJsonNumOutOfRange: array[0..5] of string = (
    '1e309', '2e308', '1e400', '-1e400', '1.8e308', '1e4000');
  cJsonNumBeyondQWord = '123456789012345678901234567890';
  cJsonNumMore: array[0..1] of string = (
    '-1e309', '2.2250738585072009e-308');
  cJsonNumShapes: array[0..5] of string = (
    '%101', '&17', '2147483648', #9'7', '7'#10, 'e5');

{ The long number texts of 77-82: '1' and 254 zeros (255 characters), '1' and 255 zeros (256), '0.',
  297 zeros and '1' (300). }
function JsonNumLongText(AIndex: Integer): string;
begin
  case AIndex of
    0: Result := '1' + StringOfChar('0', 254);
    1: Result := '1' + StringOfChar('0', 255);
  else
    Result := '0.' + StringOfChar('0', 297) + '1';
  end;
end;

function JsonNumBits(AValue: Double): string;
var
  i: Int64;
begin
  Move(AValue, i, SizeOf(i));
  Result := IntToHex(i, 16);
end;

function JsonNumTypeName(D: TJSONData): string;
begin
  if D.JSONType <> jtNumber then
    Result := 'not a number'
  else
    case TJSONNumber(D).NumberType of
      ntFloat: Result := 'float';
      ntInteger: Result := 'int';
      ntInt64: Result := 'int64';
      ntQWord: Result := 'qword';
    else
      Result := 'unknown';
    end;
end;

{ Whether the 64 bits of D.AsFloat survive AsJSON -> GetJSON -> AsFloat; an exception counts as not. }
function JsonNumRoundTrip(D: TJSONData): Boolean;
var
  e: TJSONData;
begin
  try
    e := GetJSON(Trim(D.AsJSON));
    try
      Result := JsonNumBits(e.AsFloat) = JsonNumBits(D.AsFloat);
    finally
      e.Free;
    end;
  except
    Result := False;
  end;
end;

{ bits, asjson, asstring and roundtrip of D. }
procedure JsonNumLines(D: TJSONData);
begin
  try
    Line('bits ' + JsonNumBits(D.AsFloat));
  except
    on E: Exception do Raised(E);
  end;
  try
    Line('asjson ' + Esc(D.AsJSON));
  except
    on E: Exception do Raised(E);
  end;
  try
    Line('asstring ' + Esc(D.AsString));
  except
    on E: Exception do Raised(E);
  end;
  if JsonNumRoundTrip(D) then
    Line('roundtrip same')
  else
    Line('roundtrip changed');
end;

{ One literal, read by GetJSON. }
procedure JsonNumCase(const AText: string);
var
  d: TJSONData;
begin
  NextCase;
  Line('input ' + Esc(AText));
  try
    d := GetJSON(AText);
  except
    on E: Exception do
    begin
      Raised(E);
      Line('bits -');
      Line('asjson -');
      Line('asstring -');
      Line('roundtrip -');
      Exit;
    end;
  end;
  try
    Line('type ' + JsonNumTypeName(d));
    JsonNumLines(d);
  finally
    d.Free;
  end;
end;

procedure JsonNumObjectCase(const AWhat: string; D: TJSONData);
begin
  NextCase;
  try
    Line('input ' + AWhat);
    Line('type ' + JsonNumTypeName(D));
    JsonNumLines(D);
  finally
    D.Free;
  end;
end;

{ D's AsString set to AText: ALabel and the 64 bits of D's AsFloat (a float) or its integer, or the
  exception. Frees D. }
procedure JsonNumSetLine(const ALabel: string; D: TJSONNumber; const AText: string);
begin
  try
    try
      D.AsString := AText;
      case D.NumberType of
        ntFloat: Line(ALabel + ' ' + JsonNumBits(D.AsFloat));
        ntQWord: Line(ALabel + ' ' + UIntToStr(D.AsQWord));
      else
        Line(ALabel + ' ' + IntToStr(D.AsInt64));
      end;
    except
      on E: Exception do Line(ALabel + ' raises ' + E.ClassName);
    end;
  finally
    D.Free;
  end;
end;

{ AText set as the AsString of each kind of number, and read by a TJSONString's conversions. }
procedure JsonNumTextCase(const AText: string);
var
  s: TJSONString;
begin
  NextCase;
  Line('input ' + Esc(AText));
  JsonNumSetLine('setfloat', TJSONFloatNumber.Create(0), AText);
  JsonNumSetLine('setinteger', TJSONIntegerNumber.Create(0), AText);
  JsonNumSetLine('setint64', TJSONInt64Number.Create(0), AText);
  JsonNumSetLine('setqword', TJSONQWordNumber.Create(0), AText);
  s := TJSONString.Create(AText);
  try
    try
      Line('asfloat ' + JsonNumBits(s.AsFloat));
    except
      on E: Exception do Line('asfloat raises ' + E.ClassName);
    end;
    try
      Line('asinteger ' + IntToStr(s.AsInteger));
    except
      on E: Exception do Line('asinteger raises ' + E.ClassName);
    end;
    try
      Line('asint64 ' + IntToStr(s.AsInt64));
    except
      on E: Exception do Line('asint64 raises ' + E.ClassName);
    end;
    try
      Line('asqword ' + UIntToStr(s.AsQWord));
    except
      on E: Exception do Line('asqword raises ' + E.ClassName);
    end;
    try
      if s.AsBoolean then
        Line('asboolean true')
      else
        Line('asboolean false');
    except
      on E: Exception do Line('asboolean raises ' + E.ClassName);
    end;
  finally
    s.Free;
  end;
end;

procedure SectionJsonNum;
var
  i: Integer;
begin
  BeginSection('jsonnum');
  for i := Low(cJsonNumPlain) to High(cJsonNumPlain) do
    JsonNumCase(cJsonNumPlain[i]);
  for i := Low(cJsonNumEdge) to High(cJsonNumEdge) do
    JsonNumCase(cJsonNumEdge[i]);
  JsonNumObjectCase('TJSONFloatNumber.Create(1/3)', TJSONFloatNumber.Create(1 / 3));
  JsonNumObjectCase('TJSONFloatNumber.Create(NaN)', TJSONFloatNumber.Create(NaN));
  JsonNumObjectCase('TJSONFloatNumber.Create(Infinity)', TJSONFloatNumber.Create(Infinity));
  for i := Low(cJsonNumGallery) to High(cJsonNumGallery) do
    JsonNumCase(cJsonNumGallery[i]);
  for i := Low(cJsonNumOutOfRange) to High(cJsonNumOutOfRange) do
    JsonNumCase(cJsonNumOutOfRange[i]);
  JsonNumCase(cJsonNumBeyondQWord);
  for i := Low(cJsonNumMore) to High(cJsonNumMore) do
    JsonNumCase(cJsonNumMore[i]);
  for i := 0 to 2 do
    JsonNumCase(JsonNumLongText(i));
  for i := 0 to 2 do
    JsonNumTextCase(JsonNumLongText(i));
  for i := Low(cJsonNumShapes) to High(cJsonNumShapes) do
    JsonNumTextCase(cJsonNumShapes[i]);
end;
