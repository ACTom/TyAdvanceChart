unit tyControls.AdvanceChart.Images;

{ THE PICTURES A CHART OPTION NAMES, Delphi's side (decision 7 of plan
  2026-12-07-delphi-phase2-painter). The Lazarus side of this unit (same name,
  source/lazarus/) holds the image lists -- the LCL's TCustomImageList -- and
  forwards to AdvanceChart.ImageCache everything else. Here there are no image
  lists: every name the Lazarus unit declares is declared here too, the ones
  AdvanceChart.ImageCache has go there, and the image lists' own answer "no
  list" -- no list is registered or found, an `image://name/index` reference is
  the host's resolver's to answer (ImageCache does so when no list hooks are
  installed, and none are here), a stamp of such a reference is '-'. The scope
  the chart opens around its work (TyChartImageScopeEnter / Leave / Owner) is
  kept as on Lazarus. A list parameter is a TComponent (the LCL's
  TCustomImageList is one; so are VCL's and FMX's, should phase 3 give them a
  meaning). }

{$EXCESSPRECISION OFF}
{$POINTERMATH ON}

interface

uses
  System.Classes, System.SysUtils, tyControls.Bitmap, tyControls.AdvanceChart.ImageCache;

{ the registry: no lists here -- registering does nothing, nothing is registered }
procedure TyChartRegisterImageList(const AName: string; AList: TComponent);
procedure TyChartUnregisterImageList(const AName: string);
{ nil }
function TyChartRegisteredImageList(const AName: string): TComponent;

type
  { (AdvanceChart.ImageCache's) }
  TTyChartImageUrlResolver = tyControls.AdvanceChart.ImageCache.TTyChartImageUrlResolver;

{ (AdvanceChart.ImageCache's) }
function TyChartImageResolverEnter(AResolver: TTyChartImageUrlResolver): TTyChartImageUrlResolver;
procedure TyChartImageResolverLeave(APrevious: TTyChartImageUrlResolver);

{ the owner a name falls back to; Enter answers the scope it replaced, which
  Leave puts back (as on Lazarus: a freed owner leaves the scope) }
function TyChartImageScopeEnter(AOwner: TComponent): TComponent;
procedure TyChartImageScopeLeave(APrevious: TComponent);
function TyChartImageScopeOwner: TComponent;

{ (AdvanceChart.ImageCache's) }
function TyChartImageListRef(const ASource: string; out AName: string;
  out AIndex: Integer): Boolean;
{ nil: no list }
function TyChartFindImageList(const AName: string): TComponent;

{ (AdvanceChart.ImageCache's) }
function TyChartImage(const ASource: string; ADevicePx: Double;
  out ANatW, ANatH: Double): TTyBitmap;
function TyChartImageSize(const ASource: string; out AW, AH: Double): Boolean;
procedure TyChartImageRegisterBitmap(const AKey: string; ABmp: TTyBitmap);

{ no list pictures are kept: nothing to drop }
procedure TyChartImageFlush;

{ (AdvanceChart.ImageCache's: '-' for a list reference, none being found) }
function TyChartImageStamp(const ASource: string): string;

{ the Lazarus side's hash of a picture of a list; for no list, its start value }
function TyChartImagePrint(AList: TComponent; AIndex: Integer): UInt64;
{ 0: no list pictures are kept }
function TyChartImageListCachedCount(AList: TComponent): Integer;

implementation

type
  { the scope's watch: a scope owner freed leaves the scope (the Lazarus side's TTyImgWatch, its
    image-list half gone) }
  TTyImgScopeWatch = class(TComponent)
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  end;

var
  GScope: TComponent = nil;
  GWatch: TTyImgScopeWatch = nil;

function Watcher: TTyImgScopeWatch;
begin
  if GWatch = nil then GWatch := TTyImgScopeWatch.Create(nil);
  Result := GWatch;
end;

procedure TTyImgScopeWatch.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = GScope) then GScope := nil;
end;

procedure TyChartRegisterImageList(const AName: string; AList: TComponent);
begin
end;

procedure TyChartUnregisterImageList(const AName: string);
begin
end;

function TyChartRegisteredImageList(const AName: string): TComponent;
begin
  Result := nil;
end;

function TyChartImageResolverEnter(AResolver: TTyChartImageUrlResolver): TTyChartImageUrlResolver;
begin
  Result := tyControls.AdvanceChart.ImageCache.TyChartImageResolverEnter(AResolver);
end;

procedure TyChartImageResolverLeave(APrevious: TTyChartImageUrlResolver);
begin
  tyControls.AdvanceChart.ImageCache.TyChartImageResolverLeave(APrevious);
end;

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

function TyChartImageListRef(const ASource: string; out AName: string;
  out AIndex: Integer): Boolean;
begin
  Result := tyControls.AdvanceChart.ImageCache.TyChartImageListRef(ASource, AName, AIndex);
end;

function TyChartFindImageList(const AName: string): TComponent;
begin
  Result := nil;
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
end;

function TyChartImageStamp(const ASource: string): string;
begin
  Result := tyControls.AdvanceChart.ImageCache.TyChartImageStamp(ASource);
end;

function TyChartImagePrint(AList: TComponent; AIndex: Integer): UInt64;
begin
  Result := UInt64($CBF29CE484222325);
end;

function TyChartImageListCachedCount(AList: TComponent): Integer;
begin
  Result := 0;
end;

initialization

finalization
  FreeAndNil(GWatch);

end.
