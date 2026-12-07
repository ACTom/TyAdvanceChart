unit tyControls.AdvanceChart.ImageCache;
{$I tyControls.AdvanceChart.Compiler.inc}
{ [F6a] THE PICTURES A CHART OPTION NAMES, the part that needs no image list:
  a `data:` URL, a picture the chart made itself, and the host's answer for
  anything else.

  Upstream takes an image as a URL and loads it; the port fetches nothing.
  What answers here:

    data:image/png;base64,...   decoded once and kept (the pattern image of
                                batch 105, moved here from AdvanceChart.Render);
    a picture the chart made    a heatmap layer, a decal's own picture, kept
                                under a 'data:' key no decoder reads
                                (TyChartImageRegisterBitmap);
    image://mapList/12          the 13th image of an image list -- answered by
                                the image lists' hooks (TyChartImageSetListHooks:
                                AdvanceChart.Images installs them on Lazarus),
                                which find the list and make its picture; where
                                none is installed, or none finds a list of that
                                name, the reference is the host's to answer, as
                                a list nobody has is. `mapList/12` without the
                                prefix is the same reference where an option
                                takes a bare URL (a pattern's `image`, a graphic
                                image's `style.image`).

  `image://data:...` is the data URL. Anything else -- an http URL, a file
  path -- is no picture: upstream's image that has not loaded yet.
  [R2-J2] ... unless the chart's OnResolveImage answers it: the URL (without
  an `image://` in front) is handed to the RESOLVER of the scope (the chart
  that opened it), which asks the host once and keeps the answer -- the
  chart itself still loads nothing.

  Moved out of AdvanceChart.Images, which keeps the image lists (an LCL
  matter) and forwards every name declared here. }
interface

uses
  Classes, SysUtils, tyControls.Bitmap;

