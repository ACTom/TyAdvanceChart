{ The number transcript: what the chart's arithmetic gives for fixed inputs, one line per result. Built
  and run by scripts/delphi-probe.py --num with FPC, dcc32 and dcc64; every compiler must print
  delphi/tests/expected/num.txt, the lines that start with '~ ' excepted for dcc (they are informational:
  those that differ must be the ones pinned per compiler in delphi/tests/expected/num.dcc32.txt and
  num.dcc64.txt).

  The format is the FCL transcript's (tyadvchart_fcl.dpr):
  - every input prints a line '== <section> <number>', then its result lines;
  - an informational line starts with '~ ';
  - no line starts or ends with a blank;
  - the last line is NUM TRANSCRIPT END.

  One include file per section. The inputs come from NumNext, an integer generator: a section builds
  its floating-point inputs from NumNext's bits, never by floating-point arithmetic (dcc32 computes on
  the x87, which could change them on the way). Every section starts NumNext from the same seed, so
  its inputs do not depend on the sections before it. A section that sums up many results prints
  their NumDigestAdd digest. The text and int sections also read texts: tests/fixtures/numtext-corpus.txt,
  by a path relative to delphi/tests, the folder the program runs in.

  The program includes the chart's tyControls.AdvanceChart.Compiler.inc first, as the chart's units do,
  so it is compiled with their switches. The sources are ASCII. }
program tyadvchart_num;

{$I tyControls.AdvanceChart.Compiler.inc}
{$APPTYPE CONSOLE}
{ NumNext and the digests compute modulo 2^64 }
{$Q-}{$R-}

uses
  SysUtils, tyControls.AdvanceChart.JsMath, tyControls.NumberText;

const
  { the state NumNext starts from in every section }
  cNumSeed = UInt64($9E3779B97F4A7C15);
  { FNV-1a 64: the offset basis, where a digest starts, and the prime }
  cNumDigestStart = UInt64($CBF29CE484222325);
  cNumDigestPrime = UInt64($100000001B3);

var
  GSection: string;
  GCase: Integer;
  GInfo: Boolean;
  GNumState: UInt64;

{ The next number of the generator, xorshift64* (shifts 12, 25 and 27, multiplier $2545F4914F6CDD1D). }
function NumNext: UInt64;
begin
  GNumState := GNumState xor (GNumState shr 12);
  GNumState := GNumState xor (GNumState shl 25);
  GNumState := GNumState xor (GNumState shr 27);
  Result := GNumState * UInt64($2545F4914F6CDD1D);
end;

{ Adds the ACount bytes at ABytes, in memory order, to the FNV-1a 64 digest ADigest (start it at
  cNumDigestStart). }
procedure NumDigestAdd(var ADigest: UInt64; const ABytes; ACount: Integer);
var
  p: PByte;
  i: Integer;
begin
  p := @ABytes;
  for i := 1 to ACount do
  begin
    ADigest := (ADigest xor p^) * cNumDigestPrime;
    Inc(p);
  end;
end;

{ A 64-bit value as the transcript writes it: 16 upper-case hexadecimal digits. }
function NumHex(AValue: UInt64): string;
begin
  Result := IntToHex(Int64(AValue), 16);
end;

{ The bits of a Double, as NumHex writes them. }
function DoubleHex(AValue: Double): string;
var
  bits: UInt64;
begin
  Move(AValue, bits, SizeOf(bits));
  Result := NumHex(bits);
end;

{ One result line; informational while GInfo is set. Blanks at its end are dropped. }
procedure Line(const S: string);
begin
  if GInfo then
    Writeln(TrimRight('~ ' + S))
  else
    Writeln(TrimRight(S));
end;

{ Starts a section; NumNext starts again from cNumSeed. }
procedure BeginSection(const AName: string);
begin
  GSection := AName;
  GCase := 0;
  GInfo := False;
  GNumState := cNumSeed;
end;

{ Starts the next input of the current section. }
procedure NextCase;
begin
  Inc(GCase);
  GInfo := False;
  Writeln('== ' + GSection + ' ' + IntToStr(GCase));
end;

{$I tyadvchart_num.selftest.inc}
{$I tyadvchart_num.single.inc}
{$I tyadvchart_num.jsmath.inc}
{$I tyadvchart_num.text.inc}
{$I tyadvchart_num.int.inc}
{$I tyadvchart_num.const.inc}

begin
  SectionSelfTest;
  SectionSingle;
  SectionJsMath;
  SectionText;
  SectionInt;
  SectionConst;
  Writeln('NUM TRANSCRIPT END');
end.
