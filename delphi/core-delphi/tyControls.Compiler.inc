{ compiler settings shared by the core units. Delphi side; the Lazarus side of this file is in delphi/core/lazarus.
  The units test WINDOWS and DARWIN, the names FPC defines; Delphi calls those systems MSWINDOWS and MACOS. }
{$POINTERMATH ON}
{$IFDEF MSWINDOWS}{$DEFINE WINDOWS}{$ENDIF}
{$IFDEF MACOS}{$DEFINE DARWIN}{$ENDIF}
