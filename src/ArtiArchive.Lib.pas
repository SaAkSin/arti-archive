{ The part of libarchive that the package uses. arti and Arti Studio put the library into a program that uses this unit.
  It is opened when it is first needed, so a program without it starts, and only the archives do not work.
  native/exports.txt names the same functions. tests/run-archive.sh compares them. }
unit ArtiArchive.Lib;

{$mode delphi}{$H+}

interface

uses
  SysUtils;

type
  { Something is wrong with the archive, with what was asked for, or with the library }
  EArchive = class(Exception);

  PArchive = Pointer;
  PArchiveEntry = Pointer;
  { size_t, ssize_t }
  TArchiveSize = NativeUInt;
  TArchiveCount = NativeInt;
  {$ifdef LINUX}
  TFileMode = Cardinal;
  {$else}
  TFileMode = Word;
  {$endif}

  TReadCallback = function(Archive: PArchive; Data: Pointer; out Buffer: Pointer): TArchiveCount; cdecl;
  TSeekCallback = function(Archive: PArchive; Data: Pointer; Offset: Int64; Whence: Integer): Int64; cdecl;
  TSkipCallback = function(Archive: PArchive; Data: Pointer; Request: Int64): Int64; cdecl;
  TWriteCallback = function(Archive: PArchive; Data, Buffer: Pointer; Size: TArchiveSize): TArchiveCount; cdecl;
  TPassphraseCallback = function(Archive: PArchive; Data: Pointer): PAnsiChar; cdecl;

const
  ARCHIVE_EOF = 1;
  ARCHIVE_OK = 0;
  ARCHIVE_RETRY = -10;
  ARCHIVE_WARN = -20;
  ARCHIVE_FAILED = -25;
  ARCHIVE_FATAL = -30;

  ARCHIVE_FORMAT_BASE_MASK = $FF0000;
  ARCHIVE_FORMAT_CPIO = $10000;
  ARCHIVE_FORMAT_TAR = $30000;
  ARCHIVE_FORMAT_ISO9660 = $40000;
  ARCHIVE_FORMAT_ZIP = $50000;
  ARCHIVE_FORMAT_AR = $70000;
  ARCHIVE_FORMAT_RAW = $90000;
  ARCHIVE_FORMAT_LHA = $B0000;
  ARCHIVE_FORMAT_CAB = $C0000;
  ARCHIVE_FORMAT_RAR = $D0000;
  ARCHIVE_FORMAT_7ZIP = $E0000;
  ARCHIVE_FORMAT_RAR_V5 = $100000;

  AE_IFMT = $F000;
  AE_IFREG = $8000;
  AE_IFLNK = $A000;
  AE_IFDIR = $4000;

  SEEK_SET = 0;
  SEEK_CUR = 1;
  SEEK_END = 2;

  { For arti_archive_raw_name }
  RawPathName = 0;
  RawSymLink = 1;
  RawHardLink = 2;

  { A variable with the full name of another folder that has the library }
  ArchiveVariable = 'ARTI_ARCHIVE';

