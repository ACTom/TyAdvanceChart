{ Section int: tyControls.NumberText's readers of integers and Booleans, the port of FPC 3.2.2's Val
  for integers, its StrToInt family and TryStrToBool, on every text of the corpus
  tests/fixtures/numtext-corpus.txt (TextLoadCorpus of the text section reads it), the inputs of its
  Lazarus test (tests/test.advchart.numbertext.pas), which compares them there with FPC's own run-time
  library.

  Per routine and corpus section, one case with compared lines: 'int <routine> <section> <count>
  <digest>', the NumDigestAdd digest of the outcomes, then the first three texts and outcomes, 'int
  <routine> <section> <k> [<corpus line>] = <outcome>'. The routines: TyValInt, TyValInt64 and
  TyValUInt64 ('val', 'val64', 'valu64': the code and the value), TyTextToInt, TyTextToInt64,
  TyTextToUInt and TyTextToUInt64 ('tti', 'tti64', 'ttu', 'ttu64': the result and the value),
  TyStrToInt, TyStrToInt64 and TyStrToUInt64 ('sti', 'sti64', 'stu64': the value, or the class and the
  message of what the call raised, its characters outside printable ASCII and a backslash as \xHH),
  TyStrToIntDef with the default -999 ('stid'), and TyTextToBool with the separators ('.', ','),
  ('.', #0) and (',', '.') ('ttb.,', 'ttb.0', 'ttb,.': the result and the byte left in the out
  variable, or what the call raised and that byte). Every out variable holds a sentinel before the
  call; the Boolean's is the byte $5A, neither False nor True.

  A text whose number TyTextToBool reads as a NaN is left out of the ttb lines: the port compares the
  NaN with 0 as each compiler compiles the comparison, so it raises EInvalidOp under FPC, where invalid
  operations are not masked, and gives True under Delphi, where they are, as FPC's and Delphi's own
  TryStrToBool do (the plan's decision 17). Those texts make the section's one informational line, at
  its end: 'int ttb NaN <count>:' and each outcome they gave with the number of times it came. }

const
  cIntRoutines = 14;
  cIntRoutineNames: array[0..cIntRoutines - 1] of string = (
    'val', 'val64', 'valu64', 'tti', 'tti64', 'ttu', 'ttu64', 'sti', 'sti64', 'stu64', 'stid',
    'ttb.,', 'ttb.0', 'ttb,.');
  { the routines from this one on are TyTextToBool's, with the separators of cIntDecimal and cIntThousand }
  cIntFirstBool = 11;
  cIntDecimal: array[0..2] of Char = ('.', '.', ',');
  cIntThousand: array[0..2] of Char = (',', #0, '.');
  { what the out variables hold before a call }
  cIntSentinel = 1588572353;   // $5EAFB0C1
  cIntSentinelCardinal = Cardinal($DEAFB0C1);
  cIntSentinel64 = Int64($5A6B7C8D9EAFB0C1);
  cIntSentinelU64 = UInt64($DA6B7C8D9EAFB0C1);
  cIntSentinelBool = $5A;
  { TyStrToIntDef's default }
  cIntDefault = -999;
  cIntExponent = UInt64($7FF0000000000000);

{ A string with its characters outside printable ASCII and a backslash as \xHH. }
function IntEscape(const S: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(S) do
    if (S[i] < ' ') or (S[i] > '~') or (S[i] = '\') then
      Result := Result + '\x' + IntToHex(Ord(S[i]), 2)
    else
      Result := Result + S[i];
end;

{ Adds a string to the digest: its length as 4 bytes, then each character's code as one byte (the
  corpus has no code above $FF). }
procedure IntDigestText(var ADigest: UInt64; const S: string);
var
  i, n: Integer;
  b: Byte;
begin
  n := Length(S);
  NumDigestAdd(ADigest, n, SizeOf(n));
  for i := 1 to n do
  begin
    if Ord(S[i]) > 255 then
      raise Exception.Create('a character above $FF: ' + IntEscape(S));
    b := Ord(S[i]);
    NumDigestAdd(ADigest, b, 1);
  end;
end;

{ What a call raised: adds the marker byte 2, the class name and the message to ADigest; returns them
  as a line shows them. }
function IntRaised(E: Exception; var ADigest: UInt64): string;
var
  b: Byte;
begin
  b := 2;
  NumDigestAdd(ADigest, b, 1);
  IntDigestText(ADigest, E.ClassName);
  IntDigestText(ADigest, E.Message);
  Result := E.ClassName + ' [' + IntEscape(E.Message) + ']';
end;

{ Whether TyTextToBool reads AText as a number that is a NaN: TyValFloat of AText with 'a' to 'z'
  upper-cased, or where that fails TyTextToFloat with the separators, as TyTextToBool reads it. }
function IntReadsNaN(const AText: string; ADecimal, AThousand: Char): Boolean;
var
  u: string;
  i: Integer;
  d: Double;
  bits: UInt64;
begin
  u := AText;
  for i := 1 to Length(u) do
    if (u[i] >= 'a') and (u[i] <= 'z') then
      u[i] := Chr(Ord(u[i]) - 32);
  if (TyValFloat(u, d) <> 0) and not TyTextToFloat(AText, d, ADecimal, AThousand) then
    Exit(False);
  Move(d, bits, SizeOf(bits));
  Result := (bits and cIntExponent = cIntExponent) and (bits and cTextMantissa <> 0);
end;

{ Routine AR on AText: adds its outcome to ADigest and returns it as a line shows it. }
function IntOutcome(AR: Integer; const AText: string; var ADigest: UInt64): string;
var
  code, i32: Integer;
  c32: Cardinal;
  i64: Int64;
  u64: UInt64;
  ok, bv: Boolean;
  b: Byte;
  k: Integer;
begin
  i32 := cIntSentinel;
  c32 := cIntSentinelCardinal;
  i64 := cIntSentinel64;
  u64 := cIntSentinelU64;
  case AR of
    0, 1, 2:
      begin
        case AR of
          0: code := TyValInt(AText, i32);
          1: code := TyValInt64(AText, i64);
        else
          code := TyValUInt64(AText, u64);
        end;
        NumDigestAdd(ADigest, code, SizeOf(code));
        Result := IntToStr(code) + ' ';
        case AR of
          0: begin NumDigestAdd(ADigest, i32, SizeOf(i32)); Result := Result + IntToStr(i32); end;
          1: begin NumDigestAdd(ADigest, i64, SizeOf(i64)); Result := Result + IntToStr(i64); end;
        else
          NumDigestAdd(ADigest, u64, SizeOf(u64));
          Result := Result + UIntToStr(u64);
        end;
      end;
    3, 4, 5, 6:
      begin
        case AR of
          3: ok := TyTextToInt(AText, i32);
          4: ok := TyTextToInt64(AText, i64);
          5: ok := TyTextToUInt(AText, c32);
        else
          ok := TyTextToUInt64(AText, u64);
        end;
        b := Ord(ok);
        NumDigestAdd(ADigest, b, 1);
        if ok then
          Result := 'True '
        else
          Result := 'False ';
        case AR of
          3: begin NumDigestAdd(ADigest, i32, SizeOf(i32)); Result := Result + IntToStr(i32); end;
          4: begin NumDigestAdd(ADigest, i64, SizeOf(i64)); Result := Result + IntToStr(i64); end;
          5: begin NumDigestAdd(ADigest, c32, SizeOf(c32)); Result := Result + UIntToStr(c32); end;
        else
          NumDigestAdd(ADigest, u64, SizeOf(u64));
          Result := Result + UIntToStr(u64);
        end;
      end;
    7, 8, 9, 10:
      try
        b := 0;
        case AR of
          7: begin i32 := TyStrToInt(AText); Result := IntToStr(i32); end;
          8: begin i64 := TyStrToInt64(AText); Result := IntToStr(i64); end;
          9: begin u64 := TyStrToUInt64(AText); Result := UIntToStr(u64); end;
        else
          i32 := TyStrToIntDef(AText, cIntDefault);
          Result := IntToStr(i32);
        end;
        NumDigestAdd(ADigest, b, 1);
        case AR of
          8: NumDigestAdd(ADigest, i64, SizeOf(i64));
          9: NumDigestAdd(ADigest, u64, SizeOf(u64));
        else
          NumDigestAdd(ADigest, i32, SizeOf(i32));
        end;
      except
        on E: Exception do
          Result := IntRaised(E, ADigest);
      end;
  else
    k := AR - cIntFirstBool;
    PByte(@bv)^ := cIntSentinelBool;
    try
      ok := TyTextToBool(AText, bv, cIntDecimal[k], cIntThousand[k]);
      b := Ord(ok);
      NumDigestAdd(ADigest, b, 1);
      if ok then
        Result := 'True'
      else
        Result := 'False';
    except
      on E: Exception do
        Result := IntRaised(E, ADigest);
    end;
    b := PByte(@bv)^;
    NumDigestAdd(ADigest, b, 1);
    Result := Result + ' ' + IntToStr(b);
  end;
end;

procedure SectionInt;
var
  r, c, i, n, k, nanCount, nanKinds: Integer;
  digest, dummy: UInt64;
  outcome, summary: string;
  first: array[1..3] of string;
  nanOutcomes: TTextStrings;
  nanCounts: TTextInts;
begin
  BeginSection('int');
  TextLoadCorpus;
  nanCount := 0;
  nanKinds := 0;
  for r := 0 to cIntRoutines - 1 do
    for c := 0 to GTextSectionCount - 1 do
    begin
      digest := cNumDigestStart;
      n := 0;
      for i := 0 to GTextCount - 1 do
        if GTextSection[i] = c then
        begin
          if (r >= cIntFirstBool) and IntReadsNaN(GTexts[i], cIntDecimal[r - cIntFirstBool],
            cIntThousand[r - cIntFirstBool]) then
          begin
            dummy := cNumDigestStart;
            outcome := IntOutcome(r, GTexts[i], dummy);
            Inc(nanCount);
            k := 0;
            while (k < nanKinds) and (nanOutcomes[k] <> outcome) do
              Inc(k);
            if k = nanKinds then
            begin
              SetLength(nanOutcomes, nanKinds + 1);
              SetLength(nanCounts, nanKinds + 1);
              nanOutcomes[k] := outcome;
              nanCounts[k] := 0;
              Inc(nanKinds);
            end;
            Inc(nanCounts[k]);
            Continue;
          end;
          outcome := IntOutcome(r, GTexts[i], digest);
          Inc(n);
          if n <= 3 then
            first[n] := 'int ' + cIntRoutineNames[r] + ' ' + GTextSections[c] + ' ' + IntToStr(n) + ' [' +
              GTextLines[i] + '] = ' + outcome;
        end;
      NextCase;
      Line('int ' + cIntRoutineNames[r] + ' ' + GTextSections[c] + ' ' + IntToStr(n) + ' ' + NumHex(digest));
      for i := 1 to 3 do
        if i <= n then
          Line(first[i]);
    end;
  NextCase;
  GInfo := True;
  summary := 'int ttb NaN ' + IntToStr(nanCount) + ':';
  for k := 0 to nanKinds - 1 do
  begin
    if k > 0 then
      summary := summary + ';';
    summary := summary + ' ' + nanOutcomes[k] + ' x' + IntToStr(nanCounts[k]);
  end;
  Line(summary);
end;
