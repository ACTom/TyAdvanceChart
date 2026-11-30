{ Section jsmath: JsMath's TyJs* functions, which the chart calls for every sine, cosine, tangent,
  arc, logarithm and power (TAdvChartDelphiSyntaxTest.TestRtlMathFunctions keeps the run-time
  library's out of source/), on 120,000 inputs each, over the ranges of the plan's research that
  measured them first: sin, cos and tan over the chart's angles (within 2 pi), wider ones (within
  1000) and random bits within 800,000; atan within 50 and random bits within 1e300; acos and asin
  within 1; log and log10 over (0, 10], (0, 1e6] and positive random bits up to 1e308; atan2 with
  both within 1000, and random bits within 1e300; pow of (0, 100] to within 10, of 10 to within 20,
  of (0, 1e6] to the integers -8..8, and of [0.5, 2] to within 300.

  One case per function, with informational lines: '~ jsmath <function> <count> <digest>', the
  NumDigestAdd digest of its results' bytes, then its first three inputs and results as bits,
  '~ jsmath <function> <k> <input bits> = <result bits>' (atan2's inputs y then x, pow's the base
  then the exponent). Informational because dcc32 computes on the x87 and may round differently
  (expected/num.dcc32.txt); dcc64 gives FPC's bits, and none of these lines is pinned for it.

  An input within a range is built from NumNext's bits: a biased exponent from the range's top one
  down by a span, a random mantissa, drawn again while it is above the top, and for a signed range
  a random sign; so the draws are spread over the exponents, not uniform over the values. Random
  bits are any 64, drawn again until finite and within their bound. Every bound is written as
  bits. }

const
  cJsMathCount = 120000;
  cJsMathFunctions = 10;
  cJsMathNames: array[0..cJsMathFunctions - 1] of string = (
    'sin', 'cos', 'tan', 'atan', 'acos', 'asin', 'log', 'log10', 'atan2', 'pow');
  { how many exponents below its top a range spans }
  cJsMathSpan = 20;
  cJsMathTwoPi = UInt64($401921FB54442D18);
  cJsMath1000 = UInt64($408F400000000000);
  cJsMath800000 = UInt64($41286A0000000000);
  cJsMath50 = UInt64($4049000000000000);
  cJsMath1e300 = UInt64($7E37E43C8800759C);
  cJsMathOne = UInt64($3FF0000000000000);
  cJsMath10 = UInt64($4024000000000000);
  cJsMath1e6 = UInt64($412E848000000000);
  cJsMath1e308 = UInt64($7FE1CCF385EBC8A0);
  cJsMath100 = UInt64($4059000000000000);
  cJsMath20 = UInt64($4034000000000000);
  cJsMathTwo = UInt64($4000000000000000);
  cJsMath300 = UInt64($4072C00000000000);
  cJsMathSign = UInt64($8000000000000000);
  cJsMathMantissa = UInt64($000FFFFFFFFFFFFF);

{ A double no larger than ATop (bits, positive and finite) in magnitude: a biased exponent from
  ATop's down by ASpan, a random mantissa, drawn again while above ATop; negative half the time
  when ASigned. }
function JsMathIn(ATop: UInt64; ASpan: Integer; ASigned: Boolean): Double;
var
  bits, e: UInt64;
begin
  repeat
    e := (ATop shr 52) - NumNext mod UInt64(ASpan + 1);
    bits := (e shl 52) or (NumNext and cJsMathMantissa);
  until bits <= ATop;
  if ASigned and ((NumNext and 1) = 1) then
    bits := bits or cJsMathSign;
  Move(bits, Result, SizeOf(Result));
end;

{ Any 64 random bits, drawn again until finite and no larger than ATop (bits) in magnitude; the
  sign cleared unless ASigned. }
function JsMathBits(ATop: UInt64; ASigned: Boolean): Double;
var
  bits: UInt64;
begin
  repeat
    bits := NumNext;
  until (bits and not cJsMathSign) <= ATop;
  if not ASigned then
    bits := bits and not cJsMathSign;
  Move(bits, Result, SizeOf(Result));
end;

{ The double of the integer AValue, from its bits. }
function JsMathInt(AValue: Integer): Double;
var
  m, bits: UInt64;
  e: Integer;
begin
  bits := 0;
  if AValue <> 0 then
  begin
    m := UInt64(Abs(Int64(AValue)));
    e := 0;
    while (m shr (e + 1)) <> 0 do
      Inc(e);
    bits := (UInt64(1023 + e) shl 52) or ((m shl (52 - e)) and cJsMathMantissa);
    if AValue < 0 then
      bits := bits or cJsMathSign;
  end;
  Move(bits, Result, SizeOf(Result));