var
  archive_version_string, archive_version_details: function: PAnsiChar; cdecl;
  archive_errno, archive_format, archive_filter_count: function(A: PArchive): Integer; cdecl;
  archive_error_string, archive_format_name: function(A: PArchive): PAnsiChar; cdecl;
  archive_filter_code: function(A: PArchive; Index: Integer): Integer; cdecl;
  archive_filter_name: function(A: PArchive; Index: Integer): PAnsiChar; cdecl;
  { Index -1 is the archive itself: how much of it was read or written }
  archive_filter_bytes: function(A: PArchive; Index: Integer): Int64; cdecl;

  archive_read_new: function: PArchive; cdecl;
  archive_read_free: function(A: PArchive): Integer; cdecl;
  archive_read_support_filter_bzip2, archive_read_support_filter_compress, archive_read_support_filter_gzip,
  archive_read_support_filter_lz4, archive_read_support_filter_lzip, archive_read_support_filter_lzma,
  archive_read_support_filter_rpm, archive_read_support_filter_xz, archive_read_support_filter_zstd,
  archive_read_support_format_7zip, archive_read_support_format_ar, archive_read_support_format_cab,
  archive_read_support_format_cpio, archive_read_support_format_iso9660, archive_read_support_format_lha,
  archive_read_support_format_rar, archive_read_support_format_rar5, archive_read_support_format_raw,
  archive_read_support_format_tar, archive_read_support_format_zip: function(A: PArchive): Integer; cdecl;
  archive_read_set_callback_data: function(A: PArchive; Data: Pointer): Integer; cdecl;
  archive_read_set_read_callback: function(A: PArchive; Callback: TReadCallback): Integer; cdecl;
  archive_read_set_seek_callback: function(A: PArchive; Callback: TSeekCallback): Integer; cdecl;
  archive_read_set_skip_callback: function(A: PArchive; Callback: TSkipCallback): Integer; cdecl;
  archive_read_open1: function(A: PArchive): Integer; cdecl;
  archive_read_set_passphrase_callback: function(A: PArchive; Data: Pointer; Callback: TPassphraseCallback): Integer;
    cdecl;
  archive_read_next_header: function(A: PArchive; out Entry: PArchiveEntry): Integer; cdecl;
  archive_read_data: function(A: PArchive; Buffer: Pointer; Size: TArchiveSize): TArchiveCount; cdecl;
  { 1 yes, 0 no, below 0 not known }
  archive_read_has_encrypted_entries: function(A: PArchive): Integer; cdecl;

  archive_write_new: function: PArchive; cdecl;
  archive_write_free, archive_write_fail, archive_write_close, archive_write_finish_entry,
  archive_write_set_format_7zip, archive_write_set_format_pax_restricted, archive_write_set_format_zip,
  archive_write_add_filter_bzip2, archive_write_add_filter_gzip, archive_write_add_filter_xz,
  archive_write_add_filter_zstd: function(A: PArchive): Integer; cdecl;
  archive_write_set_filter_option, archive_write_set_format_option: function(A: PArchive; Module, Option,
    Value: PAnsiChar): Integer; cdecl;
  archive_write_set_bytes_in_last_block: function(A: PArchive; Count: Integer): Integer; cdecl;
  archive_write_set_passphrase: function(A: PArchive; Passphrase: PAnsiChar): Integer; cdecl;
  archive_write_open2: function(A: PArchive; Data, OpenCallback: Pointer; Write: TWriteCallback; CloseCallback,
    FreeCallback: Pointer): Integer; cdecl;
  archive_write_header: function(A: PArchive; Entry: PArchiveEntry): Integer; cdecl;
  archive_write_data: function(A: PArchive; Buffer: Pointer; Size: TArchiveSize): TArchiveCount; cdecl;

  archive_entry_new: function: PArchiveEntry; cdecl;
  archive_entry_free: procedure(Entry: PArchiveEntry); cdecl;
  archive_entry_filetype, archive_entry_perm: function(Entry: PArchiveEntry): TFileMode; cdecl;
  archive_entry_pathname_utf8, archive_entry_symlink_utf8, archive_entry_hardlink_utf8: function(
    Entry: PArchiveEntry): PAnsiChar; cdecl;
  archive_entry_is_data_encrypted, archive_entry_is_metadata_encrypted, archive_entry_mtime_is_set,
  archive_entry_size_is_set: function(Entry: PArchiveEntry): Integer; cdecl;
  archive_entry_mtime, archive_entry_size: function(Entry: PArchiveEntry): Int64; cdecl;
  { long }
  archive_entry_mtime_nsec: function(Entry: PArchiveEntry): {$ifdef MSWINDOWS}LongInt{$else}Int64{$endif}; cdecl;
  archive_entry_set_filetype: procedure(Entry: PArchiveEntry; Kind: Cardinal); cdecl;
  archive_entry_set_perm: procedure(Entry: PArchiveEntry; Mode: TFileMode); cdecl;
  archive_entry_set_mtime: procedure(Entry: PArchiveEntry; Seconds: Int64;
    Nanoseconds: {$ifdef MSWINDOWS}LongInt{$else}Int64{$endif}); cdecl;
  archive_entry_set_size: procedure(Entry: PArchiveEntry; Size: Int64); cdecl;
  archive_entry_set_pathname_utf8, archive_entry_set_symlink_utf8: procedure(Entry: PArchiveEntry;
    Name: PAnsiChar); cdecl;

  { For Windows, where wchar_t is UTF-16 }
  archive_entry_copy_pathname_w, archive_entry_copy_symlink_w: procedure(Entry: PArchiveEntry;
    Name: PWideChar); cdecl;

  { Those of native/artiarchive.c }
  arti_archive_raw_name: function(Entry: PArchiveEntry; What: Integer): PAnsiChar; cdecl;
  { Libarchive needs a locale with UTF-8 for names. Call this before it, and arti_archive_leave with the result. }
  arti_archive_enter: function: Pointer; cdecl;
  arti_archive_leave: procedure(Before: Pointer); cdecl;

{ Opens the library. Raises EArchive when it is not there. Everything above is nil before. }
procedure NeedArchive;
{ False when there is no library that works, and Problem says why }
function HasArchive(out Problem: string): Boolean;
{ Such as "libarchive 3.8.12 zlib/1.4 liblzma/5.8.5 ..." }
function ArchiveLibraryVersion: string;

