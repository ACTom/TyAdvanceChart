{ Section selftest: the transcript's own tools, compared on every compiler. NumDigestAdd on three of
  FNV-1a 64's published test vectors: '' (CBF29CE484222325), 'a' (AF63DC4C8601EC8C) and 'foobar'
  (85944171F73967E8), each added in one call; then the first three numbers of NumNext from the seed. }

function SelfTestDigest(const AText: string): string;
var
  bytes: array[0..7] of Byte;
  d: UInt64;
  i: Integer;
begin
  for i := 1 to Length(AText) do
    bytes[i - 1] := Ord(AText[i]);
  d := cNumDigestStart;
  NumDigestAdd(d, bytes, Length(AText));
  Result := NumHex(d);
end;

procedure SectionSelfTest;
var
  i: Integer;
begin
  BeginSection('selftest');
  NextCase;
  Line('fnv1a empty ' + SelfTestDigest(''));
  NextCase;
  Line('fnv1a a ' + SelfTestDigest('a'));
  NextCase;
  Line('fnv1a foobar ' + SelfTestDigest('foobar'));
  for i := 1 to 3 do
  begin
    NextCase;
    Line('next ' + IntToStr(i) + ' ' + NumHex(NumNext));
  end;
end;
