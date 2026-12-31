program PackageTests;

{$APPTYPE CONSOLE}

uses
  TextTestRunner,
  FormTest in 'Unit/FormTest.pas';

begin
  TextTestRunner.RunRegisteredTests(rxbHaltOnFailures).Free;
end.
