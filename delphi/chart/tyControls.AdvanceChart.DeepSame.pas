unit tyControls.AdvanceChart.DeepSame;

{ TWO VALUES OF ONE TYPE COMPARED FIELD BY FIELD, Delphi's side: what
  AdvanceChart.DirtyRect's change detection asks (TyElementsSame: is this element the
  one painted last frame?). The Lazarus side of this unit (same name, source/lazarus/)
  walks FPC's run-time type information, whose record data lists every field with its
  offset (TotalFieldCount). Delphi's classic record data lists only the managed fields;
  every field, with its offset and its type, is in the extended part, which System.Rtti
  reads (TRttiRecordType.GetFields; Delphi emits it for the fields of a record by
  default). This unit gives the answers the Lazarus side gives, kind for kind:

    a record        every field the same (their types' rules), padding never read;
    a static array  every element the same (ElCount elements of Size div ElCount bytes);
    a dynamic array the same array, or as many elements, each the same;
    a string        the same text (AnsiString, UnicodeString, WideString, ShortString);
    an ordinal      the same bytes, as many as its ordinal type holds (Delphi's Boolean is
                    an enumeration of one byte, FPC's a tkBool of one: the same bytes);
    a set           the same bytes, as many as the set takes;
    a float         the same bytes (Single 4, Double, Comp and Currency 8, Extended its own
                    size): NaN is NaN and -0 is not 0, as on Lazarus;
    an Int64        the same 8 bytes;
    a pointer, a class, a class reference, an interface, a procedure: the same pointer;
    a method        the same code and data pointers;
  and any other kind (a variant) False, the safe side.

  A FIELD OF AN ANONYMOUS TYPE. Delphi gives no type information to a field declared with
  an anonymous unmanaged type (Paint's `M: array[0..5] of Double`, ZrPath's `V: array[0..7]
  of Double`, ...: sixteen such fields under TTyChartElement); FPC gives it one, and the
  Lazarus side compares it element by element, each element by its bytes. Such a field is
  compared here by its bytes as one block, from its offset to the next field's (or to the
  end of the record) -- the same answer for an array of numbers, which ends where the next
  field begins (an array of Double is a multiple of 8 bytes long and 8-aligned, so no
  padding follows it); every such field under TTyChartElement is one (compared with the
  Lazarus side, case for case over TTyChartElement and TTyChartViews, when this unit was
  written). A record's fields are read from System.Rtti once per type and kept (guarded:
  another thread may ask).

  FAIL SAFE. The walk depends on that field information, which a unit can turn off (the RTTI
  directive with an empty or narrower FIELDS set). A record type of non-zero size whose fields
  the RTTI does not give -- none at all; or not every field of the classic managed-field table
  (always there) at its offset; or a gap of 8 bytes or more between the fields it gives, before
  the first or after the last (more than alignment can pad: a field is missing) -- answers
  "different" (False) for any two values, and so does every record holding one: an extra
  repaint, never a missed one. }

{$EXCESSPRECISION OFF}
{$POINTERMATH ON}

interface

uses
  System.TypInfo;

{ two values of one type, field by field through the RTTI: strings and dynamic arrays by
  content, numbers by their bytes (so NaN is NaN and -0 is not 0 -- a difference is only
  ever an extra repaint). A type the walk does not know answers False, which is the safe
  side. }
function TyDeepSame(A, B: Pointer; ATypeInfo: PTypeInfo): Boolean;

implementation

uses
  System.SysUtils, System.Rtti, System.Generics.Collections;

type
  TDeepField = record
    Offset: NativeInt;
    TypeInfo: PTypeInfo;   // nil: a field of an anonymous type, compared by its bytes
    Size: NativeInt;       // that field's bytes: to the next field, or to the record's end
  end;
  TDeepFields = TArray<TDeepField>;
  { a record type as the walk reads it: Known False when its field information is missing or
    incomplete (the values are then "different") }
  TDeepRecord = record
    Known: Boolean;
    Fields: TDeepFields;
  end;

var
  GFields: TDictionary<PTypeInfo, TDeepRecord> = nil;
  GLock: TObject = nil;

{ whether AFields (sizes filled in) are every field of a record of ARecSize bytes whose classic
  record data is ATypeData: each managed field there at its offset, no gap of 8 bytes or more }
function FieldsComplete(const AFields: TDeepFields; ARecSize: NativeInt; ATypeData: PTypeData): Boolean;
const
  cMaxPad = 8;   // more than 8-byte alignment can pad: a field is missing there
var
  mf: PManagedField;
  i, k, found: Integer;
  covered, start, stop: NativeInt;
