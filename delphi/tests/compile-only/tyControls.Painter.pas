{ COMPILE-ONLY PLACEHOLDER, for scripts/delphi-probe.py and nothing else: it is in no package and no program
  runs it. It stands for TyControls' painter, of which tyControls.AdvanceChart.Measure calls these three
  routines. The bodies are made up: they only have to compile. }
unit tyControls.Painter;

interface

function TyWrapTextToWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AMaxWidthPx: Integer): string;
procedure TyMeasureTextBlock(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AWrapWidthPx, ALineHeightLogical: Integer;
  out AWidthPx, AHeightPx: Integer);
function TyMeasureRenderedTextWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI: Integer): Integer;

implementation

function TyWrapTextToWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AMaxWidthPx: Integer): string;
begin
  Result := AText;
end;

procedure TyMeasureTextBlock(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI, AWrapWidthPx, ALineHeightLogical: Integer;
  out AWidthPx, AHeightPx: Integer);
begin
  AWidthPx := Length(AText) * 7;
  AHeightPx := 14;
end;

function TyMeasureRenderedTextWidth(const AText, AFontName: string;
  AFontSizeLogical, AWeight, APPI: Integer): Integer;
begin
  Result := Length(AText) * 7;
end;

end.
