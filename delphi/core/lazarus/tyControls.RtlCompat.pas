unit tyControls.RtlCompat;
{ Lazarus side of a unit that exists twice. Under Delphi, the other side (delphi/core-delphi) declares the
  names FPC's RTL has and Delphi's lacks: LineEnding, TStringArray, TFPList, SizeInt, PtrInt, PtrUInt and
  what tyControls.Types uses of TReader. FPC has all of them, so this side declares nothing. }
{$I tyControls.Compiler.inc}
interface

implementation

end.
