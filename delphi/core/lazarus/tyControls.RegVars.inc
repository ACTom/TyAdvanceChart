{ register variables from here to the include tyControls.RegVarsEnd.inc, as tyControls.Painter's HairSegment
  has them in TyControls: at FPC's default level every Double local of a routine lives on the stack. A 64-bit
  register holds a Double exactly as memory does, so on x86-64, where Doubles are SSE values, this changes the
  speed only. Lazarus side; the Delphi side of this file lives outside TyControls. }
{$push}
{$IFDEF CPUX86_64}{$OPTIMIZATION REGVAR}{$ENDIF}
