{ A stand-in for Free Pascal's paszlib zipper unit, for Delphi: the part of it that TyControls' theme bundles
  (tyControls.ThemeBundle) use, under FPC's names, over System.Zip. Compiled by Delphi only: Lazarus builds
  with FPC's own unit. New code of the TyAdvanceChart project, not a port of FPC's zipper.pp.

  What it is, following FPC's TUnZipper:
  - Examine opens the archive named by FileName, reads its directory and closes it again. UnZipAllFiles
    does the same and then goes through the entries in the order of the directory;
  - for every entry, a directory too, OnCreateStream is called with a nil stream and the entry; a file's
    bytes are written to the stream it gives. Then OnDoneStream gets the stream, which is the handler's from
    there on; with no OnDoneStream the stream is freed here;
  - an archive that cannot be read raises EZipError. A file that cannot be opened raises what TFileStream
    raises (EFOpenError), as in FPC.

  What it is not: it never writes to disk, so a file entry for which OnCreateStream gives no stream raises
  EZipError (FPC would create the file). No Entries list, no file selection, no progress events, no
  zipping. An entry is a directory when its name ends in a slash; FPC also looks at its attributes. }
unit zipper;

interface

uses
  SysUtils, Classes, System.Zip;

type
  EZipError = class(Exception);

  TZipFileEntry = class(TObject)
  private
    FArchiveFileName: string;
  public
    function IsDirectory: Boolean;
    property ArchiveFileName: string read FArchiveFileName write FArchiveFileName;
  end;

  TFullZipFileEntry = class(TZipFileEntry);

  TOnCustomStreamEvent = procedure(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry) of object;

  TUnZipper = class(TObject)
  private
    FFileName: string;
    FOnCreateStream: TOnCustomStreamEvent;
    FOnDoneStream: TOnCustomStreamEvent;
    procedure OpenArchive(AZip: TZipFile);
    procedure UnZipOneFile(AZip: TZipFile; AIndex: Integer);
  public
    procedure UnZipAllFiles; virtual;
    procedure Examine;
    property FileName: string read FFileName write FFileName;
    property OnCreateStream: TOnCustomStreamEvent read FOnCreateStream write FOnCreateStream;
    property OnDoneStream: TOnCustomStreamEvent read FOnDoneStream write FOnDoneStream;
  end;

implementation

const
  SNoFileName = 'No archive filename for examine operation.';
  SCorruptZip = 'Corrupt ZIP file %s.';
  SNoStream = 'No stream to unzip %s into: this unit only unzips to the streams OnCreateStream gives.';

function TZipFileEntry.IsDirectory: Boolean;
begin
  Result := (FArchiveFileName <> '') and CharInSet(FArchiveFileName[Length(FArchiveFileName)], ['/', '\']);
end;

procedure TUnZipper.OpenArchive(AZip: TZipFile);
begin
  if FFileName = '' then
    raise EZipError.Create(SNoFileName);
  try
    AZip.Open(FFileName, zmRead);
  except
    on EZipException do
      raise EZipError.CreateFmt(SCorruptZip, [FFileName]);
  end;
end;

procedure TUnZipper.Examine;
var
  zip: TZipFile;
begin
  zip := TZipFile.Create;
  try
    OpenArchive(zip);
  finally
    zip.Free;
  end;
end;

procedure TUnZipper.UnZipOneFile(AZip: TZipFile; AIndex: Integer);
var
  item: TFullZipFileEntry;
  stream: TStream;
  bytes: TBytes;
begin
  item := TFullZipFileEntry.Create;
  try
    item.ArchiveFileName := AZip.FileName[AIndex];
    stream := nil;
    try
      if Assigned(FOnCreateStream) then
        FOnCreateStream(Self, stream, item);
      if not item.IsDirectory then
      begin
        if stream = nil then
          raise EZipError.CreateFmt(SNoStream, [item.ArchiveFileName]);
        AZip.Read(AIndex, bytes);
        if Length(bytes) > 0 then
          stream.WriteBuffer(bytes[0], Length(bytes));
      end;
    finally
      if Assigned(FOnDoneStream) then
        FOnDoneStream(Self, stream, item)
      else
        stream.Free;
    end;
  finally
    item.Free;
  end;
end;

procedure TUnZipper.UnZipAllFiles;
var
  zip: TZipFile;
  i: Integer;
begin
  zip := TZipFile.Create;
  try
    OpenArchive(zip);
    for i := 0 to zip.FileCount - 1 do
      UnZipOneFile(zip, i);
  finally
    zip.Free;
  end;
end;

end.
