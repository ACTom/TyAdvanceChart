unit tyControls.AdvanceChart.FastBatch;

{ THE LARGE-BATCH FAST PATH, Delphi's side (decision 6 of plan
  2026-12-07-delphi-phase2-painter): there is none. The Lazarus side of this unit
  (same name, source/lazarus/) draws a large batch of flat colours with
  BGRABitmap's own antialiased primitives on a layer; AdvanceChart.Render asks
  TyFastBatchAvailable before it takes that path and draws the batch through the
  painter's ordinary path otherwise. Here it answers False, and the routine Render
  would call is declared with the same signature, so that Render compiles as it
  stands; reached, it raises. }

{$EXCESSPRECISION OFF}
{$POINTERMATH ON}

interface

uses
  System.SysUtils, System.Classes, tyControls.AdvanceChart.Paint, tyControls.Painter;

{ whether the fast path is there: False (Delphi) }
function TyFastBatchAvailable: Boolean;

{ never reached: Render calls it only when TyFastBatchAvailable answers True.
  Raises EInvalidOperation. }
procedure TyFastBatchPaintLargeOnLayer(P: TTyPainter; const AElement: TTyChartElement;
  AStroke: Boolean);

implementation

function TyFastBatchAvailable: Boolean;
begin
  Result := False;
end;

procedure TyFastBatchPaintLargeOnLayer(P: TTyPainter; const AElement: TTyChartElement;
  AStroke: Boolean);
begin
  raise EInvalidOperation.Create('TyFastBatchPaintLargeOnLayer: the large-batch fast path is '
    + 'Lazarus only (TyFastBatchAvailable is False here)');
end;

end.
