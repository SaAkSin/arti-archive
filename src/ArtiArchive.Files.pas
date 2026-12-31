{ Reads and writes archives, one entry after the other. It uses no VCL, so it also works in servers and console programs.
  All names are UTF-8 and have "/" between their parts, on Windows too. One reader or writer belongs to one thread at a
  time. ArtiArchive.Components has what most programs need. }
unit ArtiArchive.Files;

{$mode delphi}{$H+}{$POINTERMATH ON}

interface

uses
  SysUtils, Classes, ArtiArchive.Lib;

type
  EArchive = ArtiArchive.Lib.EArchive;
  { There is no password, or it is wrong }
  EArchivePassword = class(EArchive);
  { An event asked to stop. Applications say nothing about it, like about every EAbort. }
  EArchiveCancelled = class(EAbort);

  { What can be written. Many more formats can be read, and are recognized by their content. afAuto goes by the name. }
  TArchiveFormat = (afAuto, afZip, af7z, afTar, afTarGz, afTarBz2, afTarXz, afTarZst);
  { For ZIP. aeTraditional is weak: take it only for programs that cannot read the
    others, as is said of the Explorer of Windows. }
  TArchiveEncryption = (aeAES256, aeAES128, aeTraditional);
  TArchiveItemKind = (akFile, akDirectory, akSymLink, akHardLink, akOther);

  TArchiveItem = record
    { The place in the archive, from 0 }
    Index: Integer;
    Name: string;
    Kind: TArchiveItemKind;
    { -1 when the archive does not say it before the data }
    Size: Int64;
    { Local time. 0 when the archive does not have it }
    Modified: TDateTime;
    Encrypted: Boolean;
    { Of a link. Of a hard link it is the name of another entry. }
    LinkTarget: string;
    { The permissions of Unix, such as &644. 0 when there are none }
    Mode: Integer;
    function IsDirectory: Boolean;
  end;

  { Attempt counts from 1. Leave Password empty to give up. }
  TArchivePasswordEvent = procedure(Sender: TObject; const Name: string; Attempt: Integer;
    var Password: string) of object;

  { Several files as one, for archives that were split }
  TVolumeStream = class(TStream)
  private
    FNames: TStringList;
    FStarts: array of Int64;
    FSize, FPosition: Int64;
    FCurrent: Integer;
    FFile: TFileStream;
  protected
    function GetSize: Int64; override;
  public
    constructor Create(Names: TStrings);
    destructor Destroy; override;
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

  TArchiveReader = class
  private
    FArchive: PArchive;
    FEntry: PArchiveEntry;
    FStream: TStream;
    FOwnsStream, FDone: Boolean;
    FBuffer: array of Byte;
    FItem: TArchiveItem;
    FFileName, FPassword, FGiven: string;
    FAttempt, FNameCodePage: Integer;
    FFailure: TObject;
    FOnPassword: TArchivePasswordEvent;
    procedure Open;
    procedure Failed(const What: string);
    procedure RaiseFailure;
    function TextOf(What: Integer): string;
    procedure ReadItem;
    function GetFormatName: string;
    function GetPosition: Int64;
    function GetSize: Int64;
  public
    { Takes the other volumes of a split archive too, whichever of them is given: x.part1.rar, x.rar with x.r00,
      x.7z.001 }
    constructor Create(const FileName: string); overload;
    { The stream has to be able to seek. }
    constructor Create(Stream: TStream; OwnsStream: Boolean = False); overload;
    destructor Destroy; override;
    { Goes to the next entry. False after the last one }
    function Next: Boolean;
    { Reads from the data of the entry. 0 at its end. Raises an error when the data are damaged. }
    function Read(var Buffer; Count: Integer): Integer;
    { Writes the rest of the data of the entry to a stream, and returns how much that was }
    function SaveTo(Stream: TStream): Int64;
    property Item: TArchiveItem read FItem;
    { Such as "ZIP 2.0 (deflation)" or "GNU tar format, gzip". Known after the first Next }
    property FormatName: string read GetFormatName;
    { How much of the archive was read, for a progress bar }
    property Position: Int64 read GetPosition;
    property Size: Int64 read GetSize;
    property Password: string read FPassword write FPassword;
    { The code page of names that are not UTF-8, as in ZIP files that older programs in Korea made. 949 at first }
    property NameCodePage: Integer read FNameCodePage write FNameCodePage;
    { Asked when Password is empty or wrong }
    property OnPassword: TArchivePasswordEvent read FOnPassword write FOnPassword;
  end;

  { Set the properties, add the entries and call Finish. Without Finish there is no file: it has another name until
    then, and an older file with the same name stays. }
  TArchiveWriter = class
  private
    FArchive: PArchive;
    FEntry: PArchiveEntry;
    FStream: TStream;
    FOwnsStream, FFinished, FBroken: Boolean;
    FFileName, FWorkName, FPassword: string;
    FFormat: TArchiveFormat;
    FEncryption: TArchiveEncryption;
    FLevel: Integer;
    FNames: TStringList;
    FFailure: TObject;
    FLeft: Int64;
    procedure SetLevel(Value: Integer);
    procedure Open;
    procedure Check(Code: Integer; const What: string);
    procedure Failed(const What: string);
    procedure Header(const Name: string; Kind: Cardinal; Size: Int64; Modified: TDateTime; Mode: Integer;
      const Target: string);
  public
    constructor Create(const FileName: string; Format: TArchiveFormat = afAuto); overload;
    constructor Create(Stream: TStream; Format: TArchiveFormat; OwnsStream: Boolean = False); overload;
    destructor Destroy; override;
    { Name is the one in the archive. "/" separates folders. Modified is local time, and 0 is now. }
    procedure AddFolder(const Name: string; Modified: TDateTime = 0; Mode: Integer = &755);
    procedure AddSymLink(const Name, Target: string; Modified: TDateTime = 0);
    procedure AddText(const Name, Text: string; Modified: TDateTime = 0);
    { The rest of the stream, from its position }
    procedure AddStream(const Name: string; Stream: TStream; Modified: TDateTime = 0; Mode: Integer = &644);
    { A file in parts: its size, then exactly as many bytes }
    procedure BeginFile(const Name: string; Size: Int64; Modified: TDateTime = 0; Mode: Integer = &644);
    procedure Write(const Buffer; Count: Integer);
    procedure EndFile;
    procedure Finish;
    property Format: TArchiveFormat read FFormat;
    { The name of the file while it is not finished }
    property WorkName: string read FWorkName;
    { 0 only stores, 9 is the smallest and slowest, -1 is what the format usually takes }
    property Level: Integer read FLevel write SetLevel;
    { Only for ZIP. The names of the files stay readable. }
    property Password: string read FPassword write FPassword;
    property Encryption: TArchiveEncryption read FEncryption write FEncryption;
  end;

