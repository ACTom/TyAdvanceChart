unit tyControls.AdvanceChart.Images;
{$I ../tyControls.AdvanceChart.Compiler.inc}
{ [F6a] THE PICTURES A CHART OPTION NAMES: a `data:` URL, and an image of
  a TImageList named `image://<list>/<index>`.

  Upstream takes an image as a URL and loads it; the port fetches nothing.
  Two kinds of source answer here:

    data:image/png;base64,...   decoded once and kept (the pattern image of
                                batch 105, moved here from AdvanceChart.Render);
    image://mapList/12          the 13th image of the image list that answers
                                to `mapList` -- the name registered with
                                TyChartRegisterImageList, else a
                                TCustomImageList component of that Name on the
                                chart's Owner (a form or a frame: the designer
                                finds it too). `mapList/12` without the prefix
                                is the same reference where an option takes a
                                bare URL (a pattern's `image`, a graphic
                                image's `style.image`).

  `image://data:...` is the data URL. Anything else -- an http URL, a file
  path -- is no picture: upstream's image that has not loaded yet.
  [R2-J2] ... unless the chart's OnResolveImage answers it: the URL (without
  an `image://` in front) is handed to the RESOLVER of the scope (the chart
  that opened it), which asks the host once and keeps the answer -- the
  chart itself still loads nothing. A list reference whose list nobody has
  is asked about too.

  THE TWO HALVES: what needs no image list -- the data URLs, the pictures
  the chart made itself, the resolver, TyChartImage itself -- is
  AdvanceChart.ImageCache, which the chart's own units use; this unit, the
  LCL's half (Lazarus only), holds the image lists and answers ImageCache's
  list hooks, which its initialization installs. Every name ImageCache
  declares is declared here too and goes there, so a host's
  `uses tyControls.AdvanceChart.Images` keeps compiling.

  THE OWNER is the chart's, and a resolve does not take a chart: the chart
  opens a SCOPE around the work that resolves (its build, its paint, an
  export) with TyChartImageScopeEnter / Leave, and a lookup by name falls back
  to the scope's owner. One chart builds at a time on the main thread; scopes
  nest (a connected chart's export inside another's).

  THE RESOLUTION: an image list holds its images at one or more widths (its
  resolutions). The bitmap for a draw is the resolution that covers the
  device pixels the picture lands on -- the smallest whose width is at least
  that many, else the largest -- so a 16 px icon drawn at 150 % takes the 24
  px resolution where the list has one. The list is never asked to make a
  resolution it does not hold (Resolution[] would scale one and keep it).
  THE NATURAL SIZE -- what upstream reads off a loaded image, in CSS px -- is
  the list's Width x Height (its 96 PPI size).

  Bitmaps are cached per (list, index, resolution) and dropped when the list
  changes or is freed. }
interface

uses
  Classes, SysUtils, Math, ImgList, GraphType, LCLType,
  tyControls.Bitmap, tyControls.AdvanceChart.ImageCache;

{ the registry: AName (case-insensitive, as component names are) -> AList.
  Registering a name again replaces it; nil unregisters. The registry does
  not own the list and forgets it when the list is freed. }
procedure TyChartRegisterImageList(const AName: string; AList: TCustomImageList);
procedure TyChartUnregisterImageList(const AName: string);
{ the registered list of that name, or nil }
function TyChartRegisteredImageList(const AName: string): TCustomImageList;

