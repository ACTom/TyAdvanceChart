{ Section single: Single arithmetic as the chart's switches compile it. 14 expression classes, each
  over the same 200,000 inputs: the Singles a, b, c and the Double dd. A class is named for its
  expression, s a Single result and d a Double one. Each class is one case with one informational line
  '~ single <class> <count> <digest>': the NumDigestAdd digest of its results' bytes.

  Informational because some classes differ, as accepted: dcc32 computes on the x87 (expected/num.dcc32.txt),
  and dcc64 takes the square root of a Single in double precision where FPC takes it in single
  (d:=Sqrt(a*a), expected/num.dcc64.txt). A line that starts to differ, or stops, fails the run all the
  same, as every pinned line does. }

const
  cSingleCount = 200000;
  cSingleClasses = 14;
  cSingleNames: array[0..cSingleClasses - 1] of string = (
    's:=a+b', 's:=a-b', 's:=a*b', 's:=a/b', 's:=a*b+c', 's:=(a+b)*c-a/b', 'd:=a*b', 'd:=a*b+c',
    's:=a*dd', 'd:=a*dd+b', 'd:=Sqrt(a*a)', 's:=Sqrt(a*a)', 's:=a*0.1', 'd:=a*0.5+b');

{ A Single from NumNext's bits: any sign and mantissa, a biased exponent of 100..154 (magnitudes of
  2^-27 to 2^28), so that the expressions below stay finite and out of the subnormal range. }
procedure SingleFromBits(out AValue: Single);
var
  bits, e: Cardinal;
begin
  bits := Cardinal(NumNext shr 32) and $807FFFFF;
  e := 100 + Cardinal(NumNext mod 55);
  bits := bits or (e shl 23);
  Move(bits, AValue, SizeOf(AValue));
end;

{ A Double from NumNext's bits: any sign and mantissa, a biased exponent of 1000..1046 (magnitudes of
  2^-23 to 2^24). }
procedure DoubleFromBits(out AValue: Double);
var
  bits, e: UInt64;
begin
  bits := NumNext and UInt64($800FFFFFFFFFFFFF);
  e := 1000 + NumNext mod 47;
  bits := bits or (e shl 52);
  Move(bits, AValue, SizeOf(AValue));
end;

procedure SectionSingle;
var
  digests: array[0..cSingleClasses - 1] of UInt64;
  a, b, c, s: Single;
  dd, d: Double;
  i, k: Integer;
begin
  BeginSection('single');
  for k := 0 to cSingleClasses - 1 do
    digests[k] := cNumDigestStart;
  for i := 1 to cSingleCount do
  begin
    SingleFromBits(a);
    SingleFromBits(b);
    SingleFromBits(c);
    DoubleFromBits(dd);
    s := a + b;
    NumDigestAdd(digests[0], s, SizeOf(s));
    s := a - b;
    NumDigestAdd(digests[1], s, SizeOf(s));
    s := a * b;
    NumDigestAdd(digests[2], s, SizeOf(s));
    s := a / b;
    NumDigestAdd(digests[3], s, SizeOf(s));
    s := a * b + c;
    NumDigestAdd(digests[4], s, SizeOf(s));
    s := (a + b) * c - a / b;
    NumDigestAdd(digests[5], s, SizeOf(s));
    d := a * b;
    NumDigestAdd(digests[6], d, SizeOf(d));
    d := a * b + c;
    NumDigestAdd(digests[7], d, SizeOf(d));
    s := a * dd;
    NumDigestAdd(digests[8], s, SizeOf(s));
    d := a * dd + b;
    NumDigestAdd(digests[9], d, SizeOf(d));
    d := Sqrt(a * a);
    NumDigestAdd(digests[10], d, SizeOf(d));
    s := Sqrt(a * a);
    NumDigestAdd(digests[11], s, SizeOf(s));
    s := a * 0.1;
    NumDigestAdd(digests[12], s, SizeOf(s));
    d := a * 0.5 + b;
    NumDigestAdd(digests[13], d, SizeOf(d));
  end;
  for k := 0 to cSingleClasses - 1 do
  begin
    NextCase;
    GInfo := True;
    Line('single ' + cSingleNames[k] + ' ' + IntToStr(cSingleCount) + ' ' + NumHex(digests[k]));
  end;
end;