{ The format that belongs to the name, or afAuto when none does }
function FormatOfName(const FileName: string): TArchiveFormat;
{ All files of a split archive in their order, or only this one }
procedure FindVolumes(const FileName: string; Names: TStrings);
{ The name of a file for the functions of SysUtils and Classes, whatever the encoding of the system is }
function OsName(const Utf8: string): RawByteString;
{ The bytes without the mark of an encoding, so that putting them together with another string converts nothing }
function Plain(const Bytes: RawByteString): string;
{ Puts Korean letters together that a Mac took apart }
function ComposeHangul(const Utf8: string): string;

implementation

uses
  {$ifdef UNIX}BaseUnix,{$endif}
  DateUtils, charset, cp949;

const
  BufferSize = 256 * 1024;

function OsName(const Utf8: string): RawByteString;
begin
  Result := Utf8;
  {$ifdef MSWINDOWS}
  SetCodePage(Result, CP_UTF8, False);
  {$else}
  { The bytes go to the system as they are. }
  SetCodePage(Result, DefaultFileSystemCodePage, False);
  {$endif}
end;

function Plain(const Bytes: RawByteString): string;
begin
  SetString(Result, PAnsiChar(Bytes), Length(Bytes));
end;

{ Text }

function IsUtf8(const Text: RawByteString): Boolean;
var
  I, More: Integer;
  B: Byte;
  Code: Cardinal;
begin
  I := 1;
  while I <= Length(Text) do
  begin
    B := Ord(Text[I]);
    Inc(I);
    case B of
      0..$7F: Continue;
      $C2..$DF: More := 1;
      $E0..$EF: More := 2;
      $F0..$F4: More := 3;
    else
      Exit(False);
    end;
    if I + More - 1 > Length(Text) then Exit(False);
    Code := B and ($3F shr More);
    while More > 0 do
    begin
      if Ord(Text[I]) and $C0 <> $80 then Exit(False);
      Code := Code shl 6 or (Ord(Text[I]) and $3F);
      Inc(I);
      Dec(More);
    end;
    if (B >= $E0) and ((Code < $800) or (Code >= $D800) and (Code < $E000)) or
      (B >= $F0) and ((Code < $10000) or (Code > $10FFFF)) then
      Exit(False);
  end;
  Result := True;
end;

function ComposeHangul(const Utf8: string): string;
var
  Source, Target: UnicodeString;
  I, N: Integer;
  C, Last: Word;
begin
  { In UTF-8 the letters begin with E1. }
  if (IndexByte(PAnsiChar(Utf8)^, Length(Utf8), $E1) < 0) or not IsUtf8(Utf8) then Exit(Utf8);
  Source := UTF8Decode(Utf8);
  SetLength(Target, Length(Source));
  N := 0;
  for I := 1 to Length(Source) do
  begin
    C := Ord(Source[I]);
    if N > 0 then
    begin
      Last := Ord(Target[N]);
      if (C >= $1161) and (C <= $1175) and (Last >= $1100) and (Last <= $1112) then
      begin
        Target[N] := UnicodeChar($AC00 + ((Last - $1100) * 21 + C - $1161) * 28);
        Continue;
      end;
      if (C >= $11A8) and (C <= $11C2) and (Last >= $AC00) and (Last <= $D7A3) and ((Last - $AC00) mod 28 = 0) then
      begin
        Target[N] := UnicodeChar(Last + C - $11A7);
        Continue;
      end;
    end;
    Inc(N);
    Target[N] := Source[I];
  end;
  SetLength(Target, N);
  Result := Plain(UTF8Encode(Target));
end;

function DecodeName(const Raw: RawByteString; CodePage: Integer): string;
var
  Map: punicodemap;
  Wide: UnicodeString;
  Bytes: RawByteString;
