unit tyControls.AdvanceChart.DeepSame;
{$I ../tyControls.AdvanceChart.Compiler.inc}
{ TWO VALUES OF ONE TYPE COMPARED FIELD BY FIELD, Lazarus' side: what
  AdvanceChart.DirtyRect's change detection asks (TyElementsSame: is this
  element the one painted last frame?). It walks FPC's run-time type
  information -- TTypeData's TotalFieldCount and the managed-field table that
  lists every field of a record with its offset -- which Delphi lays out
  otherwise, so the unit exists twice (same name, another folder): the
  Delphi side, delphi/chart/, walks Delphi's record RTTI and gives the same
  answers. Moved here from AdvanceChart.DirtyRect as it stood (OrdSize and
  TyDeepSame, byte for byte); DirtyRect still declares TyDeepSame and
  forwards to this one. }
interface

uses
  TypInfo;

{ two values of one type, field by field through the RTTI: strings and
  dynamic arrays by content, numbers by their bytes (so NaN is NaN and -0
  is not 0 -- a difference is only ever an extra repaint). A type the walk
  does not know answers False, which is the safe side. }
function TyDeepSame(A, B: Pointer; ATypeInfo: PTypeInfo): Boolean;

implementation

function OrdSize(AOrd: TOrdType): Integer;
begin
  case AOrd of
    otSByte, otUByte: Result := 1;
    otSWord, otUWord: Result := 2;
    otSLong, otULong: Result := 4;
  else
    Result := 8;
  end;
end;

function TyDeepSame(A, B: Pointer; ATypeInfo: PTypeInfo): Boolean;
var
  td: PTypeData;
  mf: PManagedField;
  i, n, sz: IntPtr;
  ti: PTypeInfo;
  pa, pb: Pointer;
begin
  if (ATypeInfo = nil) or (A = nil) or (B = nil) then Exit(False);
  td := GetTypeData(ATypeInfo);
  case ATypeInfo^.Kind of
    tkRecord, tkObject:
      begin
        { every field, managed or not: FPC lists them all with their
          offsets, so padding never takes part }
        mf := PManagedField(PByte(@td^.TotalFieldCount) + SizeOf(td^.TotalFieldCount));
        for i := 0 to td^.TotalFieldCount - 1 do
        begin
          if not TyDeepSame(PByte(A) + mf^.FldOffset, PByte(B) + mf^.FldOffset,
            mf^.TypeRef) then Exit(False);
          Inc(mf);
        end;
        Result := True;
      end;
    tkArray:
      begin
        n := td^.ArrayData.ElCount;
        if n <= 0 then Exit(True);
        sz := td^.ArrayData.Size div n;
        ti := td^.ArrayData.ElType;
        for i := 0 to n - 1 do
          if not TyDeepSame(PByte(A) + i * sz, PByte(B) + i * sz, ti) then Exit(False);
        Result := True;
      end;
    tkDynArray:
      begin
        pa := PPointer(A)^;
        pb := PPointer(B)^;
        if pa = pb then Exit(True);
        n := DynArraySize(pa);
        if n <> DynArraySize(pb) then Exit(False);
        sz := td^.elSize;
        ti := td^.elType2;
        for i := 0 to n - 1 do
          if not TyDeepSame(PByte(pa) + i * sz, PByte(pb) + i * sz, ti) then Exit(False);
        Result := True;
      end;
    tkAString:
      Result := PAnsiString(A)^ = PAnsiString(B)^;
    tkUString:
      Result := PUnicodeString(A)^ = PUnicodeString(B)^;
    tkWString:
      Result := PWideString(A)^ = PWideString(B)^;
    tkSString:
      Result := PShortString(A)^ = PShortString(B)^;
    tkInteger, tkChar, tkEnumeration, tkBool, tkWChar:
      Result := CompareByte(A^, B^, OrdSize(td^.OrdType)) = 0;
    tkSet:
      Result := CompareByte(A^, B^, td^.SetSize) = 0;
    tkFloat:
      case td^.FloatType of
        ftSingle: Result := CompareByte(A^, B^, 4) = 0;
        ftDouble, ftComp, ftCurr: Result := CompareByte(A^, B^, 8) = 0;
      else
        Result := CompareByte(A^, B^, SizeOf(Extended)) = 0;
      end;
    tkInt64, tkQWord:
      Result := CompareByte(A^, B^, 8) = 0;
    tkPointer, tkClass, tkClassRef, tkInterface, tkInterfaceRaw, tkProcVar:
      Result := PPointer(A)^ = PPointer(B)^;
    tkMethod:
      Result := CompareByte(A^, B^, 2 * SizeOf(Pointer)) = 0;
  else
    Result := False;
  end;
end;


end.
