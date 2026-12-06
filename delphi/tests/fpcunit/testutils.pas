{ testutils for Delphi: Free Pascal 3.2.2's testutils (packages/fcl-fpcunit/src/testutils.pp) for the
  Delphi stand-in of fpcunit (delphi/tests/fpcunit/fpcunit.pas says what that is and why).

  Follows testutils.pp:
  - GetMethodList: the published methods of a class, walking from the class to its ancestors; a name met
    again (a published method the class overrides) is taken out where it was and added again, so it ends
    up where the ancestor has it, as FPC's does. Delphi's published method table (the classic part of
    vmtMethodTable: a count, then entries of size, code address and name) takes the place of FPC's
    vMethodTable; the extended RTTI after it is not read. The list's objects are the code addresses.
  - FreeObjects (of a TList; FPC's takes a TFPList).
  - TNoRefCountObject: an object whose IInterface does no reference counting.
  Not done: nothing else is in testutils.pp. }
unit testutils;

interface

uses
  Classes, SysUtils;

type
  TNoRefCountObject = class(TObject, IInterface)
  protected
    function QueryInterface(const IID: TGUID; out Obj): HResult; virtual; stdcall;
    function _AddRef: Integer; stdcall;
    function _Release: Integer; stdcall;
  end;

procedure FreeObjects(List: TList);
procedure GetMethodList(AObject: TObject; AList: TStrings); overload;
procedure GetMethodList(AClass: TClass; AList: TStrings); overload;

implementation

function TNoRefCountObject.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if GetInterface(IID, Obj) then
    Result := 0
  else
    Result := HResult($80004002);
end;

function TNoRefCountObject._AddRef: Integer;
begin
  Result := -1;
end;

function TNoRefCountObject._Release: Integer;
begin
  Result := -1;
end;

procedure GetMethodList(AObject: TObject; AList: TStrings);
begin
  GetMethodList(AObject.ClassType, AList);
end;

procedure GetMethodList(AClass: TClass; AList: TStrings);
var
  table, entry: PByte;
  count, i, idx: Integer;
  name: string;
  c: TClass;
begin
  AList.Clear;
  c := AClass;
  while c <> nil do
  begin
    table := PPointer(PByte(c) + vmtMethodTable)^;
    if table <> nil then
    begin
      count := PWord(table)^;
      entry := table + SizeOf(Word);
      for i := 0 to count - 1 do
      begin
        name := UTF8ToString(PShortString(entry + SizeOf(Word) + SizeOf(Pointer))^);
        idx := AList.IndexOf(name);
        if idx <> -1 then
          AList.Delete(idx);
        AList.AddObject(name, TObject(PPointer(entry + SizeOf(Word))^));
        Inc(entry, PWord(entry)^);
      end;
    end;
    c := c.ClassParent;
  end;
end;

procedure FreeObjects(List: TList);
var
  i: Integer;
begin
  for i := 0 to List.Count - 1 do
    TObject(List.Items[i]).Free;
end;

end.
