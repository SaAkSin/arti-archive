{ Components that list, extract and make archives. ArtiArchive.Files does the work. They use no VCL, so they can also be
  created in code, in a server for example. The methods return when the work is done. A program with a window either
  calls them in a thread, or shows the progress in OnProgress. }
unit ArtiArchive.Components;

{$mode delphi}{$H+}

interface

uses
  SysUtils, Classes, ArtiArchive.Files;

type
  TArchiveItem = ArtiArchive.Files.TArchiveItem;
  TArchiveItemKind = ArtiArchive.Files.TArchiveItemKind;
  TArchiveFormat = ArtiArchive.Files.TArchiveFormat;
  TArchiveEncryption = ArtiArchive.Files.TArchiveEncryption;
  TArchivePasswordEvent = ArtiArchive.Files.TArchivePasswordEvent;

  { Done and Total are bytes: of the archive when reading, and of the files when writing. Name is the present entry. }
  TArchiveProgressEvent = procedure(Sender: TObject; const Name: string; Done, Total: Int64;
    var Cancel: Boolean) of object;
  { FileName is where the entry goes, and can be changed. Extract False leaves the entry out. }
  TArchiveItemEvent = procedure(Sender: TObject; const Item: TArchiveItem; var FileName: string;
    var Extract: Boolean) of object;

  { What happens to a file that is there already }
  TArchiveOverwrite = (aoReplace, aoSkip, aoRename, aoError);

  { What an archive contains. It reads the archive with the first question. }
  TArchiveList = class(TComponent)
  private
    FFileName, FFormatName: string;
    FItems: array of TArchiveItem;
    FCount, FNameCodePage: Integer;
    FIsOpen: Boolean;
    procedure SetFileName(const Value: string);
    procedure SetNameCodePage(Value: Integer);
    function GetCount: Integer;
    function GetItem(Index: Integer): TArchiveItem;
    function GetFormatName: string;
    function GetTotalSize: Int64;
    function GetEncrypted: Boolean;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Open;
    procedure Close;
    { -1 when there is no such entry }
    function IndexOf(const Name: string): Integer;
    { The names, one in a line. Folders end with "/". }
    procedure GetNames(Names: TStrings);
    property IsOpen: Boolean read FIsOpen;
    property Count: Integer read GetCount;
    property Items[Index: Integer]: TArchiveItem read GetItem; default;
    property FormatName: string read GetFormatName;
    { The size of all files together, as far as the archive says it }
    property TotalSize: Int64 read GetTotalSize;
    { Some file needs a password }
    property Encrypted: Boolean read GetEncrypted;
  published
    property FileName: string read FFileName write SetFileName;
    { For names that are not UTF-8 }
    property NameCodePage: Integer read FNameCodePage write SetNameCodePage default 949;
  end;

  TArchiveExtractor = class(TComponent)
  private
    FFileName, FFolder, FPassword: string;
    FOverwrite: TArchiveOverwrite;
    FMaxTotalSize, FWritten, FDone: Int64;
    FNameCodePage: Integer;
    FWarnings, FNames, FPaths, FLinks, FFolders, FGood: TStringList;
    FOnPassword: TArchivePasswordEvent;
    FOnItem: TArchiveItemEvent;
    FOnProgress: TArchiveProgressEvent;
    function GetWarnings: TStrings;
    function NewReader: TArchiveReader;
    procedure AskPassword(Sender: TObject; const Name: string; Attempt: Integer; var Password: string);
    procedure Progress(Reader: TArchiveReader; Ready: Boolean = False);
    procedure Copy(Reader: TArchiveReader; Target: TStream);
    function PathOf(const Name: string): string;
    procedure NeedFolder(const Path: string);
    function Place(var Path: string): Boolean;
    procedure SaveFile(Reader: TArchiveReader; const Path: string);
    procedure SaveLinks;
    function Run(Names: TStrings): Integer;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { Extracts everything into Folder, and returns how many files, folders and links that were. }
    function ExtractAll: Integer;
    { Only these names, and all that is in the folders among them. An error when one of them is not there. }
    function Extract(const Names: array of string): Integer;
    { One file into a stream, without Folder }
    procedure ExtractTo(const Name: string; Stream: TStream);
    { Reads everything and writes nothing. Raises an error when the archive is damaged or the password is wrong. }
    procedure Test;
    { What was left out the last time: devices, and links that lead out of the folder }
    property Warnings: TStrings read GetWarnings;
  published
    property FileName: string read FFileName write FFileName;
    { It is made when it is not there. }
    property Folder: string read FFolder write FFolder;
    property Password: string read FPassword write FPassword;
    property Overwrite: TArchiveOverwrite read FOverwrite write FOverwrite default aoReplace;
    { Raises an error when the files get larger than this together. For archives from strangers, which can be small and
      have files that fill the disk. 0 is no limit. }
    property MaxTotalSize: Int64 read FMaxTotalSize write FMaxTotalSize default 0;
    property NameCodePage: Integer read FNameCodePage write FNameCodePage default 949;
    { Asked when Password is empty or wrong }
    property OnPassword: TArchivePasswordEvent read FOnPassword write FOnPassword;
    property OnItem: TArchiveItemEvent read FOnItem write FOnItem;
    property OnProgress: TArchiveProgressEvent read FOnProgress write FOnProgress;
  end;

  TArchiveMaker = class(TComponent)
  private
    FFileName, FPassword: string;
    FFormat: TArchiveFormat;
    FEncryption: TArchiveEncryption;
    FLevel: Integer;
    FFiles, FSources, FTargets: TStringList;
    FDone, FTotal: Int64;
    FOnProgress: TArchiveProgressEvent;
    function GetFiles: TStrings;
    procedure SetFiles(Value: TStrings);
    procedure SetLevel(Value: Integer);
    procedure Collect(const Path, Name: string);
    procedure Progress(const Name: string);
    procedure Store(Writer: TArchiveWriter; const Path, Name: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { A file or a folder under another name than its own, such as Add('/tmp/x1.txt', 'docs/read me.txt'). An empty name
      puts what is in the folder at the top of the archive. }
    procedure Add(const Path, Name: string);
    { Forgets Files and what Add got }
    procedure Clear;
    { Makes the archive, and returns how many files, folders and links it has. An older file with this name is replaced
      at the end, when nothing went wrong. }
    function Make: Integer;
  published
    property FileName: string read FFileName write FFileName;
    { Files and folders on this computer. They get their own names in the archive, without the folders above. }
    property Files: TStrings read GetFiles write SetFiles;
    { afAuto goes by the end of FileName. }
    property Format: TArchiveFormat read FFormat write FFormat default afAuto;
    { 0 only stores, 9 is the smallest and slowest, -1 is what the format usually takes }
    property Level: Integer read FLevel write SetLevel default -1;
    { Only for ZIP. The names of the files stay readable. }
    property Password: string read FPassword write FPassword;
    property Encryption: TArchiveEncryption read FEncryption write FEncryption default aeAES256;
    property OnProgress: TArchiveProgressEvent read FOnProgress write FOnProgress;
  end;

implementation

uses
  {$ifdef UNIX}BaseUnix,{$endif}
  {$ifdef MSWINDOWS}Windows,{$endif}
  DateUtils;

type
  TPathKind = (pkNothing, pkFile, pkFolder, pkLink, pkOther);

{ What is there, without following a link }
function KindOf(const Path: string): TPathKind;
{$ifdef UNIX}
var
  Info: TStat;
begin
  if fpLStat(OsName(Path), Info) <> 0 then
    Result := pkNothing
  else if fpS_ISLNK(Info.st_mode) then
    Result := pkLink
  else if fpS_ISDIR(Info.st_mode) then
    Result := pkFolder
  else if fpS_ISREG(Info.st_mode) then
    Result := pkFile
  else
    Result := pkOther;
end;
{$else}
var
  Found: DWORD;
begin
  Found := GetFileAttributesW(PWideChar(UTF8Decode(Path)));
  if Found = INVALID_FILE_ATTRIBUTES then
    Result := pkNothing
  else if Found and FILE_ATTRIBUTE_REPARSE_POINT <> 0 then
    Result := pkLink
  else if Found and FILE_ATTRIBUTE_DIRECTORY <> 0 then
    Result := pkFolder
  else
    Result := pkFile;
end;
{$endif}

function LocalPath(const Name: string): string;
begin
  Result := Name;
  {$ifdef MSWINDOWS}
  Result := StringReplace(Result, '/', '\', [rfReplaceAll]);
  {$endif}
end;

procedure SetTime(const Path: string; Modified: TDateTime);
{$ifdef UNIX}
var
  Times: TUTimBuf;
begin
  Times.actime := DateTimeToUnix(Modified, False);
  Times.modtime := Times.actime;
  fpUtime(OsName(Path), @Times);
end;
{$else}
var
  Handle: THandle;
  Ticks: Int64;
  Time: TFileTime;
begin
  { Folders too, which FileSetDate cannot do }
  Handle := CreateFileW(PWideChar(UTF8Decode(Path)), FILE_WRITE_ATTRIBUTES, FILE_SHARE_READ or FILE_SHARE_WRITE, nil,
    OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  if Handle = INVALID_HANDLE_VALUE then Exit;
  Ticks := (DateTimeToUnix(Modified, False) + 11644473600) * 10000000;
  Time.dwLowDateTime := DWORD(Ticks and $FFFFFFFF);
  Time.dwHighDateTime := DWORD(Ticks shr 32);
  SetFileTime(Handle, nil, nil, @Time);
  CloseHandle(Handle);
end;
{$endif}

{ TArchiveList }

constructor TArchiveList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FNameCodePage := 949;
end;

procedure TArchiveList.SetFileName(const Value: string);
begin
  if FFileName = Value then Exit;
  Close;
  FFileName := Value;
end;

procedure TArchiveList.SetNameCodePage(Value: Integer);
begin
  if FNameCodePage = Value then Exit;
  Close;
  FNameCodePage := Value;
end;

procedure TArchiveList.Open;
var
  Reader: TArchiveReader;
begin
  if FIsOpen then Exit;
  if FFileName = '' then
    raise EArchive.Create('FileName is empty.');
  Close;
  Reader := TArchiveReader.Create(FFileName);
  try
    Reader.NameCodePage := FNameCodePage;
    while Reader.Next do
    begin
      if FCount = Length(FItems) then
        SetLength(FItems, FCount * 2 + 16);
      FItems[FCount] := Reader.Item;
      Inc(FCount);
    end;
    FFormatName := Reader.FormatName;
    FIsOpen := True;
  finally
    Reader.Free;
    if not FIsOpen then
      Close;
  end;
end;

procedure TArchiveList.Close;
begin
  FIsOpen := False;
  FItems := nil;
  FCount := 0;
  FFormatName := '';
end;

function TArchiveList.GetCount: Integer;
begin
  Open;
  Result := FCount;
end;

function TArchiveList.GetItem(Index: Integer): TArchiveItem;
begin
  Open;
  if (Index < 0) or (Index >= FCount) then
    raise EArchive.CreateFmt('There is no entry %d in %s.', [Index, FFileName]);
  Result := FItems[Index];
end;

function TArchiveList.GetFormatName: string;
begin
  Open;
  Result := FFormatName;
end;

function TArchiveList.GetTotalSize: Int64;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Count - 1 do
    if (FItems[I].Kind = akFile) and (FItems[I].Size > 0) then
      Inc(Result, FItems[I].Size);
end;

function TArchiveList.GetEncrypted: Boolean;
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    if FItems[I].Encrypted then Exit(True);
  Result := False;
end;

function TArchiveList.IndexOf(const Name: string): Integer;
begin
  for Result := 0 to Count - 1 do
    if FItems[Result].Name = Name then Exit;
  Result := -1;
end;

procedure TArchiveList.GetNames(Names: TStrings);
var
  I: Integer;
begin
  Names.BeginUpdate;
  try
    Names.Clear;
    for I := 0 to Count - 1 do
      if FItems[I].IsDirectory then
        Names.Add(FItems[I].Name + '/')
      else
        Names.Add(FItems[I].Name);
  finally
    Names.EndUpdate;
  end;
end;

{ TArchiveExtractor }

constructor TArchiveExtractor.Create(AOwner: TComponent);

  function NewList: TStringList;
  begin
    Result := TStringList.Create;
    Result.CaseSensitive := True;
    Result.UseLocale := False;
  end;

begin
  inherited Create(AOwner);
  FNameCodePage := 949;
  FWarnings := NewList;
  { The names of the files, and with the same index where they are }
  FNames := NewList;
  FPaths := NewList;
  FLinks := NewList;
  FFolders := NewList;
  FGood := NewList;
  FGood.Sorted := True;
end;

destructor TArchiveExtractor.Destroy;
begin
  FWarnings.Free;
  FNames.Free;
  FPaths.Free;
  FLinks.Free;
  FFolders.Free;
  FGood.Free;
  inherited Destroy;
end;

function TArchiveExtractor.GetWarnings: TStrings;
begin
  Result := FWarnings;
end;

procedure TArchiveExtractor.AskPassword(Sender: TObject; const Name: string; Attempt: Integer; var Password: string);
begin
  FOnPassword(Self, Name, Attempt, Password);
end;

function TArchiveExtractor.NewReader: TArchiveReader;
begin
  if FFileName = '' then
    raise EArchive.Create('FileName is empty.');
  FWritten := 0;
  FDone := 0;
  Result := TArchiveReader.Create(FFileName);
  Result.Password := FPassword;
  Result.NameCodePage := FNameCodePage;
  if Assigned(FOnPassword) then
    Result.OnPassword := AskPassword;
end;

procedure TArchiveExtractor.Progress(Reader: TArchiveReader; Ready: Boolean);
var
  Cancel: Boolean;
begin
  if not Assigned(FOnProgress) then Exit;
  Cancel := False;
  { The end of a ZIP file, where the names are, is not read again. }
  if Ready then
    FDone := Reader.Size;
  FOnProgress(Self, Reader.Item.Name, FDone, Reader.Size, Cancel);
  if Cancel then
    raise EArchiveCancelled.Create('The extraction was cancelled.');
end;

{ The data of the present entry. Target can be nil. }
procedure TArchiveExtractor.Copy(Reader: TArchiveReader; Target: TStream);
var
  Data: array of Byte;
  Count: Integer;
begin
  SetLength(Data, 256 * 1024);
  repeat
    Count := Reader.Read(Data[0], Length(Data));
    Inc(FWritten, Count);
    { Between the data the place says nothing: ZIP and 7z have the names at the end, and those are read first. }
    if (Count > 0) and (Reader.Position > FDone) then
      FDone := Reader.Position;
    if (FMaxTotalSize > 0) and (FWritten > FMaxTotalSize) then
      raise EArchive.CreateFmt('The files in %s are larger than the %d bytes that are allowed.', [FFileName,
        FMaxTotalSize]);
    if (Target <> nil) and (Count > 0) then
      Target.WriteBuffer(Data[0], Count);
    Progress(Reader);
  until Count = 0;
end;

{ The place of an entry below the folder, with "/". An error when the name wants to leave it }
function TArchiveExtractor.PathOf(const Name: string): string;
var
  Parts: TStringList;
  Part: string;
  I: Integer;
  {$ifdef MSWINDOWS}
  J: Integer;
  Base: string;
  {$endif}
begin
  Result := '';
  Parts := TStringList.Create;
  try
    Parts.StrictDelimiter := True;
    Parts.QuoteChar := #0;
    Parts.Delimiter := '/';
    {$ifdef MSWINDOWS}
    Parts.DelimitedText := StringReplace(Name, '\', '/', [rfReplaceAll]);
    {$else}
    Parts.DelimitedText := Name;
    {$endif}
    for I := 0 to Parts.Count - 1 do
    begin
      Part := Parts[I];
      if (Part = '') or (Part = '.') then Continue;
      if (Part = '..') or (Pos(#0, Part) > 0) then
        raise EArchive.CreateFmt('The name %s in %s leads out of the folder.', [Name, FFileName]);
      {$ifdef MSWINDOWS}
      { "C:", other streams of a file, devices, and what Windows cuts off }
      for J := 1 to Length(Part) do
        if Part[J] in [#1..#31, ':', '*', '?', '"', '<', '>', '|'] then
          Part[J] := '_';
      while (Part <> '') and (Part[Length(Part)] in ['.', ' ']) do
        SetLength(Part, Length(Part) - 1);
      if Part = '' then
        Part := '_';
      Base := UpperCase(Part);
      if Pos('.', Base) > 0 then
        SetLength(Base, Pos('.', Base) - 1);
      Base := TrimRight(Base);
      if (Base = 'CON') or (Base = 'PRN') or (Base = 'AUX') or (Base = 'NUL') or (Base = 'CONIN$') or
        (Base = 'CONOUT$') or ((Length(Base) = 4) and (Base[4] in ['0'..'9']) and
        ((Pos('COM', Base) = 1) or (Pos('LPT', Base) = 1))) then
        Part := '_' + Part;
      {$endif}
      if Result <> '' then
        Result := Result + '/';
      Result := Result + Part;
    end;
  finally
    Parts.Free;
  end;
end;

{ Makes the folders of a path below Folder. A link among them could lead elsewhere, so it is an error. }
procedure TArchiveExtractor.NeedFolder(const Path: string);
var
  Full: string;
  I: Integer;
begin
  if (Path = '') or (FGood.IndexOf(Path) >= 0) then Exit;
  I := Length(Path);
  while (I > 0) and (Path[I] <> '/') do
    Dec(I);
  NeedFolder(System.Copy(Path, 1, I - 1));
  Full := FFolder + LocalPath(Path);
  case KindOf(Full) of
    pkFolder: ;
    pkNothing:
      if not CreateDir(OsName(Full)) then
        raise EArchive.CreateFmt('The folder %s cannot be made.', [Full]);
    pkLink: raise EArchive.CreateFmt('%s is a link. Nothing is extracted through links.', [Full]);
  else
    raise EArchive.CreateFmt('%s is a file, and the archive has a folder with this name.', [Full]);
  end;
  FGood.Add(Path);
end;

{ Decides about a file that is there already. False leaves the entry out. }
function TArchiveExtractor.Place(var Path: string): Boolean;
var
  Kind: TPathKind;
  Before, After: string;
  I: Integer;
begin
  Result := True;
  Kind := KindOf(FFolder + LocalPath(Path));
  if Kind = pkNothing then Exit;
  case FOverwrite of
    aoSkip: Exit(False);
    aoError: raise EArchive.CreateFmt('%s is there already.', [FFolder + LocalPath(Path)]);
    aoReplace:
      if Kind = pkFolder then
        raise EArchive.CreateFmt('%s is a folder, and the archive has a file with this name.',
          [FFolder + LocalPath(Path)]);
    aoRename:
      begin
        { "x.txt" becomes "x (2).txt" }
        After := ExtractFileExt(Path);
        if After = ExtractFileName(Path) then
          After := '';
        Before := System.Copy(Path, 1, Length(Path) - Length(After));
        I := 2;
        while KindOf(FFolder + LocalPath(Format('%s (%d)%s', [Before, I, After]))) <> pkNothing do
          Inc(I);
        Path := Format('%s (%d)%s', [Before, I, After]);
      end;
  end;
end;

{ The data of the present entry }
procedure TArchiveExtractor.SaveFile(Reader: TArchiveReader; const Path: string);
var
  Work, Full: string;
  Target: TFileStream;
  Id: TGUID;
  {$ifdef UNIX}
  Info: TStat;
  {$endif}
begin
  Full := FFolder + LocalPath(Path);
  CreateGUID(Id);
  { Under another name until all is there, so a damaged archive destroys no file, and no link is followed }
  Work := ExtractFilePath(Full) + '.arti-' + System.Copy(StringReplace(GUIDToString(Id), '-', '', [rfReplaceAll]), 2,
    16) + '.part';
  try
    Target := TFileStream.Create(OsName(Work), fmCreate);
    try
      Copy(Reader, Target);
    finally
      Target.Free;
    end;
    {$ifdef UNIX}
    { Programs stay programs, for those who can read the file here }
    if (Reader.Item.Mode and &111 <> 0) and (fpStat(OsName(Work), Info) = 0) then
      fpChmod(OsName(Work), Info.st_mode and &777 or (Info.st_mode and &444) shr 2);
    {$endif}
    if Reader.Item.Modified <> 0 then
      SetTime(Work, Reader.Item.Modified);
    {$ifdef MSWINDOWS}
    if (KindOf(Full) <> pkNothing) and not SysUtils.DeleteFile(OsName(Full)) then
      raise EArchive.CreateFmt('%s cannot be replaced.', [Full]);
    {$endif}
    if not RenameFile(OsName(Work), OsName(Full)) then
      raise EArchive.CreateFmt('%s cannot be written.', [Full]);
  except
    SysUtils.DeleteFile(OsName(Work));
    raise;
  end;
end;

{ They come last, so that nothing is written through them. }
procedure TArchiveExtractor.SaveLinks;
{$ifdef UNIX}
var
  I, Depth, J: Integer;
  Path, Target, Rest, Part: string;
  Good, Leading: Boolean;
begin
  I := 0;
  while I < FLinks.Count do
  begin
    Path := FLinks[I];
    Target := FLinks[I + 1];
    Inc(I, 2);
    { It may only climb at its beginning, and not above the folder. }
    Depth := 0;
    for J := 1 to Length(Path) do
      if Path[J] = '/' then
        Inc(Depth);
    Good := (Target <> '') and (Target[1] <> '/');
    Leading := True;
    Rest := Target + '/';
    while Good and (Rest <> '') do
    begin
      Part := System.Copy(Rest, 1, Pos('/', Rest) - 1);
      Delete(Rest, 1, Length(Part) + 1);
      if Part = '..' then
      begin
        Dec(Depth);
        Good := Leading and (Depth >= 0);
      end
      else if (Part <> '') and (Part <> '.') then
        Leading := False;
    end;
    if not Good then
      FWarnings.Add(Format('%s: the link leads out of the folder, to %s', [Path, Target]))
    else if Place(Path) then
    begin
      if KindOf(FFolder + Path) <> pkNothing then
        SysUtils.DeleteFile(OsName(FFolder + Path));
      if fpSymlink(PAnsiChar(Target), PAnsiChar(FFolder + Path)) <> 0 then
        raise EArchive.CreateFmt('The link %s cannot be made.', [FFolder + Path]);
    end;
  end;
end;
{$else}
var
  I: Integer;
begin
  I := 0;
  while I < FLinks.Count do
  begin
    FWarnings.Add(Format('%s: a link to %s, which is not made on Windows', [FLinks[I], FLinks[I + 1]]));
    Inc(I, 2);
  end;
end;
{$endif}

{ Names nil is everything }
function TArchiveExtractor.Run(Names: TStrings): Integer;
var
  Reader: TArchiveReader;
  Item: TArchiveItem;
  Path, Full, Given: string;
  Wanted: Boolean;
  Found: array of Boolean;
  I, Old: Integer;
  Copied: TFileStream;

  function IsWanted: Boolean;
  var
    J: Integer;
    Name: string;
  begin
    if Names = nil then Exit(True);
    Result := False;
    for J := 0 to Names.Count - 1 do
    begin
      Name := Names[J];
      while (Name <> '') and (Name[Length(Name)] = '/') do
        SetLength(Name, Length(Name) - 1);
      if (Item.Name = Name) or (Pos(Name + '/', Item.Name) = 1) then
      begin
        Found[J] := True;
        Result := True;
      end;
    end;
  end;

begin
  Result := 0;
  if FFolder = '' then
    raise EArchive.Create('Folder is empty.');
  FWarnings.Clear;
  FNames.Clear;
  FPaths.Clear;
  FLinks.Clear;
  FFolders.Clear;
  FGood.Clear;
  if Names <> nil then
    SetLength(Found, Names.Count);
  Given := FFolder;
  Reader := NewReader;
  try
    FFolder := IncludeTrailingPathDelimiter(FFolder);
    while Reader.Next do
    begin
      Item := Reader.Item;
      Progress(Reader);
      Wanted := IsWanted;
      if not Wanted then Continue;
      Path := PathOf(Item.Name);
      { "./" }
      if Path = '' then Continue;
      Full := FFolder + LocalPath(Path);
      if Assigned(FOnItem) then
      begin
        FOnItem(Self, Item, Full, Wanted);
        if not Wanted then Continue;
        if Pos(FFolder, Full) <> 1 then
          raise EArchive.CreateFmt('%s is not in the folder %s.', [Full, FFolder]);
        Path := PathOf(StringReplace(System.Copy(Full, Length(FFolder) + 1, MaxInt), PathDelim, '/', [rfReplaceAll]));
      end;
      if FGood.Count = 0 then
        if not ForceDirectories(OsName(ExcludeTrailingPathDelimiter(FFolder))) then
          raise EArchive.CreateFmt('The folder %s cannot be made.', [FFolder]);
      if Item.Kind = akDirectory then
      begin
        NeedFolder(Path);
        if Item.Modified <> 0 then
          FFolders.AddObject(FFolder + LocalPath(Path), TObject(PtrInt(DateTimeToUnix(Item.Modified, False))));
        Inc(Result);
        Continue;
      end;
      I := LastDelimiter('/', Path);
      NeedFolder(System.Copy(Path, 1, I - 1));
      case Item.Kind of
        akSymLink:
          begin
            FLinks.Add(Path);
            FLinks.Add(Item.LinkTarget);
            Inc(Result);
          end;
        akOther: FWarnings.Add(Item.Name + ': neither a file nor a folder nor a link');
        akFile, akHardLink:
          begin
            if not Place(Path) then Continue;
            Old := -1;
            if (Item.Kind = akHardLink) and (Item.Size <= 0) then
            begin
              Old := FNames.IndexOf(Item.LinkTarget);
              if Old < 0 then
              begin
                FWarnings.Add(Format('%s: another name of %s, which was not extracted', [Item.Name, Item.LinkTarget]));
                Continue;
              end;
            end;
            if Old >= 0 then
            begin
              { A copy, which is the same for the one who reads it. The other file is one of ours. }
              if FPaths[Old] <> Path then
              begin
                Full := FFolder + LocalPath(Path);
                if KindOf(Full) <> pkNothing then
                  SysUtils.DeleteFile(OsName(Full));
                Copied := TFileStream.Create(OsName(FFolder + LocalPath(FPaths[Old])), fmOpenRead or fmShareDenyWrite);
                try
                  Inc(FWritten, Copied.Size);
                  if (FMaxTotalSize > 0) and (FWritten > FMaxTotalSize) then
                    raise EArchive.CreateFmt('The files in %s are larger than the %d bytes that are allowed.',
                      [FFileName, FMaxTotalSize]);
                  with TFileStream.Create(OsName(Full), fmCreate) do
                  try
                    CopyFrom(Copied, 0);
                  finally
                    Free;
                  end;
                finally
                  Copied.Free;
                end;
                if Item.Modified <> 0 then
                  SetTime(Full, Item.Modified);
              end;
            end
            else
              SaveFile(Reader, Path);
            FNames.Add(Item.Name);
            FPaths.Add(Path);
            Inc(Result);
          end;
      end;
    end;
    if Names <> nil then
      for I := 0 to High(Found) do
        if not Found[I] then
          raise EArchive.CreateFmt('There is no %s in %s.', [Names[I], FFileName]);
    SaveLinks;
    { Writing into a folder changes its time. }
    for I := FFolders.Count - 1 downto 0 do
      SetTime(FFolders[I], UnixToDateTime(PtrInt(FFolders.Objects[I]), False));
    Progress(Reader, True);
  finally
    FFolder := Given;
    Reader.Free;
  end;
end;

function TArchiveExtractor.ExtractAll: Integer;
begin
  Result := Run(nil);
end;

function TArchiveExtractor.Extract(const Names: array of string): Integer;
var
  List: TStringList;
  Name: string;
begin
  List := TStringList.Create;
  try
    for Name in Names do
      List.Add(Name);
    Result := Run(List);
  finally
    List.Free;
  end;
end;

procedure TArchiveExtractor.ExtractTo(const Name: string; Stream: TStream);
var
  Reader: TArchiveReader;
begin
  Reader := NewReader;
  try
    while Reader.Next do
      if Reader.Item.Name = Name then
      begin
        if Reader.Item.Kind <> akFile then
          raise EArchive.CreateFmt('%s in %s is no file.', [Name, FFileName]);
        Copy(Reader, Stream);
        Exit;
      end;
    raise EArchive.CreateFmt('There is no %s in %s.', [Name, FFileName]);
  finally
    Reader.Free;
  end;
end;

procedure TArchiveExtractor.Test;
var
  Reader: TArchiveReader;
begin
  Reader := NewReader;
  try
    while Reader.Next do
      if Reader.Item.Kind = akFile then
        Copy(Reader, nil);
    Progress(Reader, True);
  finally
    Reader.Free;
  end;
end;

{ TArchiveMaker }

constructor TArchiveMaker.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FLevel := -1;
  FFiles := TStringList.Create;
  FSources := TStringList.Create;
  FTargets := TStringList.Create;
end;

destructor TArchiveMaker.Destroy;
begin
  FFiles.Free;
  FSources.Free;
  FTargets.Free;
  inherited Destroy;
end;

function TArchiveMaker.GetFiles: TStrings;
begin
  Result := FFiles;
end;

procedure TArchiveMaker.SetFiles(Value: TStrings);
begin
  FFiles.Assign(Value);
end;

procedure TArchiveMaker.SetLevel(Value: Integer);
begin
  if (Value < -1) or (Value > 9) then
    raise EArchive.Create('Level is from 0 to 9, or -1 for the usual one.');
  FLevel := Value;
end;

procedure TArchiveMaker.Add(const Path, Name: string);
begin
  FSources.Add(Path);
  FTargets.Add(Name);
end;

procedure TArchiveMaker.Clear;
begin
  FFiles.Clear;
  FSources.Clear;
  FTargets.Clear;
end;

procedure TArchiveMaker.Progress(const Name: string);
var
  Cancel: Boolean;
begin
  if not Assigned(FOnProgress) then Exit;
  Cancel := False;
  { A file can have grown since it was counted. }
  if FDone > FTotal then
    FTotal := FDone;
  FOnProgress(Self, Name, FDone, FTotal, Cancel);
  if Cancel then
    raise EArchiveCancelled.Create('Making the archive was cancelled.');
end;

{$ifdef MSWINDOWS}
procedure ReadFolder(const Path: string; Names: TStrings);
var
  Data: TWin32FindDataW;
  Handle: THandle;
begin
  Handle := FindFirstFileW(PWideChar(UTF8Decode(Path + '\*')), Data);
  if Handle = INVALID_HANDLE_VALUE then
    raise EArchive.CreateFmt('The folder %s cannot be read.', [Path]);
  repeat
    Names.Add(Plain(UTF8Encode(UnicodeString(PWideChar(@Data.cFileName[0])))));
  until not FindNextFileW(Handle, Data);
  Windows.FindClose(Handle);
end;
{$else}
procedure ReadFolder(const Path: string; Names: TStrings);
var
  Dir: pDir;
  Entry: pDirent;
begin
  Dir := fpOpenDir(OsName(Path));
  if Dir = nil then
    raise EArchive.CreateFmt('The folder %s cannot be read.', [Path]);
  repeat
    Entry := fpReadDir(Dir^);
    if Entry <> nil then
      Names.Add(string(PAnsiChar(@Entry^.d_name[0])));
  until Entry = nil;
  fpCloseDir(Dir^);
end;
{$endif}

{ Adds a path with everything below it to FSources and FTargets, and counts the bytes }
procedure TArchiveMaker.Collect(const Path, Name: string);
var
  Names: TStringList;
  Item: string;
  Info: TFileStream;
begin
  case KindOf(Path) of
    pkNothing: raise EArchive.CreateFmt('There is no %s.', [Path]);
    pkFile:
      begin
        if Name = '' then
          raise EArchive.CreateFmt('The file %s needs a name in the archive.', [Path]);
        Info := TFileStream.Create(OsName(Path), fmOpenRead or fmShareDenyNone);
        try
          Inc(FTotal, Info.Size);
        finally
          Info.Free;
        end;
        Add(Path, Name);
      end;
    pkFolder:
      begin
        if Name <> '' then
          Add(Path, Name);
        Names := TStringList.Create;
        try
          Names.UseLocale := False;
          Names.CaseSensitive := True;
          ReadFolder(Path, Names);
          { The same order on every system }
          Names.Sort;
          for Item in Names do
            if (Item <> '.') and (Item <> '..') then
              if Name = '' then
                Collect(IncludeTrailingPathDelimiter(Path) + Item, Item)
              else
                Collect(IncludeTrailingPathDelimiter(Path) + Item, Name + '/' + Item);
        finally
          Names.Free;
        end;
      end;
    pkLink: Add(Path, Name);
    { Sockets and devices have no content that could be stored. }
    pkOther: ;
  end;
end;

procedure TArchiveMaker.Store(Writer: TArchiveWriter; const Path, Name: string);
var
  Source: TFileStream;
  Data: array of Byte;
  Left: Int64;
  Count, Mode: Integer;
  Modified: TDateTime;
  {$ifdef UNIX}
  Info: TStat;
  {$else}
  Attributes: TWin32FileAttributeData;
  {$endif}
begin
  Progress(Name);
  {$ifdef UNIX}
  if fpLStat(OsName(Path), Info) <> 0 then
    raise EArchive.CreateFmt('There is no %s any more.', [Path]);
  Modified := UnixToDateTime(Info.st_mtime, False);
  Mode := Info.st_mode and &777;
  {$else}
  if not GetFileAttributesExW(PWideChar(UTF8Decode(Path)), GetFileExInfoStandard, @Attributes) then
    raise EArchive.CreateFmt('There is no %s any more.', [Path]);
  Modified := UnixToDateTime((Int64(Attributes.ftLastWriteTime.dwHighDateTime) shl 32 or
    Attributes.ftLastWriteTime.dwLowDateTime) div 10000000 - 11644473600, False);
  Mode := &644;
  {$endif}
  case KindOf(Path) of
    pkFolder: Writer.AddFolder(Name, Modified, Mode {$ifdef MSWINDOWS}or &111{$endif});
    pkLink:
      {$ifdef UNIX}
      Writer.AddSymLink(Name, string(fpReadLink(OsName(Path))), Modified);
      {$else}
      raise EArchive.CreateFmt('%s is a link. On Windows links cannot be put into archives.', [Path]);
      {$endif}
    pkFile:
      begin
        Source := TFileStream.Create(OsName(Path), fmOpenRead or fmShareDenyWrite);
        try
          Left := Source.Size;
          Writer.BeginFile(Name, Left, Modified, Mode);
          SetLength(Data, 256 * 1024);
          while Left > 0 do
          begin
            Count := Length(Data);
            if Count > Left then
              Count := Left;
            Count := Source.Read(Data[0], Count);
            if Count <= 0 then
              raise EArchive.CreateFmt('%s became shorter while it was read.', [Path]);
            Writer.Write(Data[0], Count);
            Dec(Left, Count);
            Inc(FDone, Count);
            Progress(Name);
          end;
          Writer.EndFile;
        finally
          Source.Free;
        end;
      end;
  end;
end;

function TArchiveMaker.Make: Integer;
var
  Writer: TArchiveWriter;
  Sources, Targets: TStringList;
  I, Given: Integer;
  Archive: string;
begin
  if FFileName = '' then
    raise EArchive.Create('FileName is empty.');
  Result := 0;
  FDone := 0;
  FTotal := 0;
  Archive := ExpandFileName(FFileName);
  Given := FSources.Count;
  Sources := TStringList.Create;
  Targets := TStringList.Create;
  Writer := nil;
  try
    Sources.Assign(FSources);
    Targets.Assign(FTargets);
    FSources.Clear;
    FTargets.Clear;
    try
      for I := 0 to FFiles.Count - 1 do
        if FFiles[I] <> '' then
          Collect(ExcludeTrailingPathDelimiter(FFiles[I]), ExtractFileName(ExcludeTrailingPathDelimiter(FFiles[I])));
      for I := 0 to Given - 1 do
        Collect(ExcludeTrailingPathDelimiter(Sources[I]), Targets[I]);
      Writer := TArchiveWriter.Create(FFileName, FFormat);
      Writer.Level := FLevel;
      Writer.Password := FPassword;
      Writer.Encryption := FEncryption;
      for I := 0 to FSources.Count - 1 do
        { The folder can contain the archive of the last time. }
        if ExpandFileName(FSources[I]) <> Archive then
        begin
          Store(Writer, FSources[I], FTargets[I]);
          Inc(Result);
        end;
      if Result = 0 then
        raise EArchive.Create('There are no files for the archive.');
      Writer.Finish;
    finally
      FSources.Assign(Sources);
      FTargets.Assign(Targets);
    end;
  finally
    Writer.Free;
    Sources.Free;
    Targets.Free;
  end;
end;

end.
