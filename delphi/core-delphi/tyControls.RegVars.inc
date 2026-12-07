{ register variables from here to the include tyControls.RegVarsEnd.inc; the Lazarus side of this file is in
  delphi/core/lazarus and asks FPC for them on x86-64. Delphi side: dcc keeps locals in registers whenever it
  optimises (the switch O+, its default), so there is nothing to do here. }