type
  { [R2-J2] A URL the chart cannot load itself, answered: the bitmap (the
    resolver's -- do not free it, do not keep it past the scope), or nil }
  TTyChartImageUrlResolver = function(const AUrl: string): TTyBitmap of object;

{ the resolver a URL goes to inside a chart's scope; Enter answers the one
  it replaced, which Leave puts back }
function TyChartImageResolverEnter(AResolver: TTyChartImageUrlResolver): TTyChartImageUrlResolver;
procedure TyChartImageResolverLeave(APrevious: TTyChartImageUrlResolver);

{ `image://name/index` or `name/index`: the name and the index; False for
  anything else (a data URL, an http URL, a name with characters a
  component name cannot have, a negative or missing index) }
function TyChartImageListRef(const ASource: string; out AName: string;
  out AIndex: Integer): Boolean;

{ THE PICTURE for a source, at the resolution for ADevicePx device pixels of
  width (0 or less: the list's own width), or nil (no such picture). The
  bitmap is the cache's: do not free it, do not keep it past the next
  resolve. ANatW, ANatH: its natural size in CSS px (0 when nil). }
function TyChartImage(const ASource: string; ADevicePx: Double;
  out ANatW, ANatH: Double): TTyBitmap;
{ the natural size alone }
function TyChartImageSize(const ASource: string; out AW, AH: Double): Boolean;

{ [Batch 152] an image the chart made itself (a heatmap layer), kept under
  AKey -- a 'data:' key no decoder reads -- for TyChartImage to answer; the
  cache owns ABmp }
procedure TyChartImageRegisterBitmap(const AKey: string; ABmp: TTyBitmap);

{ [R2-F] WHAT A PICTURE OF AN IMAGE LIST IS NOW, for a cache built on top of
  one (a decal's tile): '' for a source that is no list reference (a data
  URL is its own content), '-' for a reference that finds no list, else what
  the image lists' stamp hook answers (AdvanceChart.Images: the list it
  finds, the generation of the lists' pictures and the picture's own
  content). Equal stamps, the same picture. }
function TyChartImageStamp(const ASource: string): string;

type
  { THE IMAGE LISTS' HOOKS, for a list reference AName / AIndex. Picture and
    Size answer False when no list answers to AName (the host's resolver is
    asked then); True when one does, with what that list has: Picture its
    picture of AIndex at the resolution for ADevicePx device px (nil: none)
    and its natural size (0 without a picture), Size in AHas whether it has
    the picture and in AW, AH its natural size (0 when not). Stamp: the
    picture's stamp, '-' when no list answers. }
  TTyChartImageListPicture = function(const AName: string; AIndex: Integer;
    ADevicePx: Double; out AImage: TTyBitmap; out ANatW, ANatH: Double): Boolean;
  TTyChartImageListSize = function(const AName: string; AIndex: Integer;
    out AHas: Boolean; out AW, AH: Double): Boolean;
  TTyChartImageListStamp = function(const AName: string; AIndex: Integer): string;

{ installs the image lists' hooks (nil, nil, nil: none -- every list
  reference is the host's to answer) }
procedure TyChartImageSetListHooks(APicture: TTyChartImageListPicture;
  ASize: TTyChartImageListSize; AStamp: TTyChartImageListStamp);

implementation

uses tyControls.AdvanceChart.Symbol;

var
  GDataCache: TStringList = nil;  { data URL -> TTyBitmap (or nil), owned }
  { [R2-J2] the scope's URL resolver }
  GResolver: TTyChartImageUrlResolver = nil;
  { the image lists' hooks }
  GListPicture: TTyChartImageListPicture = nil;
  GListSize: TTyChartImageListSize = nil;
  GListStamp: TTyChartImageListStamp = nil;

function NewCache(AOwns: Boolean): TStringList;
begin
  Result := TStringList.Create;
  Result.OwnsObjects := AOwns;
  { by bytes, as upstream keys a name: the locale compare took
    U+00C5 and U+212B for one letter, and whatever came after [P2] }
  Result.UseLocale := False;
  Result.Sorted := True;
  Result.CaseSensitive := True;
  Result.Duplicates := dupIgnore;
end;

procedure TyChartImageSetListHooks(APicture: TTyChartImageListPicture;
  ASize: TTyChartImageListSize; AStamp: TTyChartImageListStamp);
begin
  GListPicture := APicture;
  GListSize := ASize;
  GListStamp := AStamp;
end;

function TyChartImageResolverEnter(AResolver: TTyChartImageUrlResolver): TTyChartImageUrlResolver;
begin
  Result := GResolver;
  GResolver := AResolver;
end;

procedure TyChartImageResolverLeave(APrevious: TTyChartImageUrlResolver);
begin
  GResolver := APrevious;
end;

{ [R2-J2] what the scope's resolver answers for a URL, nil without one }
function ResolvedImage(const AUrl: string): TTyBitmap;
begin
  Result := nil;
  if Assigned(GResolver) and (AUrl <> '') then Result := GResolver(AUrl);
end;

{ ---- names ---- }

function TyChartImageListRef(const ASource: string; out AName: string;
  out AIndex: Integer): Boolean;
var
  s: string;
  slash, i, v: Integer;
begin
  Result := False;
  AName := '';
  AIndex := -1;
  s := ASource;
  if Copy(s, 1, 8) = 'image://' then Delete(s, 1, 8);
  slash := Pos('/', s);
  if (slash <= 1) or (slash = Length(s)) then Exit;
  { a component name: a letter or an underscore, then letters, digits and
    underscores }
  if not (s[1] in ['A'..'Z', 'a'..'z', '_']) then Exit;
  for i := 2 to slash - 1 do
    if not (s[i] in ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Exit;
  v := 0;
  for i := slash + 1 to Length(s) do
  begin
    if not (s[i] in ['0'..'9']) then Exit;
    if v > 100000000 then Exit;
    v := v * 10 + Ord(s[i]) - Ord('0');
  end;
  AName := Copy(s, 1, slash - 1);
  AIndex := v;
  Result := True;
end;

{ ---- the pictures ---- }

{ THE BYTES OF BASE64 TEXT, as FPC's DecodeStringBase64(AText) gives them
  (fcl-base base64.pp: DecodeStringBase64 420-449 with TBase64DecodingStream
  in its MIME mode, GetSize 214-264 and Read 297-400, read through
  TStream.CopyFrom, rtl/objpas/classes/streams.inc 211-253), written out so
  that both compilers decode alike: the text padded with '=' to a whole
  number of 4 characters; the size announced by counting the alphabet's
  characters up to a '=' (in blocks of 1024, as GetSize reads them); then
  every 4 characters of the alphabet (anything else skipped) give 3 bytes, a
  '=' ending the data. Raises EReadError where CopyFrom raises -- fewer bytes
  than announced, or none -- which a caller's except takes as a picture that
  does not decode. A character is one of the string's: on FPC a byte of the
  UTF-8 text, on Delphi a UTF-16 unit; they differ only for text that is not
  ASCII, whose characters are never base64's. }
function DecodeBase64(const AText: string): TBytes;
const
  NA = 85;   { not in the alphabet }
  PC = 255;  { the padding character }
var
  sd: string;
  len, p, cnt, i, size, need, curPos, bufPos, toRead, orgToRead, haveRead,
    readOK, n: Integer;
  c: Char;
  b: Byte;
  readBuf: array[0..3] of Byte;
  buf: array[0..2] of Byte;

  function ValueOf(AChar: Char): Byte;
  begin
    case AChar of
      'A'..'Z': Result := Ord(AChar) - Ord('A');
      'a'..'z': Result := Ord(AChar) - Ord('a') + 26;
      '0'..'9': Result := Ord(AChar) - Ord('0') + 52;
      '+': Result := 62;
      '/': Result := 63;
      '=': Result := PC;
    else
      Result := NA;
    end;
  end;

  procedure DetectedEnd(ASize: Integer);
  begin
    size := ASize;
    if curPos + need > size then need := size - curPos;
  end;

begin
  Result := nil;
  if AText = '' then Exit;
  sd := AText;
  while Length(sd) mod 4 > 0 do sd := sd + '=';
  len := Length(sd);
  { GetSize: the alphabet's characters but '=' up to a '=' }
  size := 0;
  c := #0;
  p := 1;
  repeat
    cnt := len - p + 1;
    if cnt > 1024 then cnt := 1024;
    for i := 0 to cnt - 1 do
    begin
      c := sd[p + i];
      if (ValueOf(c) <> NA) and (c <> '=') then
        Inc(size)
      else if c = '=' then
        Break;
    end;
    Inc(p, cnt);
  until cnt = 0;
  if c = '=' then
  begin
    if size mod 4 <= 1 then size := (size div 4) * 3
    else size := (size div 4) * 3 + size mod 4 - 1;
  end
  else
    size := (size div 4) * 3;
  { CopyFrom of no bytes asks the decoder to seek, which it cannot }
  if size <= 0 then raise EReadError.Create('base64: nothing to decode');
  { Read }
  SetLength(Result, size);
  need := size;
  n := 0;
  curPos := 0;
  bufPos := 3;
  p := 1;
  while True do
  begin
    if bufPos > 2 then
    begin
      bufPos := 0;
      toRead := 4;
      readOK := 0;
      while toRead > 0 do
      begin
        orgToRead := toRead;
        haveRead := len - p + 1;
        if haveRead > toRead then haveRead := toRead;
        for i := 0 to haveRead - 1 do
        begin
          b := ValueOf(sd[p + i]);
          if b <> NA then
          begin
            readBuf[readOK] := b;
            Inc(readOK);
            Dec(toRead);
          end;
        end;
        Inc(p, haveRead);
        if haveRead <> orgToRead then
        begin
          for i := readOK to 3 do readBuf[i] := 0;
          Break;
        end;
      end;
      if readOK = 0 then
        DetectedEnd(curPos)
      else if (readBuf[0] = PC) or (readBuf[1] = PC) then
        DetectedEnd(curPos)
      else if readBuf[2] = PC then
        DetectedEnd(curPos + 1)
      else if readBuf[3] = PC then
        DetectedEnd(curPos + 2);
      buf[0] := Byte(((readBuf[0] shl 2) or (readBuf[1] shr 4)) and $FF);
      buf[1] := Byte((((readBuf[1] and 15) shl 4) or (readBuf[2] shr 2)) and $FF);
      buf[2] := Byte((((readBuf[2] and 3) shl 6) or readBuf[3]) and $FF);
    end;
    if need <= 0 then Break;
    Result[n] := buf[bufPos];
    Inc(n);
    Inc(bufPos);
    Inc(curPos);
    Dec(need);
  end;
  if n < Length(Result) then raise EReadError.Create('base64: the data ends early');
end;

function DataImage(const ASource: string): TTyBitmap;
var
  k, comma: Integer;
  head: string;
  raw: TBytes;
  ms: TBytesStream;
  bmp: TTyBitmap;
begin
  Result := nil;
  if Copy(ASource, 1, 5) <> 'data:' then Exit;
  if GDataCache = nil then GDataCache := NewCache(True);
  if GDataCache.Find(ASource, k) then
    Exit(TTyBitmap(GDataCache.Objects[k]));
  comma := Pos(',', ASource);
  if comma <= 0 then Exit;
  head := LowerCase(Copy(ASource, 1, comma - 1));
  if (Length(head) < 7) or (Copy(head, Length(head) - 6, 7) <> ';base64') then Exit;
  bmp := nil;
  try
    raw := DecodeBase64(Copy(ASource, comma + 1, MaxInt));
    ms := TBytesStream.Create(raw);
    try
      bmp := TTyBitmap.Create(ms);
    finally
      ms.Free;
    end;
  except
    FreeAndNil(bmp);
  end;
  { kept even when it failed, so a broken image is not decoded every frame;
    a long-running chart cycling through patterns does not grow forever }
  if GDataCache.Count >= 64 then GDataCache.Clear;
  GDataCache.AddObject(ASource, bmp);
  Result := bmp;
end;

function TyChartImage(const ASource: string; ADevicePx: Double;
  out ANatW, ANatH: Double): TTyBitmap;
var
  s, nm: string;
  idx: Integer;
begin
  Result := nil;
  ANatW := 0;
  ANatH := 0;
  s := ASource;
  if Copy(s, 1, 8) = 'image://' then Delete(s, 1, 8);
  if Copy(s, 1, 5) = 'data:' then
  begin
    Result := DataImage(s);
    if Result <> nil then
    begin
      ANatW := Result.Width;
      ANatH := Result.Height;
    end;
    Exit;
  end;
  { a list's picture, where a list answers to the name }
  if TyChartImageListRef(s, nm, idx) and Assigned(GListPicture)
    and GListPicture(nm, idx, ADevicePx, Result, ANatW, ANatH) then
    Exit;
  { [R2-J2] a URL, or a list nobody has: the host's answer }
  Result := ResolvedImage(s);
  if Result <> nil then
  begin
    ANatW := Result.Width;
    ANatH := Result.Height;
  end;
end;

function TyChartImageSize(const ASource: string; out AW, AH: Double): Boolean;
var
  s, nm: string;
  idx: Integer;
  bmp: TTyBitmap;
  has: Boolean;
begin
  AW := 0;
  AH := 0;
  s := ASource;
  if Copy(s, 1, 8) = 'image://' then Delete(s, 1, 8);
  if Copy(s, 1, 5) = 'data:' then
  begin
    bmp := DataImage(s);
    Result := bmp <> nil;
    if Result then
    begin
      AW := bmp.Width;
      AH := bmp.Height;
    end;
    Exit;
  end;
  { a list's size, where a list answers to the name }
  if TyChartImageListRef(s, nm, idx) and Assigned(GListSize)
    and GListSize(nm, idx, has, AW, AH) then
    Exit(has);
  { [R2-J2] the host's answer for a URL }
  bmp := ResolvedImage(s);
  Result := bmp <> nil;
  if Result then
  begin
    AW := bmp.Width;
    AH := bmp.Height;
  end;
end;

procedure TyChartImageRegisterBitmap(const AKey: string; ABmp: TTyBitmap);
var k: Integer;
begin
  if GDataCache = nil then GDataCache := NewCache(True);
  if GDataCache.Find(AKey, k) then
  begin
    ABmp.Free;
    Exit;
  end;
  if GDataCache.Count >= 64 then GDataCache.Clear;
  GDataCache.AddObject(AKey, ABmp);
end;

function TyChartImageStamp(const ASource: string): string;
var
  nm: string;
  idx: Integer;
begin
  Result := '';
  if not TyChartImageListRef(ASource, nm, idx) then Exit;
  if Assigned(GListStamp) then Result := GListStamp(nm, idx)
  else Result := '-';
end;

initialization
  { the pure symbol unit's natural size (symbolKeepAspect) }
  TySymbolImageSize := @TyChartImageSize;

finalization
  TySymbolImageSize := nil;
  FreeAndNil(GDataCache);
end.