begin
  if IsUtf8(Raw) then Exit(ComposeHangul(Plain(Raw)));
  Map := nil;
  if CodePage = 949 then
    Map := getmap(949);
  if Map <> nil then
  begin
    { Not with the converter of the system: small servers do not know this code page. }
    SetLength(Wide, Length(Raw));
    SetLength(Wide, getunicode(PAnsiChar(Raw), Length(Raw), Map, tunicodestring(PUnicodeChar(Wide))));
  end
  else
  begin
    Bytes := Raw;
    UniqueString(AnsiString(Bytes));
    SetCodePage(Bytes, CodePage, False);
    Wide := UnicodeString(Bytes);
  end;
  Result := Plain(UTF8Encode(Wide));
end;

function LastError(Archive: PArchive): string;
begin
  Result := Plain(archive_error_string(Archive));
  if Result = '' then
    Result := 'unknown error';
end;

{ Files }

function FormatOfName(const FileName: string): TArchiveFormat;
const
  Ends: array[0..12] of string = ('.zip', '.7z', '.tar', '.tar.gz', '.tgz', '.tar.bz2', '.tbz2', '.tbz', '.tar.xz',
    '.txz', '.tar.zst', '.tzst', '.cbz');
  Formats: array[0..12] of TArchiveFormat = (afZip, af7z, afTar, afTarGz, afTarGz, afTarBz2, afTarBz2, afTarBz2,
    afTarXz, afTarXz, afTarZst, afTarZst, afZip);
var
  Name: string;
  I: Integer;
begin
  Name := LowerCase(FileName);
  for I := 0 to High(Ends) do
    if (Length(Name) > Length(Ends[I])) and
      (Copy(Name, Length(Name) - Length(Ends[I]) + 1, MaxInt) = Ends[I]) then
      Exit(Formats[I]);
  Result := afAuto;
end;

procedure FindVolumes(const FileName: string; Names: TStrings);
var
  Lower, Before, After: string;
  I, First, Digits: Integer;

  function Name(Number: Integer): string;
  begin
    Result := Before + Format('%.*d', [Digits, Number]) + After;
  end;

  { From the first one on, when it is there }
  procedure AddAll(Number: Integer);
  begin
    if not FileExists(OsName(Name(Number))) then Exit;
    Names.Clear;
    while FileExists(OsName(Name(Number))) do
    begin
      Names.Add(Name(Number));
      Inc(Number);
    end;
  end;

begin
  Names.Clear;
  Names.Add(FileName);
  Lower := LowerCase(FileName);
  I := Length(Lower);
  if Copy(Lower, I - 3, 4) = '.rar' then
  begin
    { x.part01.rar }
    Dec(I, 4);
    First := I;
    while (First > 0) and (Lower[First] in ['0'..'9']) do
      Dec(First);
    if (First < I) and (Copy(Lower, First - 4, 5) = '.part') then
    begin
      Before := Copy(FileName, 1, First);
      After := Copy(FileName, I + 1, 4);
      Digits := I - First;
      AddAll(1);
      Exit;
    end;
  end;
  if (I > 4) and ((Copy(Lower, Length(Lower) - 3, 4) = '.rar') or
    (Copy(Lower, Length(Lower) - 3, 2) = '.r') and (Lower[Length(Lower) - 1] in ['0'..'9']) and
    (Lower[Length(Lower)] in ['0'..'9'])) then
  begin
    { x.rar, x.r00, x.r01 }
    Before := Copy(FileName, 1, Length(FileName) - 3);
    After := '';
    if Copy(Lower, Length(Lower) - 3, 4) <> '.rar' then
    begin
      if FileExists(OsName(Before + 'rar')) then
        Names[0] := Before + 'rar'
      else if FileExists(OsName(Before + 'RAR')) then
        Names[0] := Before + 'RAR'
      else
        Exit;
    end;
    { The R of the first one says how the others are written. }
    Before := Before + Names[0][Length(Names[0]) - 2];
    Digits := 2;
    First := 0;
    while (First < 100) and FileExists(OsName(Name(First))) do
    begin
      Names.Add(Name(First));
      Inc(First);
    end;
    Exit;
  end;
  I := Length(Lower);
  if (I > 4) and (Lower[I - 3] = '.') and (Lower[I - 2] in ['0'..'9']) and (Lower[I - 1] in ['0'..'9']) and
    (Lower[I] in ['0'..'9']) then
  begin
    { x.7z.001 }
    Before := Copy(FileName, 1, I - 3);
    After := '';
    Digits := 3;
    AddAll(1);
  end;
end;

{ TArchiveItem }

function TArchiveItem.IsDirectory: Boolean;
begin
  Result := Kind = akDirectory;
end;

{ TVolumeStream }

constructor TVolumeStream.Create(Names: TStrings);
var
  I: Integer;
  Part: TFileStream;
begin
  inherited Create;
  FNames := TStringList.Create;
  FNames.Assign(Names);
  FCurrent := -1;
  SetLength(FStarts, FNames.Count);
  for I := 0 to FNames.Count - 1 do
  begin
    FStarts[I] := FSize;
    Part := TFileStream.Create(OsName(FNames[I]), fmOpenRead or fmShareDenyWrite);
    try
      Inc(FSize, Part.Size);
    finally
      Part.Free;
    end;
  end;
end;

destructor TVolumeStream.Destroy;
begin
  FFile.Free;
  FNames.Free;
  inherited Destroy;
