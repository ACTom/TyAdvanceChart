{ The self-test of the Delphi stand-in of fpcunit: runs the suite of test.fpcunit.selftest.pas. Built with FPC
  it is an fpcunit program with FPC's own fpcunit and consoletestrunner; built with dcc32 or dcc64 (with
  delphi/tests/fpcunit/ on the unit path) it uses the stand-in and its runner, tyconsolerunner.
  scripts/delphi-probe.py --tests builds it with all three and requires the same output from each for --list
  and for --all --format=plain, line by line, once the times and the code addresses are replaced by fixed
  text (FPC is given no debug information, so that it prints addresses and no line numbers). }
program tyadvchart_fpcunit;

{$I tyControls.AdvanceChart.Compiler.inc}
{$APPTYPE CONSOLE}

uses
{$IFDEF FPC}
  consoletestrunner,
{$ELSE}
  tyconsolerunner,
{$ENDIF}
  test.fpcunit.selftest;

{$IFDEF FPC}
var
  App: TTestRunner;
{$ENDIF}

begin
{$IFDEF FPC}
  App := TTestRunner.Create(nil);
  App.Initialize;
  App.Title := 'tyadvchart_fpcunit';
  App.Run;
  App.Free;
{$ELSE}
  RunTestsMain;
{$ENDIF}
end.
