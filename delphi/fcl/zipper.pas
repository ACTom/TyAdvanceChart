{
    $Id: header,v 1.3 2013/05/26 06:33:45 michael Exp $
    This file is part of the Free Component Library (FCL)
    Copyright (c) 1999-2014 by the Free Pascal development team

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

 **********************************************************************}
{ Ported/adapted for Delphi by the TyAdvanceChart project in November 2026 from Free Pascal 3.2.2,
  packages/paszlib/src/zipper.pp: the reading part that TyControls' theme bundles (tyControls.ThemeBundle)
  use, under FPC's names, following the order in which FPC reads an archive. Compiled by Delphi only: Lazarus
  builds with FPC's own unit. It does not use System.Zip, because a theme must load or fail as it does under
  Lazarus and System.Zip decides otherwise (it refuses a damaged local header signature, checks the CRC of
  stored entries, accepts an empty archive, decodes names by their flag); inflate is System.ZLib's.
  delphi/tests/tyadvchart_core.dpr compares the two on delphi/tests/core-fixtures.

  What it does, as FPC's TUnZipper does:
  - Examine opens the archive named by FileName, reads its directory and closes it again. UnZipAllFiles
    does the same and then goes through the entries in the order of the directory;
  - for every entry, a directory too, OnCreateStream is called with a nil stream and the entry; a file's
    bytes are written to the stream it gives. Then OnDoneStream gets the stream, which is the handler's from
    there on; with no OnDoneStream the stream is freed here. That also happens when reading the entry fails;
  - the archive is what the end record says, found at the very end or searched for backwards. An end record
    at offset 0 counts as none, so an archive without entries is corrupt unless something stands before it;
  - offsets are taken as they are written (bytes in front of the archive are not allowed for). A zip64 end
    record and zip64 extra fields are followed. From an entry's local header come its name, flags and method,
    the compressed size of a stored entry, and its CRC when that is not 0 (else the directory's stays); the
    extra fields there are read for a zip64 compressed size. Its signature, version, time, date and
    uncompressed size are not looked at;
  - a name is decoded as UTF-8 whether or not its flag says so, an invalid sequence as U+FFFD. FPC keeps the
    bytes;
  - an entry is a directory or a link by its attributes when they are of a known system, else a directory
    by the / or \ at the end of its name. Directories and links get no data;
  - the CRC is checked for deflated entries only, as in FPC.

  What it raises, under FPC's class names: EZipError for an archive it cannot use (no end record, a bad
  directory signature, split over disks, encryption, patch data, an unknown method, a wrong CRC);
  Edecompressionerror for a deflate stream that cannot be read or ends early; EReadError where the file ends
  before a header or stored data does; EFOpenError for a file that cannot be opened. One case cannot be
  followed exactly: zlib stops at a distance reaching back before the start of the data, which FPC's older
  inflate lets through and goes on: FPC then mostly fails at the CRC (EZipError), on some inputs with
  Edecompressionerror instead. Here that distance raises EZipError at once, so in the second case the class
  differs.

  What it is not: it never writes to disk, so a file entry for which OnCreateStream gives no stream raises
  EZipError (FPC would create the file). No Entries list, no file selection, no progress events, no
  zipping. }
unit zipper;

interface

uses
  SysUtils, Classes;

