unit test.advchart.nativestr;
{$I tyadvchart.tests.inc}
{ Tests for tyControls.AdvanceChart.NativeStr. Non-ASCII text is written as its
  UTF-8 bytes: FPC's native string holds them as they are, Delphi reads each run
  as one character (UTF-16). Where a length or a position is asserted, each
  compiler has its own expectations: bytes under FPC, UTF-16 units under Delphi,
  the values delphi/tests/tyadvchart_values.dpr checks too. }
interface
uses Classes, SysUtils, fpcunit, testregistry, tyControls.AdvanceChart.NativeStr;
type
  TAdvChartNativeStrTest = class(TTestCase)
  published
    procedure TestJsUnitsCountsUtf16Units;
    procedure TestJsUnitsRoundTrip;
    procedure TestCodePointStr;
    procedure TestFirstCharLen;
    procedure TestLastCharStart;
    procedure TestCodePointAt;
    procedure TestCharStartAt;
  end;
implementation

const
  cGuo = #$E5#$9B#$BD;          // U+56FD
  cEAcute = #$C3#$A9;           // U+00E9
  cGrin = #$F0#$9F#$98#$80;     // U+1F600

procedure TAdvChartNativeStrTest.TestJsUnitsCountsUtf16Units;
var u: UnicodeString;
begin
  AssertEquals('a BMP character is one unit', 3, Length(TyJsUnits('a' + cGuo + cEAcute)));
  AssertEquals('an astral character is two', 2, Length(TyJsUnits(cGrin)));
  AssertEquals('nothing is nothing', 0, Length(TyJsUnits('')));
  AssertEquals('U+56FD', $56FD, Ord(TyJsUnits(cGuo)[1]));
  u := TyJsUnits(cGrin);
  AssertEquals('high surrogate', $D83D, Ord(u[1]));
  AssertEquals('low surrogate', $DE00, Ord(u[2]));
end;

procedure TAdvChartNativeStrTest.TestJsUnitsRoundTrip;
begin
  AssertEquals('empty', '', TyFromJsUnits(TyJsUnits('')));
  AssertEquals('ASCII', 'abc', TyFromJsUnits(TyJsUnits('abc')));
  AssertEquals('BMP', 'a' + cGuo + cEAcute, TyFromJsUnits(TyJsUnits('a' + cGuo + cEAcute)));
  AssertEquals('astral', cGrin + 'x', TyFromJsUnits(TyJsUnits(cGrin + 'x')));
end;

