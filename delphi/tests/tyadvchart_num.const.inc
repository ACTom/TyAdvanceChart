{ Section const: untyped float constants as the chart's switches compile them. Three constants of the
  value 0.1: cShort is untyped and written as a short literal, cShortD is untyped and written
  Double(0.1), cShortT is a typed Double. Each multiplies four fixed Doubles, 0.8, 1, 3 and 12.34 (made
  from their bits), one case per Double: 'const <x> * <constant> <the product's bits>'.

  The products of cShortD and cShortT are compared lines. Those of cShort are informational: dcc64
  computes them in single precision under the $EXCESSPRECISION OFF of the chart's include
  (expected/num.dcc64.txt pins it), and dcc32 keeps cShort Extended, as it keeps any untyped float
  constant (a literal, a '/' or Pi: C = Pi / 180 too), so that the x87 multiplies with a 64-bit
  mantissa (expected/num.dcc32.txt). That is why every untyped constant of source/, of the neutral
  test set and of the core copy whose value has a float literal, a '/' or Pi, or names such a
  constant, is written Double(...) as a whole (TAdvChartDelphiSyntaxTest.TestUntypedFloatConstants). }

const
  cShort = 0.1;
  cShortD = Double(0.1);
  cShortT: Double = 0.1;
  cConstCount = 4;
  cConstNames: array[0..cConstCount - 1] of string = ('0.8', '1', '3', '12.34');
  cConstBits: array[0..cConstCount - 1] of UInt64 = (UInt64($3FE999999999999A), UInt64($3FF0000000000000),
    UInt64($4008000000000000), UInt64($4028AE147AE147AE));

procedure SectionConst;
var
  x, r: Double;
  q: UInt64;
  i: Integer;
begin
  BeginSection('const');
  for i := 0 to cConstCount - 1 do
  begin
    q := cConstBits[i];
    Move(q, x, SizeOf(x));
    NextCase;
    r := x * cShortD;
    Line('const ' + cConstNames[i] + ' * cShortD ' + DoubleHex(r));
    r := x * cShortT;
    Line('const ' + cConstNames[i] + ' * cShortT ' + DoubleHex(r));
    GInfo := True;
    r := x * cShort;
    Line('const ' + cConstNames[i] + ' * cShort ' + DoubleHex(r));
  end;
end;