type
  EZipError = class(Exception);

  { FPC declares these two in its zstream unit. }
  Ezliberror = class(EStreamError);
  Edecompressionerror = class(Ezliberror);

  TZipFileEntry = class(TObject)
  private
    FArchiveFileName: string;
    FDiskFileName: string;
    FOS: Byte;
    FAttributes: Cardinal;
    function GetArchiveFileName: string;
    procedure SetArchiveFileName(const AValue: string);
    procedure SetDiskFileName(const AValue: string);
  public
    function IsDirectory: Boolean;
    function IsLink: Boolean;
    { with / between folders }
    property ArchiveFileName: string read GetArchiveFileName write SetArchiveFileName;
    { with this system's separator }
    property DiskFileName: string read FDiskFileName write SetDiskFileName;
    property OS: Byte read FOS write FOS;
    property Attributes: Cardinal read FAttributes write FAttributes;
  end;

  TFullZipFileEntry = class(TZipFileEntry)
  private
    FHeaderPos: Int64;
    FFlags: Word;
    FCrc32: Cardinal;
  end;

  TOnCustomStreamEvent = procedure(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry) of object;

  TUnZipper = class(TObject)
  private
    FFileName: string;
    FOnCreateStream: TOnCustomStreamEvent;
    FOnDoneStream: TOnCustomStreamEvent;
    FEntries: TList;
    FZip: TStream;
    procedure ClearEntries;
    procedure ReadDirectory;
    procedure UnZipOneFile(AItem: TFullZipFileEntry);
  public
    constructor Create;
    destructor Destroy; override;
    procedure UnZipAllFiles; virtual;
    procedure Examine;
    property FileName: string read FFileName write FFileName;
    property OnCreateStream: TOnCustomStreamEvent read FOnCreateStream write FOnCreateStream;
    property OnDoneStream: TOnCustomStreamEvent read FOnDoneStream write FOnDoneStream;
  end;

implementation

uses
  System.ZLib, tyfclutf8;

const
  SIG_END = $06054B50;
  SIG_END64 = $06064B50;
  SIG_LOCATOR64 = $07064B50;
  SIG_CENTRAL = $02014B50;
  EXTRA_ZIP64 = $0001;
  FLAG_ENCRYPTED = $0001;
  FLAG_PATCH = $0020;
  METHOD_STORED = 0;
  METHOD_DEFLATED = 8;
  OS_FAT = 0;
  OS_UNIX = 3;
  FAT_DIRECTORY = $10;
  FAT_LINK = $400;
  UNIX_MASK = $F000;
  UNIX_DIR = $4000;
  UNIX_LINK = $A000;
  { how far from the end an end record can be: the longest comment, the record, and some slack }
  END_SEARCH = 65536 + 22 + 128;
  BUFFER_SIZE = 16384;
  STORED_CHUNK = 65536;

  SNoFileName = 'No archive filename for examine operation.';
  SCorruptZip = 'Corrupt ZIP file %s.';
  SInvalidCrc = 'Invalid CRC checksum while unzipping %s.';
  SUnknownMethod = 'Unsupported compression format %d';
  SMultipleDisks = 'A central directory split over multiple disks is unsupported.';
  STooManyEntries = 'Encountered %d file entries; maximum supported is %d.';
  SPosTooLarge = 'Position/offset %d is larger than maximum supported %d.';
  SEncrypted = 'Cannot unzip item "%s" : encryption is not supported.';
  SPatchSet = 'Cannot unzip item "%s" : Patch sets are not supported.';
  SNoStream = 'No stream to unzip %s into: this unit only unzips to the streams OnCreateStream gives.';
  SInflateError = 'Cannot read the deflated data (zlib error %d).';
  ZMSG_TOO_FAR = 'invalid distance too far back';

type
  TLocalHeader = packed record
    Signature: Cardinal;
    Version, Flags, Method, ModTime, ModDate: Word;
    Crc32, CompressedSize, Size: Cardinal;
    NameLength, ExtraLength: Word;
  end;

  TCentralHeader = packed record
    Signature: Cardinal;
    MadeBy, Version, Flags, Method, ModTime, ModDate: Word;
    Crc32, CompressedSize, Size: Cardinal;
    NameLength, ExtraLength, CommentLength, DiskStart, InternalAttributes: Word;
    ExternalAttributes, HeaderOffset: Cardinal;
  end;

  TEndRecord = packed record
    Signature: Cardinal;
    Disk, DirectoryDisk, EntriesThisDisk, TotalEntries: Word;
    DirectorySize, DirectoryOffset: Cardinal;
    CommentLength: Word;
  end;

  TEndRecord64 = packed record
    Signature: Cardinal;
    RecordSize: UInt64;
    MadeBy, Version: Word;
    Disk, DirectoryDisk: Cardinal;
    EntriesThisDisk, TotalEntries, DirectorySize, DirectoryOffset: UInt64;
  end;

  TLocator64 = packed record
    Signature, Disk: Cardinal;
    EndOffset: UInt64;
    TotalDisks: Cardinal;
  end;

  TExtraHeader = packed record
    Id, Size: Word;
  end;

  TExtra64 = packed record
    Size, CompressedSize, HeaderOffset: UInt64;
    DiskStart: Cardinal;
  end;

function ReadName(AStream: TStream; ALength: Integer): string;
var
  bytes: TBytes;
begin
  SetLength(bytes, ALength);
  if ALength > 0 then
    AStream.ReadBuffer(bytes[0], ALength);
  Result := TyFclUtf8Decode(bytes);
end;

procedure CheckOffset(AValue: UInt64);
begin
  if AValue > UInt64(High(Int64)) then
    raise EZipError.CreateFmt(SPosTooLarge, [AValue, High(Int64)]);
end;

{ ---- TZipFileEntry ---- }

function TZipFileEntry.GetArchiveFileName: string;
begin
  Result := FArchiveFileName;
  if Result = '' then
    Result := FDiskFileName;
end;

procedure TZipFileEntry.SetArchiveFileName(const AValue: string);
begin
  FArchiveFileName := StringReplace(AValue, PathDelim, '/', [rfReplaceAll]);
end;

procedure TZipFileEntry.SetDiskFileName(const AValue: string);
begin
  FDiskFileName := StringReplace(AValue, '/', PathDelim, [rfReplaceAll]);
end;

function TZipFileEntry.IsDirectory: Boolean;
begin
  Result := (FDiskFileName <> '') and (FDiskFileName[Length(FDiskFileName)] = PathDelim);
  if FAttributes <> 0 then
    case FOS of
      OS_FAT: Result := FAttributes and FAT_DIRECTORY <> 0;
      OS_UNIX: Result := FAttributes and UNIX_MASK = UNIX_DIR;
    end;
end;

function TZipFileEntry.IsLink: Boolean;
begin
  Result := False;
  if FAttributes <> 0 then
    case FOS of
      OS_FAT: Result := FAttributes and FAT_LINK <> 0;
      OS_UNIX: Result := FAttributes and UNIX_MASK = UNIX_LINK;
    end;
end;

{ ---- finding the end of the archive ---- }

{ The last end record in the file's tail whose comment fits; its position, or 0. }
function SearchEndRecord(AStream: TStream; out ARecord: TEndRecord): Int64;
var
  buffer: TBytes;
  size, i: Integer;
begin
  Result := 0;
  size := END_SEARCH;
  if AStream.Size < size then
    size := AStream.Size;
  SetLength(buffer, size);
  AStream.Seek(AStream.Size - size, soBeginning);
  AStream.ReadBuffer(buffer[0], size);
  for i := size - SizeOf(ARecord) downto 0 do
    if PCardinal(@buffer[i])^ = SIG_END then
    begin
      Move(buffer[i], ARecord, SizeOf(ARecord));
      if i + SizeOf(ARecord) + ARecord.CommentLength <= size then
      begin
        Result := AStream.Size - size + i;
        AStream.Seek(Result + SizeOf(ARecord) + ARecord.CommentLength, soBeginning);
        Exit;
      end;
    end;
end;

{ AEndPos is 0 when the file has no usable end record, AEnd64Pos when it has no zip64 one. }
procedure FindEndRecords(AStream: TStream; out AEnd: TEndRecord; out AEndPos: Int64;
  out AEnd64: TEndRecord64; out AEnd64Pos: Int64);
var
  locator: TLocator64;
begin
  FillChar(AEnd, SizeOf(AEnd), 0);
  FillChar(AEnd64, SizeOf(AEnd64), 0);
  AEndPos := 0;
  AEnd64Pos := 0;
  if AStream.Size < SizeOf(AEnd) then
    Exit;
  AEndPos := AStream.Size - SizeOf(AEnd);
  AStream.Seek(AEndPos, soBeginning);
  AStream.ReadBuffer(AEnd, SizeOf(AEnd));
  if (AEnd.Signature <> SIG_END) or (AEnd.CommentLength <> 0) then
    AEndPos := SearchEndRecord(AStream, AEnd);
  if AEndPos = 0 then
  begin
    FillChar(AEnd, SizeOf(AEnd), 0);
    Exit;
  end;
  AStream.Seek(AEndPos - SizeOf(locator), soBeginning);
  AStream.ReadBuffer(locator, SizeOf(locator));
  if locator.Signature <> SIG_LOCATOR64 then
    Exit;
  CheckOffset(locator.EndOffset);
  AEnd64Pos := Int64(locator.EndOffset);
  AStream.Seek(AEnd64Pos, soBeginning);
  AStream.ReadBuffer(AEnd64, SizeOf(AEnd64));
  if AEnd64.Signature <> SIG_END64 then
  begin
    FillChar(AEnd, SizeOf(AEnd), 0);
    FillChar(AEnd64, SizeOf(AEnd64), 0);
    AEndPos := 0;
    AEnd64Pos := 0;
  end;
end;

{ ---- TUnZipper ---- }

constructor TUnZipper.Create;
begin
  inherited Create;
  FEntries := TList.Create;
end;

destructor TUnZipper.Destroy;
begin
  ClearEntries;
  FEntries.Free;
  inherited Destroy;
end;

procedure TUnZipper.ClearEntries;
var
  i: Integer;
begin
  for i := 0 to FEntries.Count - 1 do
    TObject(FEntries[i]).Free;
  FEntries.Clear;
end;

procedure TUnZipper.ReadDirectory;
var
  endRecord: TEndRecord;
  end64: TEndRecord64;
  endPos, end64Pos, directoryPos, fieldsEnd: Int64;
  count: UInt64;
  i: Integer;
  header: TCentralHeader;
  extra: TExtraHeader;
  zip64: TExtra64;
  item: TFullZipFileEntry;
begin
  FindEndRecords(FZip, endRecord, endPos, end64, end64Pos);
  if endPos = 0 then
    raise EZipError.CreateFmt(SCorruptZip, [FFileName]);
  if (end64Pos > 0) and (end64.DirectoryOffset > 0) then
  begin
    CheckOffset(end64.DirectoryOffset);
    directoryPos := Int64(end64.DirectoryOffset);
  end
  else
    directoryPos := endRecord.DirectoryOffset;
  FZip.Seek(directoryPos, soBeginning);
  ClearEntries;
  if (end64Pos > 0) and (end64.EntriesThisDisk > 0) then
  begin
    count := end64.EntriesThisDisk;
    if count <> end64.TotalEntries then
      raise EZipError.Create(SMultipleDisks);
  end
  else
  begin
    count := endRecord.EntriesThisDisk;
    if count <> endRecord.TotalEntries then
      raise EZipError.Create(SMultipleDisks);
  end;
  if count > UInt64(MaxInt) then
    raise EZipError.CreateFmt(STooManyEntries, [count, MaxInt]);
  for i := 0 to Integer(count) - 1 do
  begin
    FZip.ReadBuffer(header, SizeOf(header));
    if header.Signature <> SIG_CENTRAL then
      raise EZipError.CreateFmt(SCorruptZip, [FFileName]);
    item := TFullZipFileEntry.Create;
    FEntries.Add(item);
    item.FHeaderPos := header.HeaderOffset;
    item.FFlags := header.Flags;
    item.ArchiveFileName := ReadName(FZip, header.NameLength);
    item.FCrc32 := header.Crc32;
    item.OS := header.MadeBy shr 8;
    if item.OS = OS_UNIX then
      item.Attributes := header.ExternalAttributes shr 16
    else
      item.Attributes := header.ExternalAttributes;
    fieldsEnd := FZip.Position + header.ExtraLength;
    while FZip.Position < fieldsEnd do
    begin
      FZip.ReadBuffer(extra, SizeOf(extra));
      if extra.Id = EXTRA_ZIP64 then
      begin
        { always the whole record, whatever the field's own length says, as FPC reads it }
        FZip.ReadBuffer(zip64, SizeOf(zip64));
        if zip64.HeaderOffset <> 0 then
        begin
          CheckOffset(zip64.HeaderOffset);
          item.FHeaderPos := Int64(zip64.HeaderOffset);
        end;
      end
      else
        FZip.Seek(extra.Size, soCurrent);
    end;
    if header.CommentLength > 0 then
      FZip.Seek(header.CommentLength, soCurrent);
  end;
end;

{ Inflates raw deflate data from where AZip stands, into ATarget; returns the CRC of what came out. }
function InflateTo(AZip, ATarget: TStream; const AName: string): Cardinal;
var
  z: z_stream;
  code, produced: Integer;
  input, output: array[0..BUFFER_SIZE - 1] of Byte;
  finished: Boolean;
begin
  Result := crc32(0, nil, 0);
  FillChar(z, SizeOf(z), 0);
  code := inflateInit2(z, -15);
  if code <> Z_OK then
    raise Edecompressionerror.CreateFmt(SInflateError, [code]);
  try
    finished := False;
    repeat
      z.next_out := @output[0];
      z.avail_out := SizeOf(output);
      while z.avail_out <> 0 do
      begin
        if z.avail_in = 0 then
        begin
          z.next_in := @input[0];
          z.avail_in := AZip.Read(input[0], SizeOf(input));
        end;
        code := inflate(z, Z_NO_FLUSH);
        if code = Z_STREAM_END then
        begin
          finished := True;
          Break;
        end;
        if (code = Z_DATA_ERROR) and (z.msg <> nil) and (AnsiString(z.msg) = ZMSG_TOO_FAR) then
          raise EZipError.CreateFmt(SInvalidCrc, [AName]);
        if code <> Z_OK then
          raise Edecompressionerror.CreateFmt(SInflateError, [code]);
      end;
      produced := SizeOf(output) - Integer(z.avail_out);
      if produced > 0 then
      begin
        Result := crc32(Result, @output[0], produced);
        ATarget.WriteBuffer(output[0], produced);
      end;
    until finished;
  finally
    inflateEnd(z);
  end;
end;

{ ACount bytes from where AZip stands, into ATarget. Not TStream.CopyFrom: Delphi's sizes the target to the count
  before it reads anything, so a damaged size field would decide an allocation, and for a negative count it copies
  the whole source. Here the file's end stops the copy with EReadError, and a count of 0 or less (a zip64 size with
  its top bit set) copies nothing, as FPC's CopyFrom does. }
procedure CopyStored(AZip, ATarget: TStream; ACount: Int64);
var
  buffer: TBytes;
  chunk: Integer;
begin
  if ACount <= 0 then
    Exit;
  if ACount < STORED_CHUNK then
    SetLength(buffer, ACount)
  else
    SetLength(buffer, STORED_CHUNK);
  while ACount > 0 do
  begin
    chunk := Length(buffer);
    if ACount < chunk then
      chunk := ACount;
    AZip.ReadBuffer(buffer[0], chunk);
    ATarget.WriteBuffer(buffer[0], chunk);
    Dec(ACount, chunk);
  end;
end;

procedure TUnZipper.UnZipOneFile(AItem: TFullZipFileEntry);
var
  header: TLocalHeader;
  extra: TExtraHeader;
  zip64: TExtra64;
  name: string;
  fieldsStart: Int64;
  stream: TStream;
begin
  FZip.Seek(AItem.FHeaderPos, soBeginning);
  FZip.ReadBuffer(header, SizeOf(header));
  FillChar(zip64, SizeOf(zip64), 0);
  AItem.FFlags := header.Flags;
  name := ReadName(FZip, header.NameLength);
  AItem.ArchiveFileName := name;
  AItem.DiskFileName := name;
  fieldsStart := FZip.Position;
  if header.ExtraLength > 0 then
  begin
    if header.ExtraLength >= SizeOf(extra) then
      while FZip.Position < fieldsStart + header.ExtraLength do
      begin
        FZip.ReadBuffer(extra, SizeOf(extra));
        if extra.Id = EXTRA_ZIP64 then
          FZip.ReadBuffer(zip64, SizeOf(zip64))
        else
          FZip.Seek(extra.Size, soCurrent);
      end;
    FZip.Seek(fieldsStart + header.ExtraLength, soBeginning);
  end;
  if header.Crc32 <> 0 then
    AItem.FCrc32 := header.Crc32;
  if AItem.FFlags and FLAG_ENCRYPTED <> 0 then
    raise EZipError.CreateFmt(SEncrypted, [AItem.ArchiveFileName]);
  if AItem.FFlags and FLAG_PATCH <> 0 then
    raise EZipError.CreateFmt(SPatchSet, [AItem.ArchiveFileName]);
  stream := nil;
  try
    if Assigned(FOnCreateStream) then
      FOnCreateStream(Self, stream, AItem);
    if (stream = nil) and not AItem.IsDirectory then
      raise EZipError.CreateFmt(SNoStream, [AItem.ArchiveFileName]);
    if not AItem.IsLink and not AItem.IsDirectory then
      case header.Method of
        METHOD_STORED:
          if header.CompressedSize <> 0 then
            if zip64.CompressedSize > 0 then
              CopyStored(FZip, stream, Int64(zip64.CompressedSize))
            else
              CopyStored(FZip, stream, header.CompressedSize);
        METHOD_DEFLATED:
          if InflateTo(FZip, stream, AItem.ArchiveFileName) <> AItem.FCrc32 then
            raise EZipError.CreateFmt(SInvalidCrc, [AItem.ArchiveFileName]);
      else
        raise EZipError.CreateFmt(SUnknownMethod, [header.Method]);
      end;
  finally
    if Assigned(FOnDoneStream) then
      FOnDoneStream(Self, stream, AItem)
    else
      stream.Free;
  end;
end;

procedure TUnZipper.Examine;
begin
  if FFileName = '' then
    raise EZipError.Create(SNoFileName);
  FZip := TFileStream.Create(FFileName, fmOpenRead or fmShareDenyWrite);
  try
    ReadDirectory;
  finally
    FreeAndNil(FZip);
  end;
end;

procedure TUnZipper.UnZipAllFiles;
var
  i: Integer;
begin
  FZip := TFileStream.Create(FFileName, fmOpenRead or fmShareDenyWrite);
  try
    ReadDirectory;
    for i := 0 to FEntries.Count - 1 do
      UnZipOneFile(TFullZipFileEntry(FEntries[i]));
  finally
    FreeAndNil(FZip);
  end;
end;

end.
