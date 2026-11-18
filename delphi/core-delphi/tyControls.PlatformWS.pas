unit tyControls.PlatformWS;
{ Delphi side: the one thing tyControls.SystemTheme needs from this unit. The Lazarus side is TyControls' own
  tyControls.PlatformWS, which is not part of the copy. }
{$I tyControls.Compiler.inc}
interface

{ Whether the system colours follow the desktop's colour scheme. False, what TyControls answers for every
  widgetset but Qt, Win32 among them: on Windows SystemTheme reads the registry instead. }
function TySysColorsTrackDesktop: Boolean;

implementation

function TySysColorsTrackDesktop: Boolean;
begin
  Result := False;
end;

end.
