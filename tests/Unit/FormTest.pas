{ The components in a program with the VCL: what a form file keeps, and a message queue that goes on meanwhile }
unit FormTest;

interface

uses
  SysUtils, Classes, TestFramework, Vcl.Forms, ArtiArchive.Files, ArtiArchive.Components;

type
  TFormTest = class(TTestCase)
  private
    FCalls: Integer;
    procedure Progress(Sender: TObject; const Name: string; Done, Total: Int64; var Cancel: Boolean);
  published
    procedure TestDefaults;
    procedure TestStreaming;
    procedure TestProgress;
    procedure TestNames;
  end;

implementation

procedure TFormTest.Progress(Sender: TObject; const Name: string; Done, Total: Int64; var Cancel: Boolean);
begin
  Inc(FCalls);
  Application.ProcessMessages;
end;

function TextOf(Component: TComponent): string;
var
  Binary: TMemoryStream;
  Text: TStringStream;
begin
  Binary := TMemoryStream.Create;
  Text := TStringStream.Create('');
  try
    Binary.WriteComponent(Component);
    Binary.Position := 0;
    ObjectBinaryToText(Binary, Text);
    Result := Text.DataString;
  finally
    Text.Free;
    Binary.Free;
  end;
end;

{ What has its default value is not written. }
procedure TFormTest.TestDefaults;
var
  Classes: array[0..2] of TComponentClass;
  Item: TComponentClass;
  Component: TComponent;
begin
  Classes[0] := TArchiveList;
  Classes[1] := TArchiveExtractor;
  Classes[2] := TArchiveMaker;
  for Item in Classes do
  begin
    Component := Item.Create(nil);
    try
      CheckEquals('object ' + Item.ClassName + LineEnding + 'end' + LineEnding, TextOf(Component));
    finally
      Component.Free;
    end;
  end;
end;

procedure TFormTest.TestStreaming;
var
  Maker, Other: TArchiveMaker;
  Stream: TMemoryStream;
begin
  Maker := TArchiveMaker.Create(nil);
  Other := TArchiveMaker.Create(nil);
  Stream := TMemoryStream.Create;
  try
    Maker.FileName := '한글.zip';
    Maker.Files.Add('보고서.txt');
    Maker.Level := 9;
    Stream.WriteComponent(Maker);
    Stream.Position := 0;
    Stream.ReadComponent(Other);
    CheckEquals('한글.zip', Other.FileName);
    CheckEquals('보고서.txt', Other.Files[0]);
    CheckEquals(9, Other.Level);
  finally
    Stream.Free;
    Other.Free;
    Maker.Free;
  end;
end;

procedure TFormTest.TestProgress;
var
  Maker: TArchiveMaker;
  List: TArchiveList;
  Name: string;
begin
  Name := GetTempFileName('', 'arti') + '.zip';
  Maker := TArchiveMaker.Create(nil);
  List := TArchiveList.Create(nil);
  try
    Maker.FileName := Name;
    Maker.Add(ParamStr(0), '프로그램');
    Maker.OnProgress := Progress;
    CheckEquals(1, Maker.Make);
    CheckTrue(FCalls > 1);
    List.FileName := Name;
    CheckEquals('프로그램', List[0].Name);
  finally
    List.Free;
    Maker.Free;
    DeleteFile(Name);
  end;
end;

{ Programs of Arti Studio are compiled with other options than tests/ArchiveTests.dpr. }
procedure TFormTest.TestNames;
var
  Apart: UnicodeString;
begin
  Apart := UnicodeString('가 ') + UnicodeChar($1112) + UnicodeChar($1161) + UnicodeChar($11AB);
  CheckEquals('가 한', ComposeHangul(UTF8Encode(Apart)));
  CheckEquals('é 가', ComposeHangul('é 가'));
end;

initialization
  RegisterTest(TFormTest.Suite);
end.
