{ Tests the units with the files of tests/archives, whose directory it is given together with one to work in. It needs
  only Free Pascal and the library, which ARTI_ARCHIVE names. }
program ArchiveTests;

{$mode delphi}{$H+}
{$ifdef MSWINDOWS}{$APPTYPE CONSOLE}{$endif}

uses
  {$ifdef UNIX}cthreads, BaseUnix,{$endif}
  SysUtils, Classes, DateUtils, ArtiArchive.Lib, ArtiArchive.Files, ArtiArchive.Components;

const
  { "Hangul", "folder", "report", "password" in UTF-8, whatever the compiler takes this file for }
  Hangul = #$ED#$95#$9C#$EA#$B8#$80;
  FolderWord = #$ED#$8F#$B4#$EB#$8D#$94;
  Report = #$EB#$B3#$B4#$EA#$B3#$A0#$EC#$84#$9C;
  Secret = #$EB#$B9#$84#$EB#$B0#$80;
  { Hangul as a Mac takes it apart }
  Apart = #$E1#$84#$92#$E1#$85#$A1#$E1#$86#$AB#$E1#$84#$80#$E1#$85#$B3#$E1#$86#$AF;

type
  TEvents = class
    Asked, Calls: Integer;
    Last: Int64;
    Answers: TStringList;
    Sorted, Stop: Boolean;
    procedure Password(Sender: TObject; const Name: string; Attempt: Integer; var Password: string);
    procedure Progress(Sender: TObject; const Name: string; Done, Total: Int64; var Cancel: Boolean);
    procedure Item(Sender: TObject; const Item: TArchiveItem; var FileName: string; var Extract: Boolean);
  end;

var
  Failures: Integer = 0;
  Dir, Work, Source: string;
  Events: TEvents;

procedure TEvents.Password(Sender: TObject; const Name: string; Attempt: Integer; var Password: string);
begin
  Inc(Asked);
  if Attempt <= Answers.Count then
    Password := Answers[Attempt - 1];
end;

procedure TEvents.Progress(Sender: TObject; const Name: string; Done, Total: Int64; var Cancel: Boolean);
begin
  Inc(Calls);
  Sorted := Sorted and (Done >= Last) and (Done <= Total);
  Last := Done;
  Cancel := Stop;
end;

procedure TEvents.Item(Sender: TObject; const Item: TArchiveItem; var FileName: string; var Extract: Boolean);
begin
  Extract := Item.Name <> 'empty';
  FileName := StringReplace(FileName, 'file1', 'other', []);
end;

procedure Check(const Name: string; Good: Boolean; const Found: string = '');
begin
  if Good then
    WriteLn('ok   ', Name)
  else
  begin
    WriteLn('FAIL ', Name, ' ', Found);
    Inc(Failures);
  end;
end;

procedure CheckText(const Name, Wanted, Found: string);
begin
  Check(Name, Wanted = Found, '"' + Found + '" instead of "' + Wanted + '"');
end;

procedure CheckNumber(const Name: string; Wanted, Found: Int64);
begin
  Check(Name, Wanted = Found, Format('%d instead of %d', [Found, Wanted]));
end;

function ReadText(const FileName: string): string;
begin
  if not FileExists(OsName(FileName)) then Exit('(no file)');
  with TFileStream.Create(OsName(FileName), fmOpenRead) do
  try
    SetLength(Result, Size);
    if Size > 0 then
      ReadBuffer(Result[1], Size);
  finally
    Free;
  end;
end;

procedure WriteText(const FileName, Text: string);
begin
  ForceDirectories(OsName(ExtractFileDir(FileName)));
  with TFileStream.Create(OsName(FileName), fmCreate) do
  try
    if Text <> '' then
      WriteBuffer(Text[1], Length(Text));
  finally
    Free;
  end;
end;

{ Runs one method that has to fail }
type
  TMethodCall = procedure of object;
  TCount = function: Integer of object;

