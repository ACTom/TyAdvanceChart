{ compiler settings shared by every unit of the chart. The two precision switches make FPC and dcc64
  round floating-point expressions alike: MINFPCONSTPREC 64 types a constant that a Single holds exactly
  (0.5, 100.0) as Double, as dcc64 does (FPC types it Single by default, and i + 0.5 is then computed in
  single precision); EXCESSPRECISION OFF makes dcc64 round each Single operation to Single, as FPC does
  (by default it computes Single expressions in double precision). dcc rejects MINFPCONSTPREC (E1030). }
{$IFDEF FPC}
  {$mode delphi}{$H+}
  {$MINFPCONSTPREC 64}
{$ELSE}
  {$POINTERMATH ON}
  {$EXCESSPRECISION OFF}
{$ENDIF}
