{ Puts the components on the palette of the IDE. Programs do not use this unit. }
unit ArchiveReg;

interface

procedure Register;

implementation

{$R ArchiveReg.dcr}

uses
  Classes, ArtiArchive.Components;

procedure Register;
begin
  RegisterComponents('Archive', [TArchiveList, TArchiveExtractor, TArchiveMaker]);
end;

end.