procedure TAdvChartNativeStrTest.TestCodePointStr;
begin
  AssertEquals('$41', 'A', TyCodePointStr($41));
  AssertEquals('$E9', cEAcute, TyCodePointStr($E9));
  AssertEquals('$56FD', cGuo, TyCodePointStr($56FD));
  AssertEquals('$1F600', cGrin, TyCodePointStr($1F600));
  { The edges of each length, as TextPatch's AddCode encodes them. }
  AssertEquals('$7F', #$7F, TyCodePointStr($7F));
  AssertEquals('$80', #$C2#$80, TyCodePointStr($80));
  AssertEquals('$7FF', #$DF#$BF, TyCodePointStr($7FF));
  AssertEquals('$800', #$E0#$A0#$80, TyCodePointStr($800));
  AssertEquals('$FFFF', #$EF#$BF#$BF, TyCodePointStr($FFFF));
  AssertEquals('$10000', #$F0#$90#$80#$80, TyCodePointStr($10000));
  AssertEquals('$10FFFF', #$F4#$8F#$BF#$BF, TyCodePointStr($10FFFF));
end;

procedure TAdvChartNativeStrTest.TestFirstCharLen;
begin
  AssertEquals('empty', 0, TyFirstCharLen(''));
  AssertEquals('ASCII', 1, TyFirstCharLen('abc'));
  AssertEquals('BMP then ASCII', Length(cGuo), TyFirstCharLen(cGuo + 'a'));
  AssertEquals('astral then ASCII', Length(cGrin), TyFirstCharLen(cGrin + 'a'));
  AssertEquals('one BMP character', Length(cGuo), TyFirstCharLen(cGuo));
  AssertEquals('one astral character', Length(cGrin), TyFirstCharLen(cGrin));
  AssertEquals('ASCII then BMP', 1, TyFirstCharLen('a' + cGuo));
  { Malformed input: a continuation byte is no lead, so it is one byte long,
    whatever follows it; under Delphi an unpaired surrogate is one unit long. }
  {$IFDEF FPC} // malformed UTF-8: these bytes do not exist in a UTF-16 string
  AssertEquals('two continuation bytes', 1, TyFirstCharLen(#$80#$80));
  AssertEquals('ASCII then a continuation byte', 1, TyFirstCharLen('a'#$80));
  {$ELSE}
  AssertEquals('a lone high surrogate, then ASCII', 1, TyFirstCharLen(#$D83D + 'a'));
  {$ENDIF}
end;

procedure TAdvChartNativeStrTest.TestLastCharStart;
begin
  AssertEquals('empty', 0, TyLastCharStart(''));
  AssertEquals('ASCII', 3, TyLastCharStart('abc'));
  AssertEquals('ASCII then BMP', 2, TyLastCharStart('a' + cGuo));
  AssertEquals('ASCII then astral', 2, TyLastCharStart('a' + cGrin));
  AssertEquals('one BMP character', 1, TyLastCharStart(cGuo));
  AssertEquals('one astral character', 1, TyLastCharStart(cGrin));
  AssertEquals('BMP then ASCII', Length(cGuo) + 1, TyLastCharStart(cGuo + 'a'));
  AssertEquals('astral then ASCII', Length(cGrin) + 1, TyLastCharStart(cGrin + 'a'));
end;

procedure TAdvChartNativeStrTest.TestCodePointAt;
const
  { Malformed input: these pin what the routine returns today (the old
    decoder verbatim), not what would be right. A two-byte lead takes the
    next byte whatever it is: $C3 'a' gives ($03 shl 6) or ($61 and $3F). }
  cLeadThenAscii = $E1;
  cLeadThenAsciiLen = 2;
  { $FF starts no sequence: it is itself, one byte long. }
  cFF = $FF;
  cFFLen = 1;
var n: Integer;
begin
  AssertEquals('A', $41, TyCodePointAt('A', 1, n)); AssertEquals('A len', 1, n);
  {$IFDEF FPC} // UTF-8: a length and a position count bytes
  AssertEquals('U+00E9', $E9, TyCodePointAt(cEAcute, 1, n)); AssertEquals('U+00E9 len', 2, n);
  AssertEquals('U+56FD', $56FD, TyCodePointAt(cGuo, 1, n)); AssertEquals('U+56FD len', 3, n);
  AssertEquals('U+1F600', $1F600, TyCodePointAt(cGrin, 1, n)); AssertEquals('U+1F600 len', 4, n);
  AssertEquals('U+56FD inside', $56FD, TyCodePointAt('a' + cGuo + 'b', 2, n));
  AssertEquals('U+56FD inside len', 3, n);
  AssertEquals('b after U+56FD', $62, TyCodePointAt('a' + cGuo + 'b', 5, n));
  AssertEquals('b after U+56FD len', 1, n);
  {$ELSE} // UTF-16: a length and a position count units, a surrogate pair two
  AssertEquals('U+00E9', $E9, TyCodePointAt(cEAcute, 1, n)); AssertEquals('U+00E9 len', 1, n);
  AssertEquals('U+56FD', $56FD, TyCodePointAt(cGuo, 1, n)); AssertEquals('U+56FD len', 1, n);
  AssertEquals('U+1F600', $1F600, TyCodePointAt(cGrin, 1, n)); AssertEquals('U+1F600 len', 2, n);
  AssertEquals('U+56FD inside', $56FD, TyCodePointAt('a' + cGuo + 'b', 2, n));
  AssertEquals('U+56FD inside len', 1, n);
  AssertEquals('b after U+56FD', $62, TyCodePointAt('a' + cGuo + 'b', 3, n));
  AssertEquals('b after U+56FD len', 1, n);
  AssertEquals('U+1F600 inside', $1F600, TyCodePointAt('a' + cGrin + 'b', 2, n));
  AssertEquals('U+1F600 inside len', 2, n);
  AssertEquals('b after U+1F600', $62, TyCodePointAt('a' + cGrin + 'b', 4, n));
  AssertEquals('b after U+1F600 len', 1, n);
  {$ENDIF}
  { Cut short or malformed: these pin what Data's CodePointAt returned
    before it moved here -- the lead byte itself, one byte long; under
    Delphi an unpaired surrogate is itself, one unit long. }
  {$IFDEF FPC} // malformed UTF-8: these bytes do not exist in a UTF-16 string
  AssertEquals('U+56FD cut short', $E5, TyCodePointAt(#$E5#$9B, 1, n));
  AssertEquals('U+56FD cut short len', 1, n);
  AssertEquals('U+1F600 cut short', $F0, TyCodePointAt(#$F0#$9F, 1, n));
  AssertEquals('U+1F600 cut short len', 1, n);
  AssertEquals('a lone lead byte', $C3, TyCodePointAt(#$C3, 1, n));
  AssertEquals('a lone lead byte len', 1, n);
  AssertEquals('a lone continuation byte', $80, TyCodePointAt(#$80, 1, n));
  AssertEquals('a lone continuation byte len', 1, n);
  AssertEquals('a lead byte, then ASCII', cLeadThenAscii, TyCodePointAt(#$C3'a', 1, n));
  AssertEquals('a lead byte, then ASCII len', cLeadThenAsciiLen, n);
  AssertEquals('$FF', cFF, TyCodePointAt(#$FF, 1, n));
  AssertEquals('$FF len', cFFLen, n);
  {$ELSE}
  AssertEquals('a lone high surrogate at the end', $D83D, TyCodePointAt('a' + #$D83D, 2, n));
  AssertEquals('a lone high surrogate at the end len', 1, n);
  AssertEquals('a high surrogate, then ASCII', $D83D, TyCodePointAt(#$D83D + 'a', 1, n));
  AssertEquals('a high surrogate, then ASCII len', 1, n);
  AssertEquals('a lone low surrogate', $DE00, TyCodePointAt(#$DE00, 1, n));
  AssertEquals('a lone low surrogate len', 1, n);
  AssertEquals('the low surrogate of U+1F600', $DE00, TyCodePointAt(cGrin, 2, n));
  AssertEquals('the low surrogate of U+1F600 len', 1, n);
  {$ENDIF}
end;

procedure TAdvChartNativeStrTest.TestCharStartAt;
begin
  AssertEquals('ASCII', 3, TyCharStartAt('abc', 3, 1));
  {$IFDEF FPC} // UTF-8: a position counts bytes
  AssertEquals('last byte of U+56FD', 2, TyCharStartAt('a' + cGuo, 4, 1));
  AssertEquals('middle byte of U+56FD', 2, TyCharStartAt('a' + cGuo, 3, 1));
  AssertEquals('first byte of U+56FD', 2, TyCharStartAt('a' + cGuo, 2, 1));
  AssertEquals('last byte of U+1F600', 2, TyCharStartAt('a' + cGrin, 5, 1));
  AssertEquals('U+56FD alone', 1, TyCharStartAt(cGuo, 3, 1));
  { The floor holds. }
  AssertEquals('floor inside U+56FD', 2, TyCharStartAt(cGuo, 3, 2));
  {$ELSE} // UTF-16: a position counts units, a surrogate pair two
  AssertEquals('U+56FD', 2, TyCharStartAt('a' + cGuo, 2, 1));
  AssertEquals('low surrogate of U+1F600', 2, TyCharStartAt('a' + cGrin, 3, 1));
  AssertEquals('high surrogate of U+1F600', 2, TyCharStartAt('a' + cGrin, 2, 1));
  AssertEquals('U+1F600 alone', 1, TyCharStartAt(cGrin, 2, 1));
  AssertEquals('U+1F600 alone, floor 0', 1, TyCharStartAt(cGrin, 2, 0));
  { The floor holds. }
  AssertEquals('floor inside U+1F600', 2, TyCharStartAt(cGrin, 2, 2));
  {$ENDIF}
  { Malformed input: continuation bytes, under Delphi an unpaired surrogate. }
  {$IFDEF FPC} // malformed UTF-8: these bytes do not exist in a UTF-16 string
  AssertEquals('continuation bytes down to the floor', 1, TyCharStartAt(#$80#$80, 2, 1));
  AssertEquals('at the floor', 2, TyCharStartAt(#$80#$80, 2, 2));
  {$ELSE}
  AssertEquals('a lone low surrogate', 1, TyCharStartAt(#$DE00, 1, 0));
  AssertEquals('ASCII then a lone low surrogate', 2, TyCharStartAt('a' + #$DE00, 2, 1));
  {$ENDIF}
end;

initialization
  RegisterTest(TAdvChartNativeStrTest);
end.