end;

function TVolumeStream.GetSize: Int64;
begin
  Result := FSize;
end;

function TVolumeStream.Read(var Buffer; Count: LongInt): LongInt;
var
  Wanted: Integer;
begin
  Result := 0;
  if (FPosition >= FSize) or (Count <= 0) then Exit;
  Wanted := FNames.Count - 1;
  while FStarts[Wanted] > FPosition do
    Dec(Wanted);
  if Wanted <> FCurrent then
  begin
    FreeAndNil(FFile);
    FCurrent := -1;
    FFile := TFileStream.Create(OsName(FNames[Wanted]), fmOpenRead or fmShareDenyWrite);
    FCurrent := Wanted;
  end;
  FFile.Position := FPosition - FStarts[Wanted];
  Result := FFile.Read(Buffer, Count);
  Inc(FPosition, Result);
end;

function TVolumeStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  raise EArchive.Create('The volumes of an archive are only for reading.');
  Result := 0;
end;

function TVolumeStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  case Origin of
    soBeginning: Result := Offset;
    soCurrent: Result := FPosition + Offset;
  else
    Result := FSize + Offset;
  end;
  if Result < 0 then
    Result := 0;
  FPosition := Result;
end;

{ What libarchive calls. No exception may go through it, so they wait in FFailure. }

function ReadBytes(Archive: PArchive; Data: Pointer; out Buffer: Pointer): TArchiveCount; cdecl;
var
  Reader: TArchiveReader;
begin
  Reader := TArchiveReader(Data);
  try
    Buffer := @Reader.FBuffer[0];
    Result := Reader.FStream.Read(Reader.FBuffer[0], Length(Reader.FBuffer));
  except
    FreeAndNil(Reader.FFailure);
    Reader.FFailure := TObject(AcquireExceptionObject);
    Result := -1;
  end;
end;

function SeekTo(Archive: PArchive; Data: Pointer; Offset: Int64; Whence: Integer): Int64; cdecl;
var
  Reader: TArchiveReader;
begin
  Reader := TArchiveReader(Data);
  try
    case Whence of
      SEEK_SET: Result := Reader.FStream.Seek(Offset, soBeginning);
      SEEK_CUR: Result := Reader.FStream.Seek(Offset, soCurrent);
    else
      Result := Reader.FStream.Seek(Offset, soEnd);
    end;
  except
    FreeAndNil(Reader.FFailure);
    Reader.FFailure := TObject(AcquireExceptionObject);
    Result := ARCHIVE_FATAL;
  end;
end;

function SkipBytes(Archive: PArchive; Data: Pointer; Request: Int64): Int64; cdecl;
var
  Stream: TStream;
  Before: Int64;
begin
  try
    Stream := TArchiveReader(Data).FStream;
    Before := Stream.Position;
    if Request > Stream.Size - Before then
      Request := Stream.Size - Before;
    if Request <= 0 then Exit(0);
    Stream.Position := Before + Request;
    Result := Request;
  except
    { It reads what it cannot skip. }
    Result := 0;
  end;
end;

function AskPassword(Archive: PArchive; Data: Pointer): PAnsiChar; cdecl;
var
  Reader: TArchiveReader;
  Answer: string;
begin
  Result := nil;
  Reader := TArchiveReader(Data);
  try
    { The password of the property goes first, once for each entry. }
    Inc(Reader.FAttempt);
    Answer := '';
    if (Reader.FAttempt = 1) and (Reader.FPassword <> '') then
      Answer := Reader.FPassword
    else if Assigned(Reader.FOnPassword) then
      Reader.FOnPassword(Reader, Reader.FItem.Name, Reader.FAttempt - Ord(Reader.FPassword <> ''), Answer);
    if Answer = '' then Exit;
    Reader.FGiven := Answer;
    Result := PAnsiChar(Reader.FGiven);
  except
    FreeAndNil(Reader.FFailure);
    Reader.FFailure := TObject(AcquireExceptionObject);
  end;
end;

function WriteBytes(Archive: PArchive; Data, Buffer: Pointer; Size: TArchiveSize): TArchiveCount; cdecl;
var
  Writer: TArchiveWriter;
begin
  Writer := TArchiveWriter(Data);
  try
    Writer.FStream.WriteBuffer(Buffer^, Size);
    Result := Size;
  except
    FreeAndNil(Writer.FFailure);
    Writer.FFailure := TObject(AcquireExceptionObject);
    Result := -1;
  end;
end;

{ TArchiveReader }

constructor TArchiveReader.Create(const FileName: string);
var
  Names: TStringList;
begin
  inherited Create;
  FFileName := FileName;
  FOwnsStream := True;
  FNameCodePage := 949;
  if not FileExists(OsName(FileName)) then
    raise EArchive.CreateFmt('There is no file %s.', [FileName]);
  Names := TStringList.Create;
  try
    FindVolumes(FileName, Names);
    if Names.Count = 1 then
      FStream := TFileStream.Create(OsName(FileName), fmOpenRead or fmShareDenyWrite)
    else
      FStream := TVolumeStream.Create(Names);
  finally
    Names.Free;
  end;
end;

constructor TArchiveReader.Create(Stream: TStream; OwnsStream: Boolean);
begin
  inherited Create;
  FNameCodePage := 949;
  FStream := Stream;
  FOwnsStream := OwnsStream;
