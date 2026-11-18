{ COMPILE-ONLY PLACEHOLDER, for scripts/delphi-probe.py and nothing else: it is in no package and no program
  runs it. It stands for the LCL's Graphics, of which tyControls.AdvanceChart.Measure needs TTextLayout. }
unit Graphics;

interface

type
  TTextLayout = (tlTop, tlCenter, tlBottom);

implementation

end.
