{ What the IDE makes of the package. It is given the .dpk. }
program DesignTests;

{$APPTYPE CONSOLE}

uses
  SysUtils, Vcl.Forms, Ide.Components, Ide.Icons, Ide.Packages, ArtiArchive.Components, ArchiveReg;

var
  Failed: Boolean;
  List: TPackageList;
  Item: TPackage;
  I: Integer;

procedure Check(const Name: string; Good: Boolean);
begin
  if Good then
    WriteLn('ok   ', Name)
  else
    WriteLn('FAIL ', Name);
  Failed := Failed or not Good;
end;

begin
  Application.Initialize;
  List := TPackageList.Create;
  Item := List.Add(ParamStr(1));
  Check('no error ' + Item.Error, Item.Error = '');
  Check('nothing missing ' + Item.Missing.CommaText, Item.Missing.Count = 0);
  Check('unit with Register', SameText(Item.RegisterUnits.CommaText, 'ArchiveReg'));
  for I := 0 to Item.Icons.Count - 1 do
    LoadIcons(Item.Icons[I]);
  List.Free;
  RegisterUnit('ArchiveReg', Register);
  Check('registered ' + RegisterErrors, RegisterErrors = '');
  Check('unit of TArchiveList', UnitOfClass(TArchiveList) = 'ArtiArchive.Components');
  Check('picture of TArchiveList', FindIcon('TArchiveList') <> nil);
  Check('picture of TArchiveExtractor', FindIcon('TArchiveExtractor') <> nil);
  Check('picture of TArchiveMaker', FindIcon('TArchiveMaker') <> nil);
  if Failed then
    Halt(1);
end.