end;

destructor TArchiveReader.Destroy;
var
  Before: Pointer;
begin
  if FArchive <> nil then
  begin
    Before := arti_archive_enter();
    archive_read_free(FArchive);
    arti_archive_leave(Before);
  end;
  FFailure.Free;
  if FOwnsStream then
    FStream.Free;
  inherited Destroy;
end;

procedure TArchiveReader.RaiseFailure;
var
  Failure: TObject;
begin
  Failure := FFailure;
  if Failure = nil then Exit;
  FFailure := nil;
  raise Failure;
end;

procedure TArchiveReader.Failed(const What: string);
var
  Text, Where: string;
begin
  RaiseFailure;
  Text := LastError(FArchive);
  Where := What;
  if (Where = '') and (FFileName <> '') then
    Where := FFileName;
  if Where <> '' then
    Where := Where + ': ';
  if (Pos('passphrase', LowerCase(Text)) > 0) and (FGiven = '') then
    raise EArchivePassword.Create(Where + 'a password is needed.');
  if Pos('passphrase', LowerCase(Text)) > 0 then
    raise EArchivePassword.Create(Where + 'the password is wrong.');
  { The old encryption notices most wrong passwords at once, and the others only by data that make no sense. }
  if FItem.Encrypted and (FGiven <> '') then
    raise EArchivePassword.Create(Where + 'the password is wrong, or the file is damaged: ' + Text);
  raise EArchive.Create(Where + Text);
end;

procedure TArchiveReader.Open;
begin
  NeedArchive;
  SetLength(FBuffer, BufferSize);
  FArchive := archive_read_new();
  if FArchive = nil then
    raise EOutOfMemory.Create('There is no memory for the archive.');
  { Not those that need other programs, nor mtree, which would recognize texts }
  archive_read_support_filter_gzip(FArchive);
  archive_read_support_filter_bzip2(FArchive);
  archive_read_support_filter_xz(FArchive);
  archive_read_support_filter_lzma(FArchive);
  archive_read_support_filter_lzip(FArchive);
  archive_read_support_filter_zstd(FArchive);
  archive_read_support_filter_lz4(FArchive);
  archive_read_support_filter_compress(FArchive);
  archive_read_support_filter_rpm(FArchive);
  archive_read_support_format_zip(FArchive);
  archive_read_support_format_7zip(FArchive);
  archive_read_support_format_tar(FArchive);
  archive_read_support_format_rar(FArchive);
  archive_read_support_format_rar5(FArchive);
  archive_read_support_format_cab(FArchive);
  archive_read_support_format_lha(FArchive);
  archive_read_support_format_iso9660(FArchive);
  archive_read_support_format_cpio(FArchive);
  archive_read_support_format_ar(FArchive);
  { A single file that is only compressed, such as x.log.gz }
  archive_read_support_format_raw(FArchive);
  archive_read_set_passphrase_callback(FArchive, Self, AskPassword);
  archive_read_set_callback_data(FArchive, Self);
  archive_read_set_read_callback(FArchive, ReadBytes);
  archive_read_set_seek_callback(FArchive, SeekTo);
  archive_read_set_skip_callback(FArchive, SkipBytes);
  if archive_read_open1(FArchive) < ARCHIVE_WARN then
    Failed('');
end;

function TArchiveReader.TextOf(What: Integer): string;
var
  Text: PAnsiChar;
begin
  Text := arti_archive_raw_name(FEntry, What);
  if Text <> nil then Exit(DecodeName(RawByteString(Text), FNameCodePage));
  case What of
    RawPathName: Text := archive_entry_pathname_utf8(FEntry);
    RawSymLink: Text := archive_entry_symlink_utf8(FEntry);
  else
    Text := archive_entry_hardlink_utf8(FEntry);
  end;
  Result := ComposeHangul(Plain(RawByteString(Text)));
end;

procedure TArchiveReader.ReadItem;
var
  I: Integer;
begin
  FItem.Name := TextOf(RawPathName);
  FItem.Mode := archive_entry_perm(FEntry) and &777;
  FItem.LinkTarget := '';
  case archive_entry_filetype(FEntry) and AE_IFMT of
    AE_IFREG, 0: FItem.Kind := akFile;
    AE_IFDIR: FItem.Kind := akDirectory;
    AE_IFLNK:
      begin
        FItem.Kind := akSymLink;
        FItem.LinkTarget := TextOf(RawSymLink);
      end;
  else
    FItem.Kind := akOther;
  end;
  if FItem.Kind = akFile then
  begin
    FItem.LinkTarget := TextOf(RawHardLink);
    if FItem.LinkTarget <> '' then
      FItem.Kind := akHardLink;
  end;
  FItem.Size := -1;
  if archive_entry_size_is_set(FEntry) <> 0 then
    FItem.Size := archive_entry_size(FEntry);
  FItem.Modified := 0;
  if archive_entry_mtime_is_set(FEntry) <> 0 then
    FItem.Modified := UnixToDateTime(archive_entry_mtime(FEntry), False);
  FItem.Encrypted := (archive_entry_is_data_encrypted(FEntry) <> 0) or
    (archive_entry_is_metadata_encrypted(FEntry) <> 0);
  if archive_format(FArchive) and ARCHIVE_FORMAT_BASE_MASK = ARCHIVE_FORMAT_RAW then
  begin
    { This format takes everything. Without a compression it is no archive. }
    if archive_filter_count(FArchive) <= 1 then
      raise EArchive.CreateFmt('%s is no archive, or one of an unknown kind.', [FFileName]);
    FItem.Name := ChangeFileExt(ExtractFileName(FFileName), '');
    if FItem.Name = '' then
      FItem.Name := 'data';
    FItem.Mode := 0;
  end;
  { Folders say what they are with Kind. }
  I := Length(FItem.Name);
  while (I > 1) and (FItem.Name[I] = '/') do
    Dec(I);
  SetLength(FItem.Name, I);