implementation

uses
  dynlibs, SyncObjs;

const
  {$if defined(DARWIN)}
  LibraryName = 'libarchive.13.dylib';
  {$elseif defined(MSWINDOWS)}
  LibraryName = 'libarchive-13.dll';
  {$else}
  LibraryName = 'libarchive.so.13';
  {$endif}

var
  Lock: TCriticalSection;
  { It stays open until the program ends. }
  Loaded: Boolean = False;

{ In the bundle of a Mac, or next to the program }
function FindLibrary: string;
begin
  Result := GetEnvironmentVariable(ArchiveVariable);
  if Result <> '' then Exit(IncludeTrailingPathDelimiter(Result) + LibraryName);
  Result := ExtractFilePath(ExpandFileName(ParamStr(0)));
  {$ifdef DARWIN}
  if FileExists(ExpandFileName(Result + '../Frameworks/' + LibraryName)) then
    Exit(ExpandFileName(Result + '../Frameworks/' + LibraryName));
  {$endif}
  Result := Result + LibraryName;
end;

procedure OpenLibrary;
var
  Handle: TLibHandle;
  FileName: string;

  procedure Get(out Target; const Name: string);
  begin
    Pointer(Target) := GetProcAddress(Handle, Name);
    if Pointer(Target) = nil then
      raise EArchive.CreateFmt('%s has no %s. It has to be the library that belongs to arti-archive.', [FileName, Name]);
  end;

