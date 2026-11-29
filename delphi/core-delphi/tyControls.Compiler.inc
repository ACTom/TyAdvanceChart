{ compiler settings shared by the core units. Delphi side; the Lazarus side of this file is in delphi/core/lazarus.
  The units test WINDOWS, the name FPC defines for the system Delphi calls MSWINDOWS, so it is defined here.
  DARWIN is not: tyControls.SystemTheme's DARWIN code needs MacOSAll, an FPC unit, so on macOS Delphi takes
  the units' branches for other systems. delphi/core/README.md says what that leaves out. }
{$POINTERMATH ON}
{$IFDEF MSWINDOWS}{$DEFINE WINDOWS}{$ENDIF}