end;

function TArchiveReader.Next: Boolean;
var
  Code: Integer;
  Before: Pointer;
begin
  if FDone then Exit(False);
  if FArchive = nil then
  begin
    FItem.Index := -1;
    Open;
  end;
  FAttempt := 0;
  Before := arti_archive_enter();
  try
    repeat
      Code := archive_read_next_header(FArchive, FEntry);
    until Code <> ARCHIVE_RETRY;
    if FFailure <> nil then
      RaiseFailure;
    if Code = ARCHIVE_EOF then
    begin
      FDone := True;
      Exit(False);
    end;
    if Code < ARCHIVE_WARN then
    begin
      FItem.Encrypted := False;
      Failed('');
    end;
    Inc(FItem.Index);
    ReadItem;
  finally
    arti_archive_leave(Before);
  end;
  Result := True;
end;

function TArchiveReader.Read(var Buffer; Count: Integer): Integer;
var
  Code: TArchiveCount;
  Before: Pointer;
begin
  if (FEntry = nil) or FDone then
    raise EArchive.Create('There is no entry to read. Call Next first.');
  if Count <= 0 then Exit(0);
  { Libarchive would take the encrypted data of some of them for damaged ones. }
  if FItem.Encrypted and (archive_format(FArchive) and ARCHIVE_FORMAT_BASE_MASK <> ARCHIVE_FORMAT_ZIP) then
    raise EArchive.CreateFmt('%s is encrypted. That can only be read in ZIP files, and this is %s.', [FItem.Name,
      FormatName]);
  Before := arti_archive_enter();
  try
    repeat
      Code := archive_read_data(FArchive, @Buffer, Count);
    until Code <> ARCHIVE_RETRY;
    if (Code < 0) or (FFailure <> nil) then
      Failed(FItem.Name);
  finally
    arti_archive_leave(Before);
  end;
  Result := Code;
end;

function TArchiveReader.SaveTo(Stream: TStream): Int64;
var
  Data: array of Byte;
  Count: Integer;
begin
  Result := 0;
  SetLength(Data, BufferSize);
  repeat
    Count := Read(Data[0], Length(Data));
    if Count > 0 then
      Stream.WriteBuffer(Data[0], Count);
    Inc(Result, Count);
  until Count = 0;
end;

function TArchiveReader.GetFormatName: string;
var
  I: Integer;
begin
  Result := '';
  if FArchive = nil then Exit;
  if archive_format(FArchive) and ARCHIVE_FORMAT_BASE_MASK <> ARCHIVE_FORMAT_RAW then
    Result := Plain(RawByteString(archive_format_name(FArchive)));
  for I := 0 to archive_filter_count(FArchive) - 1 do
    if archive_filter_code(FArchive, I) <> 0 then
    begin
      if Result <> '' then
        Result := Result + ', ';
      Result := Result + Plain(RawByteString(archive_filter_name(FArchive, I)));
    end;
end;

function TArchiveReader.GetPosition: Int64;
begin
  Result := 0;
  if FArchive <> nil then
    Result := archive_filter_bytes(FArchive, -1);
  if Result > Size then
    Result := Size;
end;

function TArchiveReader.GetSize: Int64;
begin
  Result := FStream.Size;
end;

{ TArchiveWriter }

constructor TArchiveWriter.Create(const FileName: string; Format: TArchiveFormat);
begin
  inherited Create;
  FLevel := -1;
  FFormat := Format;
  if Format = afAuto then
    FFormat := FormatOfName(FileName);
  if FFormat = afAuto then
    raise EArchive.CreateFmt('The name %s does not say which kind of archive it is to be. Archives can be written as ' +
      '.zip, .7z, .tar, .tar.gz, .tar.bz2, .tar.xz and .tar.zst.', [FileName]);
  FFileName := FileName;
  FOwnsStream := True;
  FNames := TStringList.Create;
  FNames.CaseSensitive := True;
  FNames.UseLocale := False;
  FNames.Sorted := True;
end;

constructor TArchiveWriter.Create(Stream: TStream; Format: TArchiveFormat; OwnsStream: Boolean);
begin
  { Create(FileName) without a file }
  inherited Create;
  if Format = afAuto then
    raise EArchive.Create('A stream has no name that says the format. Give another one than afAuto.');
  FLevel := -1;
  FFormat := Format;
  FStream := Stream;
  FOwnsStream := OwnsStream;
  FNames := TStringList.Create;
  FNames.CaseSensitive := True;
  FNames.UseLocale := False;
  FNames.Sorted := True;
end;

destructor TArchiveWriter.Destroy;
var
  Before: Pointer;
