{ The test runner of the neutral test set under Delphi: the units of tests/ and tests/support/ that include
  tests/tyadvchart.tests.inc, run by delphi/tests/fpcunit/, the stand-in of FPC's fpcunit, with the options
  and the plain report of the Lazarus runner (tests/tyadvchart_tests.lpr). scripts/delphi-probe.py --tests
  builds it with dcc32 and dcc64 (unit path: that of --all, then tests/, tests/support/ and
  delphi/tests/fpcunit/) and runs it from tests/, where the tests find their files as under Lazarus.

  The uses clause lists, after tyconsolerunner, exactly the set: the units tests/tyadvchart_tests.lpr's
  uses clause lists, in its order, so that every suite registers in the order FPC registers it, then
  those it does not (test.advchart.gallerytext, which Lazarus reaches through other units). A new unit of
  the set goes in here too: TAdvChartDelphiSyntaxTest.TestTheDelphiRunnerListsTheSet checks the list.
  Before tyconsolerunner (the rule reads only what follows it): tyControls.TextSource.Gdi, the text
  source of Windows, so that the painter's measurements (tyControls.Painter, tyControls.PainterText:
  AdvanceChart.Measure and what uses it) measure with GDI as the Lazarus runner measures with the LCL;
  without a text source every text would measure 0. }
program tyadvchart_dtests;

{$I tyControls.AdvanceChart.Compiler.inc}
{$APPTYPE CONSOLE}

uses
  fpcunit,
  testregistry,
  tyControls.TextSource.Gdi,
  tyconsolerunner,
  test.dpi.support,
  test.support.rtl,
  test.advchart.types,
  test.advchart.scale,
  test.advchart.scale.break,
  test.advchart.scale.ordinal,
  test.advchart.coord,
  test.advchart.layout,
  test.advchart.axis,
  test.advchart.shape,
  test.advchart.paint,
  test.advchart.marks,
  test.advchart.barlayout,
  test.advchart.stack,
  test.advchart.symbol,
  test.advchart.pie,
  test.advchart.title,
  test.advchart.labels,
  test.advchart.pielabel,
  test.advchart.legend,
  test.advchart.dataset,
  test.advchart.gridbounds,
  test.advchart.axisnames,
  test.advchart.jsmath,
  test.advchart.nativestr,
  test.advchart.hashlist,
  test.advchart.numbertext,
  test.advchart.corecopy,
  test.advchart.hosttraps,
  test.advchart.labelthinning,
  test.advchart.rawvalue,
  test.advchart.boxmerge,
  test.advchart.parsevalue,
  test.advchart.richtext,
  test.advchart.animengine,
  test.advchart.morph,
  test.advchart.stringidentity,
  test.advchart.jsregexp,
  test.advchart.option,
  test.advchart.complete,
  test.advchart.locate,
  test.advchart.serieseditor,
  test.advchart.handlers,
  test.advchart.data,
  test.advchart.builder,
  test.advchart.series,
  test.advchart.style,
  test.advchart.coredir,
  test.advchart.release,
  test.advchart.themekeys,
  test.advchart.builtinthemes,
  test.pascalscan,
  test.advchart.delphisyntax,
  test.advchart.gallerytext;

begin
  RunTestsMain;
end.