end;

{ The AIndex-th input (from 1) of function AFunction: X, and Y for atan2 (the point (X, Y)) and
  pow (X the base, Y the exponent). }
procedure JsMathInput(AFunction, AIndex: Integer; out X, Y: Double);
begin
  Y := 0;
  case AFunction of
    0, 1, 2:
      case AIndex mod 4 of
        0, 1: X := JsMathIn(cJsMathTwoPi, cJsMathSpan, True);
        2: X := JsMathIn(cJsMath1000, cJsMathSpan, True);
      else
        X := JsMathBits(cJsMath800000, True);
      end;
    3:
      if Odd(AIndex) then
        X := JsMathIn(cJsMath50, cJsMathSpan, True)
      else
        X := JsMathBits(cJsMath1e300, True);
    4, 5:
      X := JsMathIn(cJsMathOne, cJsMathSpan, True);
    6, 7:
      case AIndex mod 3 of
        0: X := JsMathIn(cJsMath10, cJsMathSpan, False);
        1: X := JsMathIn(cJsMath1e6, cJsMathSpan, False);
      else
        X := JsMathBits(cJsMath1e308, False);
      end;
    8:
      if AIndex mod 3 = 0 then
      begin
        Y := JsMathBits(cJsMath1e300, True);
        X := JsMathBits(cJsMath1e300, True);
      end
      else
      begin
        Y := JsMathIn(cJsMath1000, cJsMathSpan, True);
        X := JsMathIn(cJsMath1000, cJsMathSpan, True);
      end;
  else
    case AIndex mod 4 of
      0:
        begin
          X := JsMathIn(cJsMath100, cJsMathSpan, False);
          Y := JsMathIn(cJsMath10, cJsMathSpan, True);
        end;
      1:
        begin
          X := JsMathInt(10);
          Y := JsMathIn(cJsMath20, cJsMathSpan, True);
        end;
      2:
        begin
          X := JsMathIn(cJsMath1e6, cJsMathSpan, False);
          Y := JsMathInt(Integer(NumNext mod 17) - 8);
        end;
    else
      { [0.5, 2]: the exponents of 0.5, 1 and 2, and of the last only 2 itself }
      X := JsMathIn(cJsMathTwo, 2, False);
      Y := JsMathIn(cJsMath300, cJsMathSpan, True);
    end;
  end;
end;

function JsMathEval(AFunction: Integer; X, Y: Double): Double;
begin
  case AFunction of
    0: Result := TyJsSin(X);
    1: Result := TyJsCos(X);
    2: Result := TyJsTan(X);
    3: Result := TyJsAtan(X);
    4: Result := TyJsAcos(X);
    5: Result := TyJsAsin(X);
    6: Result := TyJsLog(X);
    7: Result := TyJsLog10(X);
    8: Result := TyJsAtan2(Y, X);
  else
    Result := TyJsPow(X, Y);
  end;
end;

function JsMathHex(AValue: Double): string;
var
  bits: UInt64;
begin
  Move(AValue, bits, SizeOf(bits));
  Result := NumHex(bits);
end;

procedure SectionJsMath;
var
  f, i: Integer;
  x, y, r: Double;
  digest: UInt64;
  first: array[1..3] of string;
begin
  BeginSection('jsmath');
  for f := 0 to cJsMathFunctions - 1 do
  begin
    digest := cNumDigestStart;
    for i := 1 to cJsMathCount do
    begin
      JsMathInput(f, i, x, y);
      r := JsMathEval(f, x, y);
      NumDigestAdd(digest, r, SizeOf(r));
      if i <= 3 then
      begin
        first[i] := 'jsmath ' + cJsMathNames[f] + ' ' + IntToStr(i);
        if f = 8 then
          first[i] := first[i] + ' ' + JsMathHex(y) + ' ' + JsMathHex(x)
        else if f = 9 then
          first[i] := first[i] + ' ' + JsMathHex(x) + ' ' + JsMathHex(y)
        else
          first[i] := first[i] + ' ' + JsMathHex(x);
        first[i] := first[i] + ' = ' + JsMathHex(r);
      end;
    end;
    NextCase;
    GInfo := True;
    Line('jsmath ' + cJsMathNames[f] + ' ' + IntToStr(cJsMathCount) + ' ' + NumHex(digest));
    for i := 1 to 3 do
      Line(first[i]);
  end;
end;