begin
  if FArchive <> nil then
  begin
    Before := arti_archive_enter();
    { Otherwise it would still finish the archive. }
    if not FFinished then
      archive_write_fail(FArchive);
    archive_write_free(FArchive);
    if FEntry <> nil then
      archive_entry_free(FEntry);
    arti_archive_leave(Before);
  end;
  if FOwnsStream then
    FreeAndNil(FStream);
  if (FWorkName <> '') and not FFinished then
    SysUtils.DeleteFile(OsName(FWorkName));
  FFailure.Free;
  FNames.Free;
  inherited Destroy;
end;

procedure TArchiveWriter.SetLevel(Value: Integer);
begin
  if (Value < -1) or (Value > 9) then
    raise EArchive.Create('The level of compression is from 0 to 9, or -1 for the usual one.');
  FLevel := Value;
end;

procedure TArchiveWriter.Failed(const What: string);
var
  Failure: TObject;
begin
  FBroken := True;
  Failure := FFailure;
  if Failure <> nil then
  begin
    FFailure := nil;
    raise Failure;
  end;
  raise EArchive.Create(What + ': ' + LastError(FArchive));
end;

procedure TArchiveWriter.Check(Code: Integer; const What: string);
begin
  if (Code < ARCHIVE_WARN) or (FFailure <> nil) then
    Failed(What);
end;

procedure TArchiveWriter.Open;
const
  Encryptions: array[TArchiveEncryption] of PAnsiChar = ('aes256', 'aes128', 'traditional');
var
  Number: Integer;
  Id: TGUID;

  procedure Need(Code: Integer);
  begin
    if Code <> ARCHIVE_OK then
      Failed(FFileName);
  end;

begin
  if (FPassword <> '') and (FFormat <> afZip) then
    raise EArchive.Create('Only ZIP files can be written with a password.');
  if FStream = nil then
  begin
    CreateGUID(Id);
    FWorkName := ExtractFilePath(FFileName) + '.arti-' + Copy(StringReplace(GUIDToString(Id), '-', '', [rfReplaceAll]),
      2, 16) + '.part';
    try
      FStream := TFileStream.Create(OsName(FWorkName), fmCreate);
    except
      FWorkName := '';
      raise;
    end;
  end;
  FArchive := archive_write_new();
  FEntry := archive_entry_new();
  if (FArchive = nil) or (FEntry = nil) then
    raise EOutOfMemory.Create('There is no memory for the archive.');
  { Nothing after the end of the archive }
  Need(archive_write_set_bytes_in_last_block(FArchive, 1));
  case FFormat of
    afZip:
      begin
        Need(archive_write_set_format_zip(FArchive));
        Need(archive_write_set_format_option(FArchive, nil, 'hdrcharset', 'UTF-8'));
        if FPassword <> '' then
        begin
          Need(archive_write_set_format_option(FArchive, nil, 'encryption', Encryptions[FEncryption]));
          Need(archive_write_set_passphrase(FArchive, PAnsiChar(FPassword)));
        end;
      end;
    af7z: Need(archive_write_set_format_7zip(FArchive));
  else
    Need(archive_write_set_format_pax_restricted(FArchive));
  end;
  case FFormat of
    afTarGz: Need(archive_write_add_filter_gzip(FArchive));
    afTarBz2: Need(archive_write_add_filter_bzip2(FArchive));
    afTarXz: Need(archive_write_add_filter_xz(FArchive));
    afTarZst: Need(archive_write_add_filter_zstd(FArchive));
  end;
  Number := FLevel;
  if Number >= 0 then
    case FFormat of
      afZip, af7z:
        Need(archive_write_set_format_option(FArchive, nil, 'compression-level', PAnsiChar(IntToStr(Number))));
      afTarGz, afTarBz2, afTarXz, afTarZst:
        begin
          { From 1 to 9 there, and to 19 here }
          if (FFormat = afTarBz2) and (Number = 0) then
            Number := 1;
          if FFormat = afTarZst then
            Number := Number * 2 + 1;
          Need(archive_write_set_filter_option(FArchive, nil, 'compression-level', PAnsiChar(IntToStr(Number))));
        end;
    end;
  Check(archive_write_open2(FArchive, Self, nil, WriteBytes, nil, nil), FFileName);
end;

{$ifdef MSWINDOWS}
function WideName(const Name: string): UnicodeString;
begin
  Result := UTF8Decode(Name);
end;
{$else}
{ Here wchar_t of C has 4 bytes. }
function WideName(const Name: string): UCS4String;
begin
  Result := UnicodeStringToUCS4String(UTF8Decode(Name));
end;
{$endif}

procedure TArchiveWriter.Header(const Name: string; Kind: Cardinal; Size: Int64; Modified: TDateTime; Mode: Integer;
  const Target: string);
var
  Clean, Given: string;
  Before: Pointer;