begin
  FileName := FindLibrary;
  if not FileExists(FileName) then
    raise EArchive.CreateFmt('libarchive is not there: %s. Arti Studio puts it next to the program when it builds it, ' +
      'and so does "arti bundle <program>".', [FileName]);
  {$ifdef MSWINDOWS}
  Handle := LoadLibrary(UTF8Decode(FileName));
  {$else}
  Handle := LoadLibrary(FileName);
  {$endif}
  if Handle = NilHandle then
    raise EArchive.CreateFmt('%s cannot be opened: %s', [FileName, GetLoadErrorStr]);
  try
    Get(archive_read_new, 'archive_read_new');
    Get(archive_read_free, 'archive_read_free');
    Get(archive_read_support_filter_bzip2, 'archive_read_support_filter_bzip2');
    Get(archive_read_support_filter_compress, 'archive_read_support_filter_compress');
    Get(archive_read_support_filter_gzip, 'archive_read_support_filter_gzip');
    Get(archive_read_support_filter_lz4, 'archive_read_support_filter_lz4');
    Get(archive_read_support_filter_lzip, 'archive_read_support_filter_lzip');
    Get(archive_read_support_filter_lzma, 'archive_read_support_filter_lzma');
    Get(archive_read_support_filter_rpm, 'archive_read_support_filter_rpm');
    Get(archive_read_support_filter_xz, 'archive_read_support_filter_xz');
    Get(archive_read_support_filter_zstd, 'archive_read_support_filter_zstd');
    Get(archive_read_support_format_7zip, 'archive_read_support_format_7zip');
    Get(archive_read_support_format_ar, 'archive_read_support_format_ar');
    Get(archive_read_support_format_cab, 'archive_read_support_format_cab');
    Get(archive_read_support_format_cpio, 'archive_read_support_format_cpio');
    Get(archive_read_support_format_iso9660, 'archive_read_support_format_iso9660');
    Get(archive_read_support_format_lha, 'archive_read_support_format_lha');
    Get(archive_read_support_format_rar, 'archive_read_support_format_rar');
    Get(archive_read_support_format_rar5, 'archive_read_support_format_rar5');
    Get(archive_read_support_format_raw, 'archive_read_support_format_raw');
    Get(archive_read_support_format_tar, 'archive_read_support_format_tar');
    Get(archive_read_support_format_zip, 'archive_read_support_format_zip');
    Get(archive_read_set_callback_data, 'archive_read_set_callback_data');
    Get(archive_read_set_read_callback, 'archive_read_set_read_callback');
    Get(archive_read_set_seek_callback, 'archive_read_set_seek_callback');
    Get(archive_read_set_skip_callback, 'archive_read_set_skip_callback');
    Get(archive_read_open1, 'archive_read_open1');
    Get(archive_read_set_passphrase_callback, 'archive_read_set_passphrase_callback');
    Get(archive_read_next_header, 'archive_read_next_header');
    Get(archive_read_data, 'archive_read_data');
    Get(archive_read_has_encrypted_entries, 'archive_read_has_encrypted_entries');
    Get(archive_write_new, 'archive_write_new');
    Get(archive_write_free, 'archive_write_free');
    Get(archive_write_fail, 'archive_write_fail');
    Get(archive_write_close, 'archive_write_close');
    Get(archive_write_set_format_7zip, 'archive_write_set_format_7zip');
    Get(archive_write_set_format_pax_restricted, 'archive_write_set_format_pax_restricted');
    Get(archive_write_set_format_zip, 'archive_write_set_format_zip');
    Get(archive_write_add_filter_bzip2, 'archive_write_add_filter_bzip2');
    Get(archive_write_add_filter_gzip, 'archive_write_add_filter_gzip');
    Get(archive_write_add_filter_xz, 'archive_write_add_filter_xz');
    Get(archive_write_add_filter_zstd, 'archive_write_add_filter_zstd');
    Get(archive_write_set_filter_option, 'archive_write_set_filter_option');
    Get(archive_write_set_format_option, 'archive_write_set_format_option');
    Get(archive_write_set_bytes_in_last_block, 'archive_write_set_bytes_in_last_block');
    Get(archive_write_set_passphrase, 'archive_write_set_passphrase');
    Get(archive_write_open2, 'archive_write_open2');
    Get(archive_write_header, 'archive_write_header');
    Get(archive_write_data, 'archive_write_data');
    Get(archive_write_finish_entry, 'archive_write_finish_entry');
    Get(archive_filter_bytes, 'archive_filter_bytes');
    Get(archive_filter_code, 'archive_filter_code');
    Get(archive_filter_count, 'archive_filter_count');
    Get(archive_filter_name, 'archive_filter_name');
    Get(archive_format, 'archive_format');
    Get(archive_format_name, 'archive_format_name');
    Get(archive_errno, 'archive_errno');
    Get(archive_error_string, 'archive_error_string');
    Get(archive_version_details, 'archive_version_details');
    Get(archive_version_string, 'archive_version_string');
    Get(archive_entry_new, 'archive_entry_new');
    Get(archive_entry_free, 'archive_entry_free');
    Get(archive_entry_copy_pathname_w, 'archive_entry_copy_pathname_w');
    Get(archive_entry_copy_symlink_w, 'archive_entry_copy_symlink_w');
    Get(archive_entry_filetype, 'archive_entry_filetype');
    Get(archive_entry_hardlink_utf8, 'archive_entry_hardlink_utf8');
    Get(archive_entry_is_data_encrypted, 'archive_entry_is_data_encrypted');
    Get(archive_entry_is_metadata_encrypted, 'archive_entry_is_metadata_encrypted');
    Get(archive_entry_mtime, 'archive_entry_mtime');
    Get(archive_entry_mtime_is_set, 'archive_entry_mtime_is_set');
    Get(archive_entry_mtime_nsec, 'archive_entry_mtime_nsec');
    Get(archive_entry_pathname_utf8, 'archive_entry_pathname_utf8');
    Get(archive_entry_perm, 'archive_entry_perm');
    Get(archive_entry_size, 'archive_entry_size');
    Get(archive_entry_size_is_set, 'archive_entry_size_is_set');
    Get(archive_entry_symlink_utf8, 'archive_entry_symlink_utf8');
    Get(archive_entry_set_filetype, 'archive_entry_set_filetype');
    Get(archive_entry_set_mtime, 'archive_entry_set_mtime');
    Get(archive_entry_set_pathname_utf8, 'archive_entry_set_pathname_utf8');
    Get(archive_entry_set_perm, 'archive_entry_set_perm');
    Get(archive_entry_set_size, 'archive_entry_set_size');
    Get(archive_entry_set_symlink_utf8, 'archive_entry_set_symlink_utf8');
    Get(arti_archive_enter, 'arti_archive_enter');
    Get(arti_archive_leave, 'arti_archive_leave');
    Get(arti_archive_raw_name, 'arti_archive_raw_name');
  except
    UnloadLibrary(Handle);
    raise;
  end;
end;

procedure NeedArchive;
begin
  if Loaded then Exit;
  Lock.Enter;
  try
    if not Loaded then
      OpenLibrary;
    Loaded := True;
  finally
    Lock.Leave;
  end;
end;

function HasArchive(out Problem: string): Boolean;
begin
  Problem := '';
  try
    NeedArchive;
  except
    on E: EArchive do
      Problem := E.Message;
  end;
  Result := Problem = '';
end;

function ArchiveLibraryVersion: string;
begin
  NeedArchive;
  Result := archive_version_details();
end;

initialization
  Lock := TCriticalSection.Create;

finalization
  Lock.Free;

end.