procedure CheckError(const Name: string; Kind: ExceptClass; const Part: string; Call: TMethodCall);
begin
  try
    Call;
    Check(Name, False, 'no error');
  except
    on E: Exception do
      Check(Name, (E is Kind) and ((Part = '') or (Pos(Part, E.Message) > 0)), E.ClassName + ': ' + E.Message);
  end;
end;

type
  { Methods without parameters, for CheckError }
  TExtractor = class(TArchiveExtractor)
    procedure All;
    procedure Missing;
  end;
  TMaker = class(TArchiveMaker)
    procedure Go;
  end;

procedure TExtractor.All;
begin
  ExtractAll;
end;

procedure TExtractor.Missing;
begin
  Extract(['no such file']);
end;

procedure TMaker.Go;
begin
  Make;
end;

function NewExtractor(const Name, Folder: string): TExtractor;
begin
  Result := TExtractor.Create(nil);
  Result.FileName := Name;
  Result.Folder := Work + Folder;
end;

procedure TestReading;
var
  List: TArchiveList;
  Extractor: TExtractor;
  Text: TStringStream;
  Names: TStringList;
begin
  List := TArchiveList.Create(nil);
  Names := TStringList.Create;
  List.FileName := Dir + 'cp949.zip';
  CheckNumber('old Korean names', 2, List.Count);
  CheckText('a name in 949', Hangul + ' ' + FolderWord + '/' + Report + '.txt', List[0].Name);
  { This letter is only in 949, and not in EUC-KR. }
  CheckText('a name only in 949', #$EB#$B7#$81'.txt', List[1].Name);
  CheckText('time', '2026-01-02 03:04:06', FormatDateTime('yyyy-mm-dd hh:nn:ss', List[0].Modified));
  CheckNumber('size', 6, List[0].Size);
  Check('ZIP', Pos('ZIP', List.FormatName) = 1, List.FormatName);
  List.FileName := Dir + 'mac.zip';
  CheckText('a name of the Finder', Hangul + '.txt', List[0].Name);

  List.FileName := Dir + 'five.rar';
  CheckNumber('RAR 5', 4, List.Count);
  CheckNumber('size in RAR 5', 4096, List[3].Size);
  Check('RAR5', Pos('RAR5', List.FormatName) = 1, List.FormatName);
  CheckNumber('all sizes', 16384, List.TotalSize);
  { Any of the volumes stands for all. }
  List.FileName := Dir + 'five.part03.rar';
  CheckNumber('volumes of RAR 5', 9, List.Count);
  List.FileName := Dir + 'volumes.part2.rar';
  CheckNumber('volumes of RAR 4', 1, List.Count);
  CheckNumber('size across volumes', 20111, List[0].Size);
  List.FileName := Dir + 'one.cab';
  List.GetNames(Names);
  CheckText('CAB', 'empty,dir1/file1,dir2/file2', Names.CommaText);
  List.FileName := Dir + 'header2.lzh';
  List.GetNames(Names);
  CheckText('LHA', 'dir/,dir2/,dir2/symlink1,dir2/symlink2,file1,file2', Names.CommaText);
  CheckText('link', '../file1', List[2].LinkTarget);
  List.FileName := Dir + 'split.7z.001';
  CheckNumber('split 7z', 3, List.Count);
  CheckNumber('IndexOf', -1, List.IndexOf('nothing'));

  Extractor := NewExtractor(Dir + 'five.part01.rar', 'five');
  CheckNumber('extract RAR 5', 9, Extractor.ExtractAll);
  CheckNumber('a file across volumes', 90808, Length(ReadText(Work + 'five/elf-Linux-ARMv7-ls')));
  Extractor.FileName := Dir + 'volumes.part1.rar';
  Extractor.Test;
  Extractor.FileName := Dir + 'header2.lzh';
  Extractor.Test;
  Extractor.FileName := Dir + 'split.7z.002';
  Extractor.Test;
  Text := TStringStream.Create('');
  Extractor.ExtractTo('src/numbers.txt', Text);
  Check('split 7z has the text', Pos('1'#10'2'#10'3'#10, Text.DataString) = 1);
  Text.Free;
  Extractor.FileName := Dir + 'one.cab';
  Extractor.Folder := Work + 'cab';
  Extractor.OnItem := Events.Item;
  CheckNumber('OnItem leaves out', 2, Extractor.ExtractAll);
  Check('OnItem renames', FileExists(Work + 'cab/dir1/other') and not FileExists(Work + 'cab/empty'));
  Extractor.OnItem := nil;
  CheckNumber('a folder', 1, Extractor.Extract(['dir2/']));
  CheckError('a missing name', EArchive, 'no such file', Extractor.Missing);

  Extractor.FileName := Dir + 'locked.7z';
  Extractor.Password := Secret;
  CheckError('encrypted 7z', EArchive, 'only be read in ZIP', Extractor.All);
  Extractor.FileName := Dir + 'locked.rar';
  CheckError('encrypted RAR', EArchive, 'only be read in ZIP', Extractor.All);
  Extractor.FileName := ParamStr(0);
  CheckError('no archive', EArchive, 'no archive', Extractor.All);
  Extractor.FileName := Work + 'nothing.zip';
  CheckError('no file', EArchive, 'no file', Extractor.All);
  Extractor.Free;
  Names.Free;
  List.Free;
end;

procedure TestSafety;
var
  Extractor: TExtractor;
begin
  Extractor := NewExtractor(Dir + 'dotdot.zip', 'safe/in');
  CheckError('..', EArchive, 'leads out', Extractor.All);
  Check('nothing outside', not FileExists(Work + 'safe/outside.txt'));
  Extractor.FileName := Dir + 'root.zip';
  Extractor.ExtractAll;
  CheckText('a name from the root', 'good', ReadText(Work + 'safe/in/etc/inside.txt'));
  Extractor.FileName := Dir + 'links.tar';
  Extractor.Folder := Work + 'links';
  Extractor.ExtractAll;
  CheckText('hard link', 'first', ReadText(Work + 'links/dir/hard.txt'));
  {$ifdef UNIX}
  CheckText('link', 'a.txt', fpReadLink(Work + 'links/dir/good'));
  CheckText('link that climbs', 'first', ReadText(Work + 'links/dir/up'));
  CheckNumber('left out', 4, Extractor.Warnings.Count);
  {$else}
  CheckNumber('left out', 6, Extractor.Warnings.Count);
  {$endif}
  Check('no link outside', not FileExists(Work + 'links/abs') and (FileGetAttr(Work + 'links/dir/bad') = -1) and
    (FileGetAttr(Work + 'links/dir/hidden') = -1));
  Extractor.FileName := Dir + 'through.tar';
  Extractor.Folder := Work + 'through';
  Extractor.ExtractAll;
  CheckText('not through a link', 'bad', ReadText(Work + 'through/way/arti-outside.txt'));
  Check('nothing in /tmp', not FileExists('/tmp/arti-outside.txt'));
  {$ifdef UNIX}
  { A link that was there before }
  ForceDirectories(Work + 'before');
  ForceDirectories(Work + 'elsewhere');
  fpSymlink(PAnsiChar(Work + 'elsewhere'), PAnsiChar(Work + 'before/way'));
  Extractor.Folder := Work + 'before';
  CheckError('through an older link', EArchive, 'is a link', Extractor.All);
  Check('nothing behind it', not FileExists(Work + 'elsewhere/arti-outside.txt'));
  { The folder itself may be one. }
  fpSymlink(PAnsiChar(Work + 'elsewhere'), PAnsiChar(Work + 'door'));
  Extractor.Folder := Work + 'door';
  Extractor.ExtractAll;
  Check('into a link', FileExists(Work + 'elsewhere/way/arti-outside.txt'));
  {$endif}
  Extractor.FileName := Dir + 'five.rar';
  Extractor.Folder := Work + 'limit';
  Extractor.MaxTotalSize := 10000;
  CheckError('too large', EArchive, 'allowed', Extractor.All);
  Extractor.Free;
end;

procedure MakeSource;
var
  I: Integer;
  Text: string;
begin
  Source := Work + 'source' + PathDelim;
  Text := '';
  for I := 1 to 100000 do
    Text := Text + IntToStr(I) + #10;
  WriteText(Source + 'numbers.txt', Text);
  WriteText(Source + FolderWord + PathDelim + Hangul + '.txt', 'inside');
  WriteText(Source + 'empty.txt', '');
  WriteText(Source + 'tool.sh', '#!/bin/sh'#10);
  ForceDirectories(Source + 'hollow');
  {$ifdef UNIX}
  fpChmod(Source + 'tool.sh', &755);
  fpSymlink('numbers.txt', PAnsiChar(Source + 'link'));
  {$endif}
end;

procedure TestRound(const Name: string; const Password: string = ''; Encryption: TArchiveEncryption = aeAES256;
  Level: Integer = -1);
var
  Maker: TMaker;
  List: TArchiveList;
  Extractor: TExtractor;
  Label1, Target: string;
  Wanted: Integer;
begin
  Label1 := Name + ' ';
  Wanted := {$ifdef UNIX}8{$else}7{$endif};
  Maker := TMaker.Create(nil);
  Maker.FileName := Work + Name;
  Maker.Files.Add(Source);
  Maker.Password := Password;
  Maker.Encryption := Encryption;
  Maker.Level := Level;
  Events.Last := 0;
  Events.Sorted := True;
  Events.Calls := 0;
  Maker.OnProgress := Events.Progress;
  CheckNumber(Label1 + 'made', Wanted, Maker.Make);
  Check(Label1 + 'progress', Events.Sorted and (Events.Calls > 5) and (Events.Last > 500000));
  Maker.Free;

  List := TArchiveList.Create(nil);
  List.FileName := Work + Name;
  CheckNumber(Label1 + 'listed', Wanted, List.Count);
  Check(Label1 + 'encrypted', List.Encrypted = (Password <> ''));
  Check(Label1 + 'Korean name', List.IndexOf('source/' + FolderWord + '/' + Hangul + '.txt') >= 0);
  CheckNumber(Label1 + 'size', Length(ReadText(Source + 'numbers.txt')), List[List.IndexOf('source/numbers.txt')].Size);
  List.Free;

  Target := 'out-' + Name + PathDelim;
  Extractor := NewExtractor(Work + Name, Target);
  Extractor.Password := Password;
  Events.Last := 0;
  Events.Sorted := True;
  Extractor.OnProgress := Events.Progress;
  CheckNumber(Label1 + 'extracted', Wanted, Extractor.ExtractAll);
  Check(Label1 + 'progress of extracting', Events.Sorted and
    (Events.Last = Length(ReadText(Work + Name))));
  Check(Label1 + 'content', ReadText(Work + Target + 'source/numbers.txt') = ReadText(Source + 'numbers.txt'));
  CheckText(Label1 + 'Korean file', 'inside', ReadText(Work + Target + 'source/' + FolderWord + '/' + Hangul + '.txt'));
  CheckText(Label1 + 'empty file', '', ReadText(Work + Target + 'source/empty.txt'));
  Check(Label1 + 'empty folder', DirectoryExists(Work + Target + 'source/hollow'));
  Check(Label1 + 'time', Abs(FileAge(Work + Target + 'source/numbers.txt') - FileAge(Source + 'numbers.txt')) <= 2);
  {$ifdef UNIX}
  Check(Label1 + 'program', fpAccess(Work + Target + 'source/tool.sh', X_OK) = 0);
  Check(Label1 + 'no program', fpAccess(Work + Target + 'source/numbers.txt', X_OK) <> 0);
  CheckText(Label1 + 'link', 'numbers.txt', fpReadLink(Work + Target + 'source/link'));
  {$endif}
  Extractor.Free;
end;

procedure TestPasswords;
var
  Extractor: TExtractor;
  Maker: TMaker;
begin
  Extractor := NewExtractor(Work + 'aes.zip', 'password');
  CheckError('without a password', EArchivePassword, 'needed', Extractor.All);
  Extractor.Password := 'wrong';
  CheckError('a wrong password', EArchivePassword, 'wrong', Extractor.All);
  Extractor.FileName := Work + 'old.zip';
  CheckError('a wrong password for the old encryption', EArchivePassword, 'wrong', Extractor.All);
  Extractor.FileName := Work + 'aes.zip';
  Events.Answers.CommaText := 'one,two,' + Secret;
  Events.Asked := 0;
  Extractor.OnPassword := Events.Password;
  Extractor.ExtractAll;
  CheckNumber('OnPassword', 3, Events.Asked);
  Extractor.Password := '';
  Events.Asked := 0;
  Extractor.Test;
  CheckNumber('OnPassword without Password', 3, Events.Asked);
  Events.Answers.Clear;
  CheckError('OnPassword gives up', EArchivePassword, '', Extractor.All);
  Extractor.Free;
  Maker := TMaker.Create(nil);
  Maker.FileName := Work + 'no.7z';
  Maker.Files.Add(Source);
  Maker.Password := 'x';
  CheckError('a password for 7z', EArchive, 'Only ZIP', Maker.Go);
  Check('no file after an error', not FileExists(Work + 'no.7z'));
  Maker.Free;
end;

procedure TestOverwriting;
var
  Extractor: TExtractor;
begin
  Extractor := NewExtractor(Dir + 'root.zip', 'over');
  Extractor.ExtractAll;
  WriteText(Work + 'over/etc/inside.txt', 'mine');
  Extractor.Overwrite := aoSkip;
  CheckNumber('skip', 0, Extractor.ExtractAll);
  CheckText('skipped', 'mine', ReadText(Work + 'over/etc/inside.txt'));
  Extractor.Overwrite := aoError;
  CheckError('aoError', EArchive, 'there already', Extractor.All);
  Extractor.Overwrite := aoRename;
  Extractor.ExtractAll;
  CheckText('rename', 'good', ReadText(Work + 'over/etc/inside (2).txt'));
  Extractor.Overwrite := aoReplace;
  Extractor.ExtractAll;
  CheckText('replace', 'good', ReadText(Work + 'over/etc/inside.txt'));
  Extractor.Free;
end;

procedure TestErrors;
var
  Text: string;
  Extractor: TExtractor;
  Maker: TMaker;
  Found: TSearchRec;
  Parts: Integer;
begin
  { One byte in the middle of the data }
  Text := ReadText(Work + 'plain.zip');
  Text[Length(Text) div 2] := Char(Ord(Text[Length(Text) div 2]) xor $55);
  WriteText(Work + 'damaged.zip', Text);
  WriteText(Work + 'damaged/source/numbers.txt', 'mine');
  Extractor := NewExtractor(Work + 'damaged.zip', 'damaged');
  CheckError('damaged', EArchive, '', Extractor.All);
  CheckText('the older file stays', 'mine', ReadText(Work + 'damaged/source/numbers.txt'));
  Extractor.FileName := Work + 'plain.zip';
  Extractor.OnProgress := Events.Progress;
  Events.Stop := True;
  CheckError('cancel', EArchiveCancelled, '', Extractor.All);
  Extractor.Free;
  Maker := TMaker.Create(nil);
  Maker.FileName := Work + 'plain.zip';
  CheckError('no files', EArchive, 'no files', Maker.Go);
  Maker.Files.Add(Source);
  Maker.OnProgress := Events.Progress;
  CheckError('cancel making', EArchiveCancelled, '', Maker.Go);
  Events.Stop := False;
  Check('the older archive stays', Length(ReadText(Work + 'plain.zip')) = Length(Text));
  Maker.FileName := Work + 'x.rar';
  CheckError('cannot write RAR', EArchive, 'can be written', Maker.Go);
  Maker.FileName := Work + 'x.zip';
  Maker.Add(Source + 'empty.txt', 'source/empty.txt');
  CheckError('a name twice', EArchive, 'already', Maker.Go);
  Maker.Free;
  Parts := 0;
  if FindFirst(Work + '.arti-*', faAnyFile, Found) = 0 then
    Inc(Parts);
  FindClose(Found);
  CheckNumber('no unfinished files', 0, Parts);
end;

procedure TestStreams;
var
  Memory: TMemoryStream;
  Writer: TArchiveWriter;
  Reader: TArchiveReader;
  Text: TStringStream;
  Maker: TMaker;
  Extractor: TExtractor;
  Format: TArchiveFormat;
begin
  for Format := afZip to afTarZst do
  begin
    Memory := TMemoryStream.Create;
    Writer := TArchiveWriter.Create(Memory, Format);
    Writer.AddText(Apart + '.txt', 'text', EncodeDate(2026, 5, 6) + EncodeTime(7, 8, 10, 0));
    Writer.AddFolder('sub');
    Writer.Finish;
    Writer.Free;
    Memory.Position := 0;
    Reader := TArchiveReader.Create(Memory, True);
    Text := TStringStream.Create('');
    Check('stream', Reader.Next);
    CheckText('written together', Hangul + '.txt', Reader.Item.Name);
    CheckText('time in a stream', '2026-05-06 07:08:10', FormatDateTime('yyyy-mm-dd hh:nn:ss', Reader.Item.Modified));
    Reader.SaveTo(Text);
    CheckText('text in a stream', 'text', Text.DataString);
    Check('folder in a stream', Reader.Next and Reader.Item.IsDirectory and (Reader.Item.Name = 'sub'));
    Check('end of a stream', not Reader.Next and not Reader.Next);
    Text.Free;
    Reader.Free;
  end;
  { The archive is in the folder that it is made of. }
  Maker := TMaker.Create(nil);
  Maker.Add(Work + 'over', '');
  Maker.FileName := Work + 'over/self.tar.gz';
  Maker.Make;
  CheckNumber('names at the top, without itself', 3, Maker.Make);
  Maker.Free;
  { Only compressed. A .gz of one file is what gzip makes of a tar without tar. }
  WriteText(Work + 'one.txt.gz', #$1F#$8B#8#0#0#0#0#0#0#3#$4B#4#0#$43#$BE#$B7#$E8#1#0#0#0);
  Extractor := NewExtractor(Work + 'one.txt.gz', 'single');
  Extractor.ExtractAll;
  CheckText('a single file in gzip', 'a', ReadText(Work + 'single/one.txt'));
  Extractor.Free;
end;

begin
  Dir := IncludeTrailingPathDelimiter(ExpandFileName(ParamStr(1)));
  Work := IncludeTrailingPathDelimiter(ExpandFileName(ParamStr(2)));
  ForceDirectories(Work);
  Events := TEvents.Create;
  Events.Answers := TStringList.Create;
  WriteLn(ArchiveLibraryVersion);
  TestReading;
  TestSafety;
  MakeSource;
  TestRound('plain.zip');
  TestRound('stored.zip', '', aeAES256, 0);
  TestRound('aes.zip', Secret);
  TestRound('aes128.zip', 'secret', aeAES128);
  TestRound('old.zip', 'secret', aeTraditional);
  TestRound('best.7z', '', aeAES256, 9);
  TestRound('all.tar');
  TestRound('all.tar.gz', '', aeAES256, 1);
  TestRound('all.tar.bz2', '', aeAES256, 0);
  TestRound('all.tar.xz');
  TestRound('all.tar.zst', '', aeAES256, 9);
  TestPasswords;
  TestOverwriting;
  TestErrors;
  TestStreams;
  Events.Answers.Free;
  Events.Free;
  if Failures > 0 then
  begin
    WriteLn(Failures, ' failed');
    Halt(1);
  end;
  WriteLn('All good.');
end.