begin
  if FFinished then
    raise EArchive.Create('The archive is finished.');
  if FBroken then
    raise EArchive.Create('The archive cannot go on after an error.');
  if FLeft > 0 then
    raise EArchive.CreateFmt('%d bytes are missing before %s.', [FLeft, Name]);
  Clean := ComposeHangul(Name);
  {$ifdef MSWINDOWS}
  Clean := StringReplace(Clean, '\', '/', [rfReplaceAll]);
  {$endif}
  while (Clean <> '') and (Clean[1] = '/') do
    Delete(Clean, 1, 1);
  while (Clean <> '') and (Clean[Length(Clean)] = '/') do
    SetLength(Clean, Length(Clean) - 1);
  if Clean = '' then
    raise EArchive.Create('An entry of an archive needs a name.');
  if FNames.IndexOf(Clean) >= 0 then
    raise EArchive.CreateFmt('%s is already in the archive.', [Clean]);
  NeedArchive;
  Before := arti_archive_enter();
  try
    if FArchive = nil then
      Open;
    archive_entry_free(FEntry);
    FEntry := archive_entry_new();
    Given := Clean;
    if Kind = AE_IFDIR then
      Given := Given + '/';
    { Not as UTF-8. On macOS libarchive then takes the Korean letters apart, and on Windows the 7z format gets no name. }
    archive_entry_copy_pathname_w(FEntry, Pointer(WideName(Given)));
    archive_entry_set_filetype(FEntry, Kind);
    archive_entry_set_perm(FEntry, Mode and &777);
    if Kind = AE_IFLNK then
      archive_entry_copy_symlink_w(FEntry, Pointer(WideName(ComposeHangul(Target))));
    archive_entry_set_size(FEntry, Size);
    if Modified = 0 then
      Modified := Now;
    archive_entry_set_mtime(FEntry, DateTimeToUnix(Modified, False), 0);
    Check(archive_write_header(FArchive, FEntry), Clean);
  finally
    arti_archive_leave(Before);
  end;
  FNames.Add(Clean);
  FLeft := Size;
end;

procedure TArchiveWriter.AddFolder(const Name: string; Modified: TDateTime; Mode: Integer);
begin
  Header(Name, AE_IFDIR, 0, Modified, Mode, '');
  EndFile;
end;

procedure TArchiveWriter.AddSymLink(const Name, Target: string; Modified: TDateTime);
begin
  if Target = '' then
    raise EArchive.CreateFmt('The link %s points to nothing.', [Name]);
  Header(Name, AE_IFLNK, 0, Modified, &777, Target);
  EndFile;
end;

procedure TArchiveWriter.AddText(const Name, Text: string; Modified: TDateTime);
begin
  BeginFile(Name, Length(Text), Modified);
  if Text <> '' then
    Write(Text[1], Length(Text));
  EndFile;
end;

procedure TArchiveWriter.AddStream(const Name: string; Stream: TStream; Modified: TDateTime; Mode: Integer);
var
  Data: array of Byte;
  Left: Int64;
  Count: Integer;
begin
  Left := Stream.Size - Stream.Position;
  BeginFile(Name, Left, Modified, Mode);
  SetLength(Data, BufferSize);
  while Left > 0 do
  begin
    Count := Length(Data);
    if Count > Left then
      Count := Left;
    Stream.ReadBuffer(Data[0], Count);
    Write(Data[0], Count);
    Dec(Left, Count);
  end;
  EndFile;
end;

procedure TArchiveWriter.BeginFile(const Name: string; Size: Int64; Modified: TDateTime; Mode: Integer);
begin
  if Size < 0 then
    raise EArchive.CreateFmt('The size of %s is below 0.', [Name]);
  Header(Name, AE_IFREG, Size, Modified, Mode, '');
end;

procedure TArchiveWriter.Write(const Buffer; Count: Integer);
var
  Before: Pointer;
  Done: TArchiveCount;
  Start: PByte;
begin
  if Count > FLeft then
    raise EArchive.CreateFmt('The file gets %d bytes more than it was to have.', [Count - FLeft]);
  Start := @Buffer;
  Before := arti_archive_enter();
  try
    while Count > 0 do
    begin
      Done := archive_write_data(FArchive, Start, Count);
      if (Done <= 0) or (FFailure <> nil) then
        Failed(FFileName);
      Inc(Start, Done);
      Dec(Count, Done);
      Dec(FLeft, Done);
    end;
  finally
    arti_archive_leave(Before);
  end;
end;

procedure TArchiveWriter.EndFile;
var
  Before: Pointer;
begin
  if FLeft > 0 then
    raise EArchive.CreateFmt('The file is %d bytes shorter than it was to be.', [FLeft]);
  if FArchive = nil then Exit;
  Before := arti_archive_enter();
  try
    Check(archive_write_finish_entry(FArchive), FFileName);
  finally
    arti_archive_leave(Before);
  end;
end;

procedure TArchiveWriter.Finish;
var
  Before: Pointer;
begin
  if FFinished then Exit;
  if FBroken then
    raise EArchive.Create('The archive cannot be finished after an error.');
  if FLeft > 0 then
    raise EArchive.CreateFmt('The last file is %d bytes shorter than it was to be.', [FLeft]);
  NeedArchive;
  Before := arti_archive_enter();
  try
    if FArchive = nil then
      Open;
    Check(archive_write_close(FArchive), FFileName);
  finally
    arti_archive_leave(Before);
  end;
  if FWorkName <> '' then
  begin
    FreeAndNil(FStream);
    {$ifdef MSWINDOWS}
    if FileExists(OsName(FFileName)) and not SysUtils.DeleteFile(OsName(FFileName)) then
      raise EArchive.CreateFmt('%s cannot be replaced.', [FFileName]);
    {$endif}
    if not RenameFile(OsName(FWorkName), OsName(FFileName)) then
      raise EArchive.CreateFmt('%s cannot be written.', [FFileName]);
  end;
  FFinished := True;
end;

end.