type
  { [R2-J2] A URL the chart cannot load itself, answered: the bitmap (the
    resolver's -- do not free it, do not keep it past the scope), or nil
    (AdvanceChart.ImageCache's) }
  TTyChartImageUrlResolver = tyControls.AdvanceChart.ImageCache.TTyChartImageUrlResolver;

{ the resolver a URL goes to inside a chart's scope; Enter answers the one
  it replaced, which Leave puts back (AdvanceChart.ImageCache's) }
function TyChartImageResolverEnter(AResolver: TTyChartImageUrlResolver): TTyChartImageUrlResolver;
procedure TyChartImageResolverLeave(APrevious: TTyChartImageUrlResolver);

{ the owner a name falls back to; Enter answers the scope it replaced, which
  Leave puts back }
function TyChartImageScopeEnter(AOwner: TComponent): TComponent;
procedure TyChartImageScopeLeave(APrevious: TComponent);
function TyChartImageScopeOwner: TComponent;

{ `image://name/index` or `name/index`: the name and the index; False for
  anything else (a data URL, an http URL, a name with characters a
  component name cannot have, a negative or missing index)
  (AdvanceChart.ImageCache's) }
function TyChartImageListRef(const ASource: string; out AName: string;
  out AIndex: Integer): Boolean;
{ the list a name resolves to: the registry, then the scope owner's
  component of that name; nil when neither has one }
function TyChartFindImageList(const AName: string): TCustomImageList;

{ THE PICTURE for a source, at the resolution for ADevicePx device pixels of
  width (0 or less: the list's own width), or nil (no such picture). The
  bitmap is the cache's: do not free it, do not keep it past the next
  resolve. ANatW, ANatH: its natural size in CSS px (0 when nil).
  (AdvanceChart.ImageCache's) }
function TyChartImage(const ASource: string; ADevicePx: Double;
  out ANatW, ANatH: Double): TTyBitmap;
{ the natural size alone (AdvanceChart.ImageCache's) }
function TyChartImageSize(const ASource: string; out AW, AH: Double): Boolean;

{ [Batch 152] an image the chart made itself (a heatmap layer), kept under
  AKey -- a 'data:' key no decoder reads -- for TyChartImage to answer; the
  cache owns ABmp (AdvanceChart.ImageCache's) }
procedure TyChartImageRegisterBitmap(const AKey: string; ABmp: TTyBitmap);

{ every cached image-list bitmap dropped (a test's fresh start) }
procedure TyChartImageFlush;

{ [R2-F] WHAT A PICTURE OF AN IMAGE LIST IS NOW, for a cache built on top of
  one (a decal's tile): '' for a source that is no list reference (a data
  URL is its own content), '-' for a reference that finds no list, else the
  list it finds and the generation of the lists' pictures -- which moves
  whenever a list a picture was taken from changes or is freed -- and
  [R2-I2] the picture's own content (TyChartImagePrint). Equal stamps, the
  same picture. (AdvanceChart.ImageCache's, answered by this unit's hook) }
function TyChartImageStamp(const ASource: string): string;

{ [R2-I2] THE CONTENT OF ONE PICTURE OF A LIST, every resolution of it: a
  64-bit hash of the list's own raw data (read in place, no copy). LCL's
  Replace, ReplaceMasked, ReplaceIcon and ReplaceSlice write that data and
  announce nothing (TCustomImageListResolution.InternalReplace calls no
  Change), so a cache keyed by the list alone would keep the old picture;
  a cache that asks this when it is consulted sees the new one. A few
  hundred multiplications for a 32 x 32 picture. Out of range: a constant. }
function TyChartImagePrint(AList: TCustomImageList; AIndex: Integer): UInt64;

{ [r2v] How many pictures of AList the cache holds (a query for the tests:
  a Replace makes a new picture of the slot and lets the old one go). }
function TyChartImageListCachedCount(AList: TCustomImageList): Integer;

implementation

type
  { the registry's and the cache's watch on the lists they hold: a list
    freed or changed drops what was taken from it }
  TTyImgWatch = class(TComponent)
  private
    FLinks: TList;
    procedure ListChanged(Sender: TObject);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Watch(AList: TCustomImageList);
    procedure Unwatch(AList: TCustomImageList);
  end;

var
  GRegistry: TStringList = nil;   { name -> list, case-insensitive }
  GListCache: TStringList = nil;  { 'ptr/index/width' -> TTyBitmap, owned }
  GWatch: TTyImgWatch = nil;
  GScope: TComponent = nil;
  { [R2-F] moves with every list change or free (DropList) and every flush }
  GImageGeneration: Cardinal = 0;

function Watcher: TTyImgWatch;
begin
  if GWatch = nil then GWatch := TTyImgWatch.Create(nil);
  Result := GWatch;
end;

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

function ListKeyPrefix(AList: TCustomImageList): string;
begin
  Result := IntToHex(UIntPtr(AList), SizeOf(Pointer) * 2) + '/';
end;

{ every cached bitmap of AList }
procedure DropList(AList: TCustomImageList);
var
  i: Integer;
  pre: string;
begin
  Inc(GImageGeneration);
  if GListCache = nil then Exit;
  pre := ListKeyPrefix(AList);
  for i := GListCache.Count - 1 downto 0 do
    if Copy(GListCache[i], 1, Length(pre)) = pre then GListCache.Delete(i);
end;

{ ---- the watch ---- }

constructor TTyImgWatch.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FLinks := TList.Create;
end;

destructor TTyImgWatch.Destroy;
var i: Integer;
begin
  { a link's destructor unregisters it from a list still alive }
  for i := 0 to FLinks.Count - 1 do TChangeLink(FLinks[i]).Free;
  FLinks.Free;
  inherited Destroy;
end;

procedure TTyImgWatch.ListChanged(Sender: TObject);
begin
  if Sender is TChangeLink then
    DropList(TChangeLink(Sender).Sender)
  else if Sender is TCustomImageList then
    DropList(TCustomImageList(Sender));
end;

procedure TTyImgWatch.Watch(AList: TCustomImageList);
var
  i: Integer;
  lk: TChangeLink;
begin
  if AList = nil then Exit;
  for i := 0 to FLinks.Count - 1 do
    if TChangeLink(FLinks[i]).Sender = AList then Exit;
  lk := TChangeLink.Create;
  lk.OnChange := ListChanged;
  AList.RegisterChanges(lk);
  FLinks.Add(lk);
  AList.FreeNotification(Self);
end;

procedure TTyImgWatch.Unwatch(AList: TCustomImageList);
var i: Integer;
begin
  for i := FLinks.Count - 1 downto 0 do
    if TChangeLink(FLinks[i]).Sender = AList then
    begin
      TChangeLink(FLinks[i]).Free;
      FLinks.Delete(i);
    end;
  AList.RemoveFreeNotification(Self);
end;

procedure TTyImgWatch.Notification(AComponent: TComponent; Operation: TOperation);
var i: Integer;
begin
  inherited Notification(AComponent, Operation);
  if Operation <> opRemove then Exit;
  if AComponent = GScope then GScope := nil;
  if not (AComponent is TCustomImageList) then Exit;
  DropList(TCustomImageList(AComponent));
  { the links go before the list's own change list does (TComponent's
    notification runs inside the list's destructor, before it empties that
    list): a link's destructor unregisters itself }
  for i := FLinks.Count - 1 downto 0 do
    if (TChangeLink(FLinks[i]).Sender = AComponent)
      or (TChangeLink(FLinks[i]).Sender = nil) then
    begin
      TChangeLink(FLinks[i]).Free;
      FLinks.Delete(i);
    end;
  if GRegistry <> nil then
    for i := GRegistry.Count - 1 downto 0 do
      if GRegistry.Objects[i] = AComponent then GRegistry.Delete(i);
end;

{ ---- the registry ---- }

procedure TyChartRegisterImageList(const AName: string; AList: TCustomImageList);
var k: Integer;
begin
  if AList = nil then
  begin
    TyChartUnregisterImageList(AName);
    Exit;
  end;
  if Trim(AName) = '' then Exit;
  if GRegistry = nil then
  begin
    GRegistry := TStringList.Create;
    GRegistry.Sorted := True;
    GRegistry.CaseSensitive := False;
  end;
  if GRegistry.Find(AName, k) then GRegistry.Objects[k] := AList
  else GRegistry.AddObject(AName, AList);
  Watcher.Watch(AList);
end;

procedure TyChartUnregisterImageList(const AName: string);
var k: Integer;
begin
  if GRegistry = nil then Exit;
  if GRegistry.Find(AName, k) then GRegistry.Delete(k);
end;

function TyChartRegisteredImageList(const AName: string): TCustomImageList;
var k: Integer;
begin
  Result := nil;
  if GRegistry = nil then Exit;
  if GRegistry.Find(AName, k) then Result := TCustomImageList(GRegistry.Objects[k]);
end;

{ ---- the scope ---- }

function TyChartImageScopeEnter(AOwner: TComponent): TComponent;
begin
  Result := GScope;
  if (AOwner <> nil) and (AOwner <> GScope) then
    AOwner.FreeNotification(Watcher);
  GScope := AOwner;
end;

procedure TyChartImageScopeLeave(APrevious: TComponent);
begin
  GScope := APrevious;
end;

function TyChartImageScopeOwner: TComponent;
begin
  Result := GScope;
end;

function TyChartImageResolverEnter(AResolver: TTyChartImageUrlResolver): TTyChartImageUrlResolver;
begin
  Result := tyControls.AdvanceChart.ImageCache.TyChartImageResolverEnter(AResolver);
end;

procedure TyChartImageResolverLeave(APrevious: TTyChartImageUrlResolver);
begin
  tyControls.AdvanceChart.ImageCache.TyChartImageResolverLeave(APrevious);
end;

{ ---- names ---- }

function TyChartImageListRef(const ASource: string; out AName: string;
  out AIndex: Integer): Boolean;
begin
  Result := tyControls.AdvanceChart.ImageCache.TyChartImageListRef(ASource, AName, AIndex);
end;

function TyChartFindImageList(const AName: string): TCustomImageList;
var c: TComponent;
begin
  Result := TyChartRegisteredImageList(AName);
  if Result <> nil then Exit;
  if GScope = nil then Exit;
  c := GScope.FindComponent(AName);
  if c is TCustomImageList then Result := TCustomImageList(c);
end;

{ ---- the pictures ---- }

{ the resolution covering ADevicePx: the smallest at least that wide, else
  the widest; the list's own width when ADevicePx says nothing }
function PickResolution(AList: TCustomImageList; ADevicePx: Double): TCustomImageListResolution;
var
  i: Integer;
  r, best, widest: TCustomImageListResolution;
  want: Double;
begin
  Result := nil;
  best := nil;
  widest := nil;
  if ADevicePx > 0 then want := ADevicePx else want := AList.Width;
  for i := 0 to AList.ResolutionCount - 1 do
  begin
    r := AList.ResolutionByIndex[i];
    if (r = nil) or (r.Width <= 0) or (r.Height <= 0) then Continue;
    if (widest = nil) or (r.Width > widest.Width) then widest := r;
    if (r.Width >= want - 1e-9) and ((best = nil) or (r.Width < best.Width)) then best := r;
  end;
  if best <> nil then Result := best else Result := widest;
end;

{ one image of one resolution as a BGRA bitmap: the raw image is 32-bit
  B, G, R, A top to bottom (FillDescription), read pixel by pixel so the
  platform's own BGRA order does not matter }
function ResolutionBitmap(ARes: TCustomImageListResolution; AIndex: Integer): TTyBitmap;
var
  raw: TRawImage;
  q: PRGBAQuad;
  px: PTyPixel;
  x, y, w, h: Integer;
begin
  Result := nil;
  if (AIndex < 0) or (AIndex >= ARes.Count) then Exit;
  ARes.GetRawImage(AIndex, raw);
  w := ARes.Width;
  h := ARes.Height;
  if (raw.Data = nil) or (w <= 0) or (h <= 0)
    or (raw.DataSize < UIntPtr(w * h * SizeOf(TRGBAQuad))) then Exit;
  Result := TTyBitmap.Create(w, h);
  q := PRGBAQuad(raw.Data);
  for y := 0 to h - 1 do
  begin
    px := Result.ScanLine[y];
    for x := 0 to w - 1 do
    begin
      px^ := TyPixel(q^.Red, q^.Green, q^.Blue, q^.Alpha);
      Inc(px);
      Inc(q);
    end;
  end;
  Result.InvalidateBitmap;
end;

{$I ../tyControls.AdvanceChart.ChecksOff.inc}
function TyChartImageListCachedCount(AList: TCustomImageList): Integer;
var
  i: Integer;
  pre: string;
begin
  Result := 0;
  if GListCache = nil then Exit;
  pre := ListKeyPrefix(AList);
  for i := 0 to GListCache.Count - 1 do
    if Copy(GListCache[i], 1, Length(pre)) = pre then Inc(Result);
end;

function TyChartImagePrint(AList: TCustomImageList; AIndex: Integer): UInt64;
const
  cPrime = UInt64($100000001B3);
var
  i, k, n: Integer;
  r: TCustomImageListResolution;
  raw: TRawImage;
  q: PUInt64;
  b: PByte;
begin
  Result := UInt64($CBF29CE484222325);
  if (AList = nil) or (AIndex < 0) or (AIndex >= AList.Count) then Exit;
  for i := 0 to AList.ResolutionCount - 1 do
  begin
    r := AList.ResolutionByIndex[i];
    if (r = nil) or (AIndex >= r.Count) then Continue;
    r.GetRawImage(AIndex, raw);
    Result := (Result xor UInt64(r.Width)) * cPrime;
    if raw.Data = nil then Continue;
    q := PUInt64(raw.Data);
    n := raw.DataSize div 8;
    for k := 1 to n do
    begin
      Result := (Result xor q^) * cPrime;
      Result := Result xor (Result shr 31);
      Inc(q);
    end;
    b := PByte(q);
    for k := 1 to raw.DataSize - UIntPtr(n) * 8 do
    begin
      Result := (Result xor b^) * cPrime;
      Inc(b);
    end;
  end;
end;
{$I ../tyControls.AdvanceChart.ChecksBack.inc}

function ListImage(AList: TCustomImageList; AIndex: Integer;
  ADevicePx: Double): TTyBitmap;
var
  res: TCustomImageListResolution;
  base, key: string;
  k: Integer;
begin
  Result := nil;
  if (AIndex < 0) or (AIndex >= AList.Count) then Exit;
  res := PickResolution(AList, ADevicePx);
  if res = nil then Exit;
  { [R2-I2] keyed by the picture's content too: a Replace (which announces
    nothing) makes a new key, and the old picture of the slot goes }
  base := ListKeyPrefix(AList) + IntToStr(AIndex) + '/' + IntToStr(res.Width) + '#';
  key := base + IntToHex(TyChartImagePrint(AList, AIndex), 16);
  if GListCache = nil then GListCache := NewCache(True);
  if GListCache.Find(key, k) then Exit(TTyBitmap(GListCache.Objects[k]));
  Result := ResolutionBitmap(res, AIndex);
  if Result = nil then Exit;
  Watcher.Watch(AList);
  for k := GListCache.Count - 1 downto 0 do
    if Copy(GListCache[k], 1, Length(base)) = base then GListCache.Delete(k);
  GListCache.AddObject(key, Result);
end;

function TyChartImage(const ASource: string; ADevicePx: Double;
  out ANatW, ANatH: Double): TTyBitmap;
begin
  Result := tyControls.AdvanceChart.ImageCache.TyChartImage(ASource, ADevicePx, ANatW, ANatH);
end;

function TyChartImageSize(const ASource: string; out AW, AH: Double): Boolean;
begin
  Result := tyControls.AdvanceChart.ImageCache.TyChartImageSize(ASource, AW, AH);
end;

procedure TyChartImageRegisterBitmap(const AKey: string; ABmp: TTyBitmap);
begin
  tyControls.AdvanceChart.ImageCache.TyChartImageRegisterBitmap(AKey, ABmp);
end;

procedure TyChartImageFlush;
begin
  Inc(GImageGeneration);
  if GListCache <> nil then GListCache.Clear;
end;

function TyChartImageStamp(const ASource: string): string;
begin
  Result := tyControls.AdvanceChart.ImageCache.TyChartImageStamp(ASource);
end;

{ ---- ImageCache's list hooks ---- }

{ the picture of a list reference: False when no list answers to AName (the
  resolver's to answer), else the list's picture (nil: none) and its natural
  size }
function ListPicture(const AName: string; AIndex: Integer; ADevicePx: Double;
  out AImage: TTyBitmap; out ANatW, ANatH: Double): Boolean;
var
  L: TCustomImageList;
begin
  AImage := nil;
  ANatW := 0;
  ANatH := 0;
  L := TyChartFindImageList(AName);
  Result := L <> nil;
  if not Result then Exit;
  AImage := ListImage(L, AIndex, ADevicePx);
  if AImage = nil then Exit;
  ANatW := L.Width;
  ANatH := L.Height;
end;

{ the natural size of a list reference: False when no list answers to AName,
  else AHas whether the list has that picture and AW, AH its size }
function ListSize(const AName: string; AIndex: Integer; out AHas: Boolean;
  out AW, AH: Double): Boolean;
var
  L: TCustomImageList;
begin
  AHas := False;
  AW := 0;
  AH := 0;
  L := TyChartFindImageList(AName);
  Result := L <> nil;
  if not Result then Exit;
  if (AIndex >= L.Count) or (L.Width <= 0) or (L.Height <= 0) then Exit;
  AW := L.Width;
  AH := L.Height;
  AHas := True;
end;

{ the stamp of a list reference (TyChartImageStamp) }
function ListStamp(const AName: string; AIndex: Integer): string;
var
  lst: TCustomImageList;
begin
  lst := TyChartFindImageList(AName);
  if lst = nil then Exit('-');
  { watched, so that its next change moves the generation }
  Watcher.Watch(lst);
  Result := ListKeyPrefix(lst) + IntToStr(GImageGeneration) + '/'
    + IntToHex(TyChartImagePrint(lst, AIndex), 16);
end;

initialization
  { the image lists answer ImageCache's list references }
  TyChartImageSetListHooks(@ListPicture, @ListSize, @ListStamp);

finalization
  TyChartImageSetListHooks(nil, nil, nil);
  FreeAndNil(GWatch);
  FreeAndNil(GListCache);
  FreeAndNil(GRegistry);
end.
