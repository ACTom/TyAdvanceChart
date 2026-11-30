{ compiler settings shared by the core units. Delphi side; the Lazarus side of this file is in delphi/core/lazarus.
  The units test WINDOWS, the name FPC defines for the system Delphi calls MSWINDOWS, so it is defined here.
  DARWIN is not: tyControls.SystemTheme's DARWIN code needs MacOSAll, an FPC unit, so on macOS Delphi takes
  the units' branches for other systems. delphi/core/README.md says what that leaves out.
  EXCESSPRECISION OFF makes dcc64 round each Single operation to Single, as FPC does, the same switch as
  in the chart's tyControls.AdvanceChart.Compiler.inc (by default dcc64 computes Single expressions in
  double precision; the copy computes colours and opacities in Single). }
{$POINTERMATH ON}
{$EXCESSPRECISION OFF}
{$IFDEF MSWINDOWS}{$DEFINE WINDOWS}{$ENDIF}