begin
  Result := False;
  if ARecSize <= 0 then Exit(True);
  if Length(AFields) = 0 then Exit;
  { the managed-field table is emitted whatever the RTTI directive says }
  mf := PManagedField(PByte(@ATypeData^.ManagedFldCount) + SizeOf(ATypeData^.ManagedFldCount));
  for i := 0 to ATypeData^.ManagedFldCount - 1 do
  begin
    found := -1;
    for k := 0 to High(AFields) do
      if AFields[k].Offset = mf^.FldOffset then found := k;
    if found < 0 then Exit;
    Inc(mf);
  end;
  { the fields, walked by offset, cover the record but for alignment's padding }
  covered := 0;
  repeat
    start := -1;
    stop := 0;
    for k := 0 to High(AFields) do
      if (AFields[k].Offset >= covered) and ((start < 0) or (AFields[k].Offset < start)) then
      begin
        start := AFields[k].Offset;
        stop := start + AFields[k].Size;
      end;
    if start < 0 then Break;
    if start - covered >= cMaxPad then Exit;
    if stop <= start then stop := start + 1;
    covered := stop;
  until covered >= ARecSize;
  Result := ARecSize - covered < cMaxPad;
end;

{ the fields of a record type, with their offsets, types and sizes, read once }
function RecordFields(ATypeInfo: PTypeInfo): TDeepRecord;
var
  ctx: TRttiContext;
  t: TRttiType;
  fields: TArray<TRttiField>;
  i, k: Integer;
  next: NativeInt;
begin
  TMonitor.Enter(GLock);
  try
    if GFields.TryGetValue(ATypeInfo, Result) then Exit;
    Result.Known := False;
    Result.Fields := nil;
    ctx := TRttiContext.Create;
    try
      t := ctx.GetType(ATypeInfo);
      if t is TRttiRecordType then
      begin
        fields := TRttiRecordType(t).GetFields;
        SetLength(Result.Fields, Length(fields));
        for i := 0 to High(fields) do
        begin
          Result.Fields[i].Offset := fields[i].Offset;
          if fields[i].FieldType <> nil then
          begin
            Result.Fields[i].TypeInfo := fields[i].FieldType.Handle;
            Result.Fields[i].Size := fields[i].FieldType.TypeSize;
          end
          else
          begin
            Result.Fields[i].TypeInfo := nil;
            next := t.TypeSize;
            for k := 0 to High(fields) do
              if (fields[k].Offset > fields[i].Offset) and (fields[k].Offset < next) then
                next := fields[k].Offset;
            Result.Fields[i].Size := next - fields[i].Offset;
          end;
        end;
        Result.Known := FieldsComplete(Result.Fields, t.TypeSize, GetTypeData(ATypeInfo));
      end;
    finally
      ctx.Free;
    end;
    GFields.Add(ATypeInfo, Result);
  finally
    TMonitor.Exit(GLock);
  end;
end;

{ the Lazarus side's OrdSize }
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
  rec: TDeepRecord;
  i, n, sz: NativeInt;
  ti: PTypeInfo;
  pa, pb: Pointer;
begin
  if (ATypeInfo = nil) or (A = nil) or (B = nil) then Exit(False);
  td := GetTypeData(ATypeInfo);
  case ATypeInfo^.Kind of
    tkRecord, tkMRecord:
      begin
        { every field, managed or not, by its offset: padding never takes part; a record
          whose fields the RTTI does not give in full is "different" (FAIL SAFE above) }
        rec := RecordFields(ATypeInfo);
        if not rec.Known then Exit(False);
        for i := 0 to High(rec.Fields) do
          if rec.Fields[i].TypeInfo = nil then
          begin
            if (rec.Fields[i].Size <= 0) or not CompareMem(PByte(A) + rec.Fields[i].Offset,
              PByte(B) + rec.Fields[i].Offset, rec.Fields[i].Size) then Exit(False);
          end
          else if not TyDeepSame(PByte(A) + rec.Fields[i].Offset, PByte(B) + rec.Fields[i].Offset,
            rec.Fields[i].TypeInfo) then Exit(False);
        Result := True;
      end;
    tkArray:
      begin
        n := td^.ArrayData.ElCount;
        if n <= 0 then Exit(True);
        sz := td^.ArrayData.Size div n;
        if td^.ArrayData.ElType = nil then Exit(False);
        ti := td^.ArrayData.ElType^;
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
        if td^.elType2 = nil then Exit(False);
        ti := td^.elType2^;
        for i := 0 to n - 1 do
          if not TyDeepSame(PByte(pa) + i * sz, PByte(pb) + i * sz, ti) then Exit(False);
        Result := True;
      end;
    tkLString:
      Result := PRawByteString(A)^ = PRawByteString(B)^;
    tkUString:
      Result := PUnicodeString(A)^ = PUnicodeString(B)^;
    tkWString:
      Result := PWideString(A)^ = PWideString(B)^;
    tkString:
      Result := PShortString(A)^ = PShortString(B)^;
    tkInteger, tkChar, tkEnumeration, tkWChar:
      Result := CompareMem(A, B, OrdSize(td^.OrdType));
    tkSet:
      Result := CompareMem(A, B, SizeOfSet(ATypeInfo));
    tkFloat:
      case td^.FloatType of
        ftSingle: Result := CompareMem(A, B, 4);
        ftDouble, ftComp, ftCurr: Result := CompareMem(A, B, 8);
      else
        Result := CompareMem(A, B, SizeOf(Extended));
      end;
    tkInt64:
      Result := CompareMem(A, B, 8);
    tkPointer, tkClass, tkClassRef, tkInterface, tkProcedure:
      Result := PPointer(A)^ = PPointer(B)^;
    tkMethod:
      Result := CompareMem(A, B, 2 * SizeOf(Pointer));
  else
    Result := False;
  end;
end;

initialization
  GLock := TObject.Create;
  GFields := TDictionary<PTypeInfo, TDeepRecord>.Create;

finalization
  FreeAndNil(GFields);
  FreeAndNil(GLock);

end.
