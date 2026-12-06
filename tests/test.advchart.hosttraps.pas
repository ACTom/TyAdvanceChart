unit test.advchart.hosttraps;

{ THE HOST'S FLOATING-POINT TRAPS, before and after a stretch of chart code: what the tests that say
  "the chart hands the host's traps back" check.

  Whether the traps are on is the host's business (the plan's decision 14): FPC starts a program with
  invalid operation, division by zero and overflow unmasked, Delphi 13 with all six masked, and the
  runner masks all six when TY_FP_MASK_ALL=1. Whatever the host chose, a chart that masks them for
  JavaScript's arithmetic has to give the mask back as it found it and leave no sticky flag standing
  that renames a trap: on Win64 FPC names the exception of a trap after the first MXCSR flag set, in
  the order invalid operation, denormal, division by zero, overflow, underflow, precision
  (TranslateMxcsr, rtl/win/syswin.inc), so an invalid-operation flag left by the chart's NaN
  comparisons turns the host's next division by zero, anywhere later, into an EInvalidOp. The
  precision flag comes last and renames nothing, and it is not checked: nearly every rounded result
  sets it (the chart's ordinary arithmetic, FPC's reading of an option's numbers, the host's own
  code), and a render leaves it set whether the traps are masked or not. These checks hold under any
  mask. A test's own 1/0, which shows the same thing the way the host meets it, means something only
  where division by zero traps, so the tests make it only when exZeroDivide is not in the mask. }

{$I tyadvchart.tests.inc}

interface

uses
  SysUtils, Math;

type
  { what HostTrapsBefore noted }
  TAdvChartHostTraps = record
    Mask: TFPUExceptionMask;
    MXCSR: Cardinal;  { on x86_64; 0 elsewhere }
  end;

{ Clears the sticky flags, so that the check afterwards sees only what the code in between left,
  and notes the exception mask and, on x86_64, MXCSR. Call it right before the chart's code. }
function HostTrapsBefore: TAdvChartHostTraps;
{ '' when the exception mask is the one ABefore noted and, on x86_64, so are MXCSR's other control
  bits and none of its sticky flags but precision is set; otherwise what differs. Call it right
  after the chart's code, before anything else does floating-point arithmetic. }
function HostTrapsChange(const ABefore: TAdvChartHostTraps): string;

implementation

const
  { MXCSR's six sticky flags, in bits 0 to 5 }
  cStickyFlags = Cardinal($3F);
  { the five that can rename a trap: all but precision (bit 5) }
  cRenamingFlags = Cardinal($1F);
  { the six exceptions in TFPUException's order, which is the order of MXCSR's flags and masks }
  cTrapNames: array[TFPUException] of string = ('invalid operation', 'denormal',
    'division by zero', 'overflow', 'underflow', 'precision');

function MaskText(AMask: TFPUExceptionMask): string;
var e: TFPUException;
begin
  Result := '';
  for e := Low(TFPUException) to High(TFPUException) do
    if e in AMask then
    begin
      if Result <> '' then Result := Result + ', ';
      Result := Result + cTrapNames[e];
    end;
  Result := '[' + Result + ']';
end;

{$IFDEF CPUX64}
function FlagsText(AFlags: Cardinal): string;
var e: TFPUException;
begin
  Result := '';
  for e := Low(TFPUException) to High(TFPUException) do
    if AFlags and (Cardinal(1) shl Ord(e)) <> 0 then
    begin
      if Result <> '' then Result := Result + ', ';
      Result := Result + cTrapNames[e];
    end;
end;
{$ENDIF}

function HostTrapsBefore: TAdvChartHostTraps;
begin
  ClearExceptions(False);
  {$IFDEF CPUX64}
  { ClearExceptions clears the x87's flags only }
  SetMXCSR(GetMXCSR and not cStickyFlags);
  Result.MXCSR := GetMXCSR;
  {$ELSE}
  Result.MXCSR := 0;
  {$ENDIF}
  Result.Mask := GetExceptionMask;
end;

function HostTrapsChange(const ABefore: TAdvChartHostTraps): string;
var
  m: TFPUExceptionMask;
  {$IFDEF CPUX64}
  x: Cardinal;
  {$ENDIF}

  procedure Add(const AWhat: string);
  begin
    if Result <> '' then Result := Result + '; ';
    Result := Result + AWhat;
  end;

begin
  {$IFDEF CPUX64}
  x := GetMXCSR;
  {$ENDIF}
  m := GetExceptionMask;
  Result := '';
  if m <> ABefore.Mask then
    Add('masked ' + MaskText(m) + ', was ' + MaskText(ABefore.Mask));
  {$IFDEF CPUX64}
  if (x and not cStickyFlags) <> (ABefore.MXCSR and not cStickyFlags) then
    Add(Format('MXCSR''s control bits $%.4x, were $%.4x',
      [x and not cStickyFlags, ABefore.MXCSR and not cStickyFlags]));
  if x and cRenamingFlags <> 0 then
    Add('sticky flags left: ' + FlagsText(x and cRenamingFlags));
  {$ENDIF}
end;

end.
