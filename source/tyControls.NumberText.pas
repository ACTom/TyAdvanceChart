unit tyControls.NumberText;
{$I tyControls.AdvanceChart.Compiler.inc}
{ tyControls.NumberText -- Free Pascal 3.2.2's own conversions between numbers and their text, ported
  so that both compilers give FPC's digits, FPC's values and FPC's errors: a Double to text and back,
  and the readers of integers and Booleans.

  WHY FPC'S, NOT CORRECTLY ROUNDED ONES. FPC 3.2.2 converts both ways with Grisu1 and no fallback: its
  Str gets the 17th digit one off now and then (all of them still read back), and its Val reads some
  texts one unit in the last place off. On Lazarus the JSON numbers go through FPC's own fpjson, which
  calls these routines and cannot be changed. So the one way for Delphi to compute the numbers Lazarus
  computes is to run FPC's algorithm there too, errors included (the plan's decision 1). The readers of
  integers are FPC's for the same reason: FPC's Val wraps a 64-bit value around into a 32-bit variable,
  takes the prefixes '%' and '&' and a leading tab, and refuses a text over 255 characters; Delphi's
  readers refuse the first three and read the last. Under FPC for x86_64 Windows (Win64, where Extended
  is Double), the target whose code this is, the routines here give the run-time library's results bit
  for bit; tests/test.advchart.numbertext.pas compares them there with the run-time library's on the
  corpus tests/fixtures/numtext-corpus.txt and on 202,892 doubles. On every other target they give the
  same results as on Win64, but for TyFloatToStrG's precision clamp, which follows the target as FPC's
  does (THE PRECISION CLAMP below); and those results are not always that target's run-time library's:
  on i386 and on x86_64 Linux and macOS FPC's library reads and writes through the 80-bit Extended, and
  a 32-bit FPC reads integers in 32 bits (delphi/README.md lists what differs; the test ignores its
  comparisons there). delphi/tests/tyadvchart_num.text.inc and tyadvchart_num.int.inc compare FPC's,
  dcc32's and dcc64's results on the same inputs.

  WHERE EACH PART COMES FROM. Free Pascal 3.2.2's sources, as Lazarus 4.4 ships them, the x86_64-win64
  path (VALREAL_64: ValReal is Double, and Extended is Double too). Ported on 2026-11-30.
  - rtl/inc/flt_conv.inc: the settings that select the code below (lines 132-185: real indefinite NaN,
    sign-less NaN, half rounded up, the aggressive round-up, the error result 0, no SNaN), the Double's
    format profile (lines 228-263: 17 digits, 3 exponent digits) and the names Inf and Nan (265-266).
  - rtl/inc/flt_core.inc: the DIY-FP type (37-57), diy_fp_multiply's 64-bit path (192-289),
    diy_fp_cached_power10's tables and code for 64 bits (375-678), str_real (687-1902) with its local
    routines (gen_digits_32 and _64, round_digits, do_fillchar, try_return_fixed, return_exponential,
    return_special, count_leading_zero, and k_comp's hard-float path at 1504-1540), and val_real
    (1927-2748) with factor_10_inexact, count_leading_zero and match_special.
  - rtl/inc/flt_pack.inc: unpack_float and pack_float for a Double on a little-endian machine (134-162,
    190-220).
  - rtl/inc/sstrings.inc 501-504 (fpc_shortstr_float, what Str compiles to) and astrings.inc 1010-1022
    (fpc_Val_Real_AnsiStr, Val of an AnsiString: over 255 characters code 256, else Val of the
    shortstring, which is val_real at sstrings.inc 1898-1901): TyStrFloat and TyValFloat.
  - rtl/objpas/sysutils/sysstr.inc: TextToFloat (1299-1351) as TryStrToFloat (1371-1374) calls it,
    Trim (624-636) and StrPas (syspch.inc 33-36): TyTextToFloat; FloatToStrFIntl's ffGeneral branch
    (1402-1532, 1696-1697) as FloatToStrF(Value: Double, ...) (1840-1846) and FloatToStr(Value:
    Double, ...) (1729-1735) call it, with its precision clamp maxdigits (1390-1395) as the target has
    it (see THE PRECISION CLAMP below): TyFloatToStrG and TyFloatToStr.
  - rtl/inc/sstrings.inc: InitVal (1086-1141), fpc_Val_SInt_ShortStr (1144-1201) and
    fpc_Val_UInt_Shortstr (1211-1246) as a 64-bit CPU compiles them, where ValSInt is Int64 and ValUInt
    UInt64 (rtl/inc/systemh.inc 333-334). There Val into an Int64 is fpc_Val_SInt_ShortStr with DestSize
    8 and Val into a UInt64 fpc_Val_UInt_Shortstr, the code of fpc_val_int64_shortstr and
    fpc_val_qword_shortstr (1251-1351), which FPC compiles for 32-bit CPUs only. With astrings.inc's
    fpc_Val_UInt_AnsiStr and fpc_Val_SInt_AnsiStr (1043-1070: over 255 characters code 256, else Val of
    the shortstring): TyValInt (DestSize 4, the Int64 cut to the Integer's 32 bits), TyValInt64 and
    TyValUInt64.
  - rtl/objpas/sysutils/sysstr.inc: TryStrToInt (962-967), StrToInt (972-977), StrToInt64 (980-985),
    TryStrToInt64 (988-993), StrToQWord (996-1001) as StrToUInt64 (1003-1006) calls it, TryStrToDWord
    (1015-1020) as TryStrToUInt (1027-1030) calls it, TryStrToQWord (1032-1037) as TryStrToUInt64
    (1039-1042) calls it, and StrToIntDef (1047-1052); rtl/objpas/sysconst.pp line 79 (SInvalidInteger,
    the EConvertError's message): TyTextToInt, TyStrToInt, TyStrToInt64, TyTextToInt64, TyStrToUInt64,
    TyTextToUInt, TyTextToUInt64 and TyStrToIntDef. TryStrToBool with a TFormatSettings (2075-2112),
    with CheckBoolStrs' 'True' and 'False' (2019-2031) and UpCase of an AnsiString (astrings.inc
    1451-1458, which upper-cases each character with sstrings.inc 208-225): TyTextToBool.

  WHAT WAS CHANGED, so that FPC and Delphi compile the same text (2026-11-30): only the Double's path is
  kept, its conditionals resolved, the code for the other types dropped; str_real_iso is not here. A
  shortstring is a string (a Delphi string is UTF-16, and Delphi's shortstring holds ANSI), and FillChar
  into one a loop of characters. qword, dword and longint are UInt64, Cardinal and Integer; val_real's
  error position, a ValSInt, is an Integer, and ValReal is Double. FPC's hi() and lo() of a qword are
  qhi and qlo; its BSRdword and BSRqword intrinsics are written out; UpCase is the ASCII one written
  out. A function's name used for its result is Result; "with Result do" is spelt out; inc(qword,
  int64(shortint)) adds the shortint's two's complement. An integer of the rtl/inc files is the system
  unit's, a SmallInt (rtl/inc/systemh.inc line 110), and here a 32-bit Integer (sysutils' is 32 bits
  already). That matters in one place, str_real's min_width, which gets Str's width cut to 16 bits:
  FloatToStrFIntl passes precision + 7, which wraps around below a precision of -32,775 and from -65,520
  down gives other digits than a 32-bit width would (-65530 gives 6 digits, Low(Integer) 2). So str_real
  keeps SmallInt for min_width and frac_digits, and the general format passes SmallInt(Precision + 7);
  every other integer of that code stays well within 16 bits (positions up to 256, decimal exponents
  within 1,000, binary ones within 3,500). The Double's format profile is two constants. The sysutils
  routines take the separators as parameters instead of a TFormatSettings. Range and overflow checks are
  off for all of it and booleans are evaluated short-circuit, as flt_conv.inc's $Q-,R-,B- has it.

  THE PRECISION CLAMP FOLLOWS THE TARGET. FloatToStrFIntl clamps an ffGeneral precision of -1, or of
  more than maxdigits, to maxdigits, and sysstr.inc sets maxdigits by FPC_HAS_TYPE_EXTENDED: 17 where
  Extended is the x87's 80-bit type, 15 where Extended is Double. Here it is the constant expression
  SizeOf(Extended) > SizeOf(Double), not a conditional: under FPC 3.2.2 that is FPC_HAS_TYPE_EXTENDED
  exactly (Extended is the 80-bit type on i386 and on x86_64 but Win64, and Double everywhere else),
  and Delphi's System unit takes the same test for an 80-bit Extended (it defines EXTENDEDHAS10BYTES
  when SizeOf(Extended) >= 10). So TyFloatToStrG(x, 17, 0), and TyFloatToStrG(x, -1, 3), which is
  Format's %g, give 15 significant digits on FPC for x86_64 Windows, AArch64, ARM and the other targets
  where Extended is Double, and on Delphi for Win64, macOS on ARM, iOS and Android (SizeOf(Extended) is
  8); they give 17 on FPC for i386 (any system) and for x86_64 Linux, macOS and the BSDs, and on Delphi
  for Win32 (10), Linux64 and macOS on Intel (16, holding the 80-bit value): as many digits as FPC's
  FloatToStrF and %g give on that target, or on the FPC target of the same platform (the Delphi sizes
  were read from Delphi 13's compiler for each of its targets). The digits are the port's Str of a
  Double either way; where Extended is the 80-bit type, the target's own RTL works through it and its
  digits now and then differ from these (delphi/README.md has the numbers). FloatToStr asks for 15
  digits and gives 15 everywhere.

  The integer half, ported on 2026-11-30: ValSInt and ValUInt, the types of the value read, are Int64
  and UInt64 under every compiler, as on FPC's 64-bit CPUs (a 32-bit FPC reads a decimal into an Integer
  only up to High(Integer), where a 64-bit one wraps the 64-bit value around); the Code parameters, a
  ValSInt in FPC too, are Integer here, as in the float half (the codes go up to 256); MaxSIntValue +
  ord(negative), which FPC computes in Int64 and wraps to 2^63, is computed in UInt64, and a byte added
  to a UInt64 is typecast to one. InitVal looks for a sign one character past the end of a text of
  spaces and tabs only (FPC reads its shortstring's buffer there, whatever an earlier text left in it,
  and takes a '+' or '-' there for a sign); the port reads nothing there, which is FPC's result for any
  other byte. An 'in' test of a character is written out as comparisons. FPC's sysutils routines keep
  Val's code in a Word; here it stays an Integer, which is the same, as the codes go up to 256.
  TryStrToBool's TrueBoolStrs and FalseBoolStrs are FPC's defaults, 'True' and 'False'; an FPC
  application may change those arrays, and the port does not read them. SInvalidInteger, FPC's message
  text, is a constant here, so a Delphi build raises EConvertError with FPC's message. SysUtils is used
  for EConvertError only; none of its conversions is called here.

  WHAT IS STILL FPC-SPECIFIC IN THE RESULTS. A text's characters are the native string's: under FPC a
  UTF-8 byte, under Delphi a UTF-16 unit. Every character outside ASCII ends the number where it
  stands, so a text that has one is refused under both compilers at the same position; only the
  255-character limit of TyValFloat and of the integer readers (and so of TyTextToFloat and
  TyTextToBool) counts them differently, which can turn such a refusal's code from a position into 256.
  A text of ASCII characters gives the same results. TyTextToBool compares a NaN with 0 as the compiler
  compiles D <> 0.0: under FPC the comparison raises EInvalidOp where invalid operations are not masked
  (FPC's default), as FPC's TryStrToBool does; under Delphi, with the exception masked (its default),
  the result is True (the plan's decision 17).

  THE SWITCHES. The unit includes the chart's tyControls.AdvanceChart.Compiler.inc: FPC compiles it in
  Delphi mode with $MINFPCONSTPREC 64 (a float constant is a Double), dcc with $EXCESSPRECISION OFF.
  When the unit moves to TyControls (the plan's decision 3), it will include that library's settings
  instead, and the comparison with the run-time library (tests/test.advchart.numbertext.pas) and the
  number transcript (delphi/tests/tyadvchart_num.dpr) must be run again with them.

  The licences: flt_conv.inc and flt_core.inc carry the header below, flt_pack.inc is part of the
  same set and carries none; sstrings.inc, astrings.inc, sysstr.inc, syspch.inc and sysconst.pp refer to
  COPYING.FPC, Free Pascal's statement that its run-time library is under the GNU Library General
  Public License with the same exception for linking; THIRD-PARTY-NOTICES.md has the details. }
{
    Copyright (C) 2013 by Max Nazhalov

    This file contains generalized floating point<->ASCII conversion routines.
    It is included by the FLT_CONV.INC after setting-up correct conditional
    definitions, therefore it sholud not be used directly.
    Refer to FLT_CONV.INC for further explanation.

    This library is free software; you can redistribute it and/or modify it
    under the terms of the GNU Library General Public License as published by
    the Free Software Foundation; either version 2 of the License, or (at your
    option) any later version with the following modification:

    As a special exception, the copyright holders of this library give you
    permission to link this library with independent modules to produce an
    executable, regardless of the license terms of these independent modules,
    and to copy and distribute the resulting executable under terms of your
    choice, provided that you also meet, for each linked independent module,
    the terms and conditions of the license of that module. An independent
    module is a module which is not derived from or based on this library.
    If you modify this library, you may extend this exception to your version
    of the library, but you are not obligated to do so. If you do not wish to
    do so, delete this exception statement from your version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
    See the GNU Library General Public License for more details.

    You should have received a copy of the GNU Library General Public License
    along with this library; if not, write to the Free Software Foundation,
    Inc., 51 Franklin Street, Fifth Floor, Boston, MA 02110-1301, USA.

 ****************************************************************************
}
{
    sstrings.inc: This file is part of the Free Pascal run time library.
    Copyright (c) 1999-2000 by the Free Pascal development team

    astrings.inc: This file is part of the Free Pascal run time library.
    Copyright (c) 1999-2000 by Michael Van Canneyt,
    member of the Free Pascal development team.

    sysstr.inc and syspch.inc: Copyright (C) 1997, 1998 Gertjan Schouten

    sysconst.pp: This file is part of the Free Pascal run time library.
    Copyright (c) 2003 by Florian Klaempfl
    member of the Free Pascal development team

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
}
interface

{ The text of FPC's Str(AValue, S): 24 characters, a blank before a value that is not negative, 17
  digits, E, the exponent's sign and three digits ('-1.0000000000000000E+000' for -1, a minus also
  for -0); Nan, +Inf and -Inf right-aligned in 24 characters. }
function TyStrFloat(AValue: Double): string;
{ FPC's Val(AText, AValue, Code) for a Double; returns Code: 0 when the whole text was read, 256 when
  the text is longer than 255 characters (nothing is read then), else the position of the first
  character that could not be read. AValue is left as FPC leaves it: the value read, and +0 when Code
  is not 0. Leading spaces and a sign are allowed, trailing ones are not; Inf, Nan (any case, Nan
  always negative), an empty mantissa ('.', 'e5') and an exponent of any size are accepted. }
function TyValFloat(const AText: string; out AValue: Double): Integer;
{ FPC's TryStrToFloat(AText, AValue, FS) where FS has these two separators: the text up to its first
  #0, refused if it has the thousand separator (unless it is the decimal one) or, with another decimal
  separator, a '.'; its first decimal separator made a '.', its ends trimmed of characters up to ' ',
  then TyValFloat. AValue is left as it was when one of the two separators refuses the text, else it
  is TyValFloat's. }
function TyTextToFloat(const AText: string; out AValue: Double;
  ADecimalSep: Char = '.'; AThousandSep: Char = ','): Boolean;
{ FPC's FloatToStrF(AValue, ffGeneral, APrecision, ADigits) with ADecimalSep for the decimal separator.
  The precision is FPC's: -1, or one over the target's clamp, is the clamp, which is 15 where Extended
  is Double (Win64) and 17 where it is the x87's 80-bit type (Win32, x86_64 Linux and macOS on Intel:
  THE PRECISION CLAMP in the unit's header); and Str gives no fewer than 2 digits (so 0, 1 and most
  negative ones give 2). Str's 17 digits are rounded half up to it; fixed notation, without trailing
  zeros, when the exponent is -5 or more and below the number of digits; else d.dddE-dd, without a
  '+' or leading zeros in the exponent. ADigits plays no part in ffGeneral. FPC's routine also lets
  its thousand separator decide whether a '-' is dropped; that matters only for a thousand separator
  that is one of the digits 1 to 9, which this takes no account of. Format('%g', [x]) is
  TyFloatToStrG(x, -1, 3) (FPC's sysformt.inc). }
function TyFloatToStrG(AValue: Double; APrecision, ADigits: Integer;
  ADecimalSep: Char = '.'): string;
{ FPC's FloatToStr(AValue) with ADecimalSep for the decimal separator: TyFloatToStrG(AValue, 15, 0). }
function TyFloatToStr(AValue: Double; ADecimalSep: Char = '.'): string;

{ FPC's Val(AText, AValue, Code) for an Integer; returns Code: 0 when the number was read up to the end
  or up to a #0 after one of its digits, 256 when the text is longer than 255 characters (nothing is
  read then), else the position of the first character that could not be read. AValue is 0 when Code
  is not 0. Spaces and tabs may lead, then one sign, then '$', 'x', 'X' or '0x' for hexadecimal, '%'
  for binary or '&' for octal; nothing may follow. The value is read in 64 bits, as FPC does on a
  64-bit CPU: a decimal from -2^63 to 2^63 - 1, another base up to 2^64 - 1; AValue gets its low 32
  bits ('4294967295' is -1, '$100000000' is 0). }
function TyValInt(const AText: string; out AValue: Integer): Integer;
{ FPC's Val(AText, AValue, Code) for an Int64: TyValInt's grammar and codes; a decimal from -2^63 to
  2^63 - 1, another base up to 2^64 - 1, whose bits AValue gets ('$FFFFFFFFFFFFFFFF' is -1). }
function TyValInt64(const AText: string; out AValue: Int64): Integer;
{ FPC's Val(AText, AValue, Code) for a UInt64: TyValInt's grammar and codes, but a '-' is refused, even
  in '-0' (the code is then a position after the '-'); any base up to 2^64 - 1. }
function TyValUInt64(const AText: string; out AValue: UInt64): Integer;
{ FPC's TryStrToInt: TyValInt(AText, AValue) = 0. }
function TyTextToInt(const AText: string; out AValue: Integer): Boolean;
{ FPC's TryStrToInt64: TyValInt64(AText, AValue) = 0. }
function TyTextToInt64(const AText: string; out AValue: Int64): Boolean;
{ FPC's TryStrToUInt: TyValUInt64's reading, AValue its low 32 bits ('4294967296' is 0). }
function TyTextToUInt(const AText: string; out AValue: Cardinal): Boolean;
{ FPC's TryStrToUInt64, which is TryStrToQWord: TyValUInt64(AText, AValue) = 0. }
function TyTextToUInt64(const AText: string; out AValue: UInt64): Boolean;
{ FPC's StrToInt: TyValInt's value; where TyValInt's code is not 0 it raises EConvertError with FPC
  3.2.2's message, '"<AText>" is an invalid integer'. }
function TyStrToInt(const AText: string): Integer;
{ FPC's StrToInt64: the same with TyValInt64. }
function TyStrToInt64(const AText: string): Int64;
{ FPC's StrToUInt64, which is StrToQWord: the same with TyValUInt64. }
function TyStrToUInt64(const AText: string): UInt64;
{ FPC's StrToIntDef: TyValInt's value, or ADefault where TyValInt's code is not 0. }
function TyStrToIntDef(const AText: string; ADefault: Integer): Integer;
{ FPC's TryStrToBool(AText, AValue, FS) where FS has these two separators. A number is read first: with
  TyValFloat of AText with 'a' to 'z' upper-cased, and where that fails with TyTextToFloat(AText, ...,
  ADecimalSep, AThousandSep); AValue is then whether the number is not 0. Else the upper-cased text
  'TRUE' gives True and 'FALSE' False (FPC's default TrueBoolStrs and FalseBoolStrs), and any other
  text gives False, with AValue left as it was. A NaN is compared with 0 as the compiler compiles it:
  FPC raises EInvalidOp where invalid operations are not masked (its default), as its own TryStrToBool
  does; Delphi, with the exception masked, gives True. }
function TyTextToBool(const AText: string; out AValue: Boolean;
  ADecimalSep: Char = '.'; AThousandSep: Char = ','): Boolean;

implementation

uses
  SysUtils;

{ flt_conv.inc line 123: the code below relies on short-circuit evaluation }
{$B-}
{$I tyControls.AdvanceChart.ChecksOff.inc}

{ ---- Replacements for FPC's intrinsics (2026-11-30) ---- }

{ FPC's hi() of a qword }
function qhi(const x: UInt64): Cardinal; inline;
begin
    Result := Cardinal(x shr 32);
end;

{ FPC's lo() of a qword }
function qlo(const x: UInt64): Cardinal; inline;
begin
    Result := Cardinal(x and $FFFFFFFF);
end;

{ FPC's BSRdword: the index of the highest set bit; 255 for nought }
function BSRdword(x: Cardinal): Integer;
begin
    if x = 0 then
        Exit(255);
    Result := 31;
    while x and $80000000 = 0 do
    begin
        x := x shl 1;
        Dec(Result);
    end;
end;

{ FPC's BSRqword: the index of the highest set bit; 255 for nought }
function BSRqword(x: UInt64): Integer;
begin
    if x = 0 then
        Exit(255);
    Result := 63;
    while x and UInt64($8000000000000000) = 0 do
    begin
        x := x shl 1;
        Dec(Result);
    end;
end;

{ FPC's UpCase of a Char: 'a' to 'z' upper-cased, any other character as it is }
function upcase_ascii(c: Char): Char;
begin
    if (c >= 'a') and (c <= 'z') then
        Result := Chr(Ord(c) - 32)
    else
        Result := c;
end;

{ ---- flt_conv.inc lines 228-266: the Double's format profile and the names of the specials ---- }

const
    // float_format[ RT_S64REAL ]: number of mantissa digits, number of exponent digits
    C_S64_DIG_MANTISSA = 17;
    C_S64_DIG_EXP10 = 3;

    C_STR_INF  = 'Inf';
    C_STR_QNAN = 'Nan';

    // flt_core.inc line 744: the minimal width Str(x, s) passes, "the one used internally by FPC"
    C_STR_NO_MIN_WIDTH = -32767;

{ ---- flt_core.inc lines 37-57: the DIY-FP type, its 64-bit fields ---- }

type
    // "Do-It-Yourself Floating Point" structure
    TDIY_FP = record
        f : UInt64;
        e : Integer;
    end;

    TDIY_FP_Power_of_10 = record
        c : TDIY_FP;
        e10 : Integer;
    end;

{ ---- flt_core.inc lines 192-289: diy_fp_multiply, the 64-bit path ---- }

(****************************************************************************
 * diy_fp_multiply
 *
 * "Do-It-Yourself Floating Point" multiplication routine
 *
 * Simplified implementation:
 *  > restricted input:
 *     - both operands should be normalized
 *  > relaxed output:
 *     - rounding is simple [half is rounded-up]
 *     - normalization is optional and performed at the very end if requested
 *       [at most 1 shift required since both multipliers are normalized]
 *
 * Used by:
 *   [all] float<->ASCII
 *   [>32] diy_fp_cached_power10
 *
 ****************************************************************************)
function diy_fp_multiply( const x, y: TDIY_FP; normalize: boolean ): TDIY_FP;
const
    C_1_SHL_31 = Cardinal($80000000);

(*-------------------------------------------------------
 | u32_mul_u32_to_u64 [local]
 |
 | Local routine of the "diy_fp_multiply"; common to float64..float128:
 |     uint32 * uint32 -> uint64
 |
 *-------------------------------------------------------*)
function u32_mul_u32_to_u64( const a, b: Cardinal ): UInt64;
begin
    // it seems this pattern is very tightly optimized by FPC at least for i386
    Result := UInt64( a ) * b;
end;

//***************** 64-bit *********************
var
    a, b, c, d: Cardinal;
    ac, bc, ad, bd, t1: UInt64;
begin
    a := qhi( x.f ); b := qlo( x.f );
    c := qhi( y.f ); d := qlo( y.f );
    ac := u32_mul_u32_to_u64( a, c );
    bc := u32_mul_u32_to_u64( b, c );
    ad := u32_mul_u32_to_u64( a, d );
    bd := u32_mul_u32_to_u64( b, d );
    t1 := UInt64( C_1_SHL_31 ) // round
        + qhi( bd ) + qlo( bc ) + qlo( ad );
    Result.f := ac + qhi( ad ) + qhi( bc ) + qhi( t1 );
    Result.e := x.e + y.e + 64;
    if normalize then
    begin
        if ( qhi( Result.f ) and C_1_SHL_31 = 0 ) then
        begin
            inc( Result.f, Result.f );
            dec( Result.e );
        end;
    end;
end;

{ ---- flt_core.inc lines 375-678: diy_fp_cached_power10, the 64-bit tables and the common code ---- }

(****************************************************************************
 * diy_fp_cached_power10
 *
 * The main purpose of this routine is to return normalized correctly rounded
 * DIY-floating-point approximation of the power of 10, which has to be used
 * by the Grisu1 as a scaling factor, intended to shift a binary exponent of
 * the original number into selected [ alpha .. gamma ] range.
 *
 * This routine is also usable as a helper during ASCII -> float conversion,
 * so the range of cached powers is slightly extended beyond the requirements
 * of the Grisu1.
 *
 * Used by:
 *   [all] float<->ASCII
 *
 ****************************************************************************)
procedure diy_fp_cached_power10( exp10: integer; out factor: TDIY_FP_Power_of_10 );
const
    // alpha =-61; gamma = 0
    // full cache: 1E-450 .. 1E+432, step = 1E+18
    // sparse = 1/10
    C_PWR10_DELTA = 18;
    C_PWR10_COUNT = 50;
    base: array [ 0 .. 9 ] of TDIY_FP_Power_of_10 = (
        ( c: ( f: UInt64($825ECC24C8737830); e: -362 ); e10:  -90 ),
        ( c: ( f: UInt64($E2280B6C20DD5232); e: -303 ); e10:  -72 ),
        ( c: ( f: UInt64($C428D05AA4751E4D); e: -243 ); e10:  -54 ),
        ( c: ( f: UInt64($AA242499697392D3); e: -183 ); e10:  -36 ),
        ( c: ( f: UInt64($9392EE8E921D5D07); e: -123 ); e10:  -18 ),
        ( c: ( f: UInt64($8000000000000000); e:  -63 ); e10:    0 ),
        ( c: ( f: UInt64($DE0B6B3A76400000); e:   -4 ); e10:   18 ),
        ( c: ( f: UInt64($C097CE7BC90715B3); e:   56 ); e10:   36 ),
        ( c: ( f: UInt64($A70C3C40A64E6C52); e:  116 ); e10:   54 ),
        ( c: ( f: UInt64($90E40FBEEA1D3A4B); e:  176 ); e10:   72 )
    );
    factor_plus: array [ 0 .. 1 ] of TDIY_FP_Power_of_10 = (
        ( c: ( f: UInt64($F6C69A72A3989F5C); e:   534 ); e10:  180 ),
        ( c: ( f: UInt64($EDE24AE798EC8284); e:  1132 ); e10:  360 )
    );
    factor_minus: array [ 0 .. 1 ] of TDIY_FP_Power_of_10 = (
        ( c: ( f: UInt64($84C8D4DFD2C63F3B); e:  -661 ); e10: -180 ),
        ( c: ( f: UInt64($89BF722840327F82); e: -1259 ); e10: -360 )
    );
    corrector: array [ 0 .. C_PWR10_COUNT - 1 ] of shortint = (
    // extra mantissa correction [ulp; signed]
        0,  0,  0,  0,  1,  0,  0,  0,  1, -1,
        0,  1,  1,  1, -1,  0,  0,  1,  0, -1,
        0,  0,  0,  0,  0,  0,  0,  0,  0,  0,
       -1,  0,  0, -1,  0,  0,  0,  0,  0, -1,
        0,  0,  0,  0,  1,  0,  0,  0, -1,  0
    );
var
    i, xmul, inod, min10: integer;
    A: TDIY_FP_Power_of_10;
    cx: shortint;
begin
    // find non-sparse index
    min10 := base [ low( base ) ].e10 + factor_minus[ high( factor_minus ) ].e10;
    if ( exp10 <= min10 ) then
        i := 0
    else
    begin
        i := ( exp10 - min10 ) div C_PWR10_DELTA;
        if ( i * C_PWR10_DELTA + min10 <> exp10 ) then
            inc( i ); // round-up
        if ( i > C_PWR10_COUNT - 1 ) then
            i := C_PWR10_COUNT - 1;
    end;
    // generate result
    inod := i mod length( base );
    xmul := ( i div length( base ) ) - length( factor_minus );
    if ( xmul = 0 ) then
    begin
        // base
        factor := base[ inod ];
        exit;
    end;
    // surrogate
    A := base[ inod ];
    if ( xmul > 0 ) then
    begin
        dec( xmul );
        factor.e10 := A.e10 + factor_plus[ xmul ].e10;
        if ( A.e10 <> 0 ) then
            factor.c := diy_fp_multiply( A.c, factor_plus[ xmul ].c, TRUE )
        else
        begin
            // exact
            factor.c := factor_plus[ xmul ].c;
            exit;
        end;
    end
    else
    begin
        xmul := - ( xmul + 1 );
        factor.e10 := A.e10 + factor_minus[ xmul ].e10;
        if ( A.e10 <> 0 ) then
            factor.c := diy_fp_multiply( A.c, factor_minus[ xmul ].c, TRUE )
        else
        begin
            // exact
            factor.c := factor_minus[ xmul ].c;
            exit;
        end;
    end;
    // adjust mantissa
    cx := corrector[ i ];
    if ( cx <> 0 ) then
        factor.c.f := factor.c.f + UInt64( Int64( cx ) );
end;

(*==========================================================================*
 *                                                                          *
 *                              Float -> ASCII                              *
 *                                                                          *
 *==========================================================================*)

{ ---- flt_core.inc lines 687-1902: str_real, with flt_pack.inc's unpack_float (lines 134-162) ---- }

// min_width and frac_digits are integers of FPC's system unit, SmallInt: a width arrives cut to 16 bits
procedure str_real( min_width, frac_digits: SmallInt; const v: Double; out str: string );

// flt_pack.inc: double; format [MSB]: 1 sign bit, 11 bit exponent, 52 bit mantissa
function unpack_float( const f: Double; out minus: boolean ): TDIY_FP;
type
    TSplitFloat = packed record
      case byte of
        0: ( f: Double );
        1: ( b: array [ 0 .. 7 ] of byte );
        2: ( w: array [ 0 .. 3 ] of word );
        3: ( d: array [ 0 .. 1 ] of Cardinal );
        4: ( l: UInt64 );
    end;
var
    doublebits: TSplitFloat;
begin
    doublebits.f := f;
    minus := ( doublebits.b[7] and $80 <> 0 );
    Result.e := ( doublebits.w[3] shr 4 ) and $7FF;
    Result.f := doublebits.l and $000FFFFFFFFFFFFF;
end;

const
    C_FRAC2_BITS  = 52;
    C_EXP2_BIAS   = 1023;
    C_DIY_FP_Q    = 64;
    C_GRISU_ALPHA =-61;
    C_GRISU_GAMMA = 0;

(****************************************************************************)
    // handy const
    C_EXP2_SPECIAL = C_EXP2_BIAS * 2 + 1;
    C_MANT2_INTEGER = UInt64(1) shl C_FRAC2_BITS;

    C_MAX_WIDTH = 255; // shortstring

    C_NO_MIN_WIDTH = C_STR_NO_MIN_WIDTH; // this value is the one used internally by FPC

type
    TAsciiDigits = array [ 0 .. 39 ] of byte;

(*-------------------------------------------------------
 | gen_digits_32 [local]
 | gen_digits_64 [local] (used only for float64..float128 -> ASCII)
 |
 | These routines perform conversion of 32-bit/64-bit unsigned integer
 | to the sequence of byte-sized decimal digits.
 |
 *-------------------------------------------------------*)
function gen_digits_32( var buf: TAsciiDigits; pos: integer; x: Cardinal; pad_9zero: boolean = false ): integer;
const
    digits: array [ 0 .. 9 ] of Cardinal = (
              0,
             10,
            100,
           1000,
          10000,
         100000,
        1000000,
       10000000,
      100000000,
     1000000000
    );
var
    n: integer;
    m, z: Cardinal;
begin
    // Calculate amount of digits
    if ( x = 0 ) then
        // emit nothing if padding is not required
        n := 0
    else
    begin
        n :=( ( BSRdword( x ) + 1 ) * 1233 ) shr 12;
        if ( x >= digits[ n ] ) then
            inc( n );
    end;
    if pad_9zero and ( n < 9 ) then
        n := 9;
    Result := n;
    // Emit digits
    m := x;
    while ( n > 0 ) do
    begin
        dec( n );
        if ( m <> 0 ) then
        begin
            z := m div 10;
            buf[ pos + n ] := m - z * 10;
            m := z;
        end
        else
            buf[ pos + n ] := 0;
    end;
end;

function gen_digits_64( var buf: TAsciiDigits; pos: integer; const x: UInt64; pad_19zero: boolean = false ): integer;
var
    n_digits: integer;
    temp: UInt64;
    splitl, splitm, splith: Cardinal;
begin
    // Split X into 3 unsigned 32-bit integers; lower two should be less than 10 digits long
    if ( x < 1000000000 ) then
    begin
        splith := 0;
        splitm := 0;
        splitl := x;
    end
    else
    begin
        temp := x div 1000000000;
        splitl := x - temp * 1000000000;
        if ( temp < 1000000000 ) then
        begin
            splith := 0;
            splitm := temp;
        end
        else
        begin
            splith := temp div 1000000000;
            splitm := qlo( temp ) - splith * 1000000000;
        end;
    end;
    // Generate digits
    n_digits := gen_digits_32( buf, pos, splith, false );
    if pad_19zero and ( n_digits = 0 ) then
    begin
        // at most 18 digits expected from splitm and splitl, so add one more
        buf[ pos ] := 0;
        n_digits := 1;
    end;
    inc( n_digits, gen_digits_32( buf, pos + n_digits, splitm, n_digits <> 0 ) );
    inc( n_digits, gen_digits_32( buf, pos + n_digits, splitl, n_digits <> 0 ) );
    Result := n_digits;
end;

(*-------------------------------------------------------
 | round_digits [local]
 |
 | Performs digit sequence rounding, returns decimal point correction.
 |
 *-------------------------------------------------------*)
function round_digits( var buf: TAsciiDigits; var n_current: integer; n_max: integer; half_round_to_even: boolean = true ): integer;
var
    n: integer;
    dig_round, dig_sticky: byte;
    i: integer;
begin
    Result := 0;
    n := n_current;
    n_current := n_max;
    // Get round digit
    dig_round := buf[n_max];
    // Detect if rounding-up the second last digit turns the "dig_round"
    // into "5"; also make sure we have at least 1 digit between "dig_round"
    // and the second last.
    if not half_round_to_even then
        if ( dig_round = 4 ) and ( n_max < n - 3 ) then
            if ( buf[ n - 2 ] >= 8 ) then // somewhat arbitrary..
            begin
                // check for only "9" are in between
                i := n - 2;
                repeat
                    dec( i );
                until ( i = n_max ) or ( buf[i] <> 9 );
                if ( i = n_max ) then
                    // force round-up
                    dig_round := 9; // any value ">=5"
            end;
    if ( dig_round < 5 ) then
        exit;
    // Handle "round half to even" case
    if ( dig_round = 5 ) and half_round_to_even and ( ( n_max = 0 ) or ( buf[ n_max - 1 ] and 1 = 0 ) ) then
    begin
        // even and a half: check if exactly the half
        dig_sticky := 0;
        while ( n > n_max + 1 ) and ( dig_sticky = 0 ) do
        begin
            dec( n );
            dig_sticky := buf[n];
        end;
        if ( dig_sticky = 0 ) then
            exit; // exactly a half -> no rounding is required
    end;
    // Round-up
    while ( n_max > 0 ) do
    begin
        dec( n_max );
        inc( buf[n_max] );
        if ( buf[n_max] < 10 ) then
        begin
            // no more overflow: stop now
            n_current := n_max + 1;
            exit;
        end;
        // continue rounding
    end;
    // Overflow out of the 1st digit, all n_max digits became 0
    buf[0] := 1;
    n_current := 1;
    Result := 1;
end;

(*-------------------------------------------------------
 | do_fillchar [local]
 |
 | Fills string region with certain character.
 |
 *-------------------------------------------------------*)
procedure do_fillchar( var str: string; pos, count: integer; c: Char );
var
    k: integer;
begin
    // FPC fills the shortstring's bytes with fillchar; a string's characters are filled one by one
    for k := pos to pos + count - 1 do
        str[k] := c;
end;

(*-------------------------------------------------------
 | try_return_fixed [local]
 |
 | This routine tries to format the number in the fixed-point representation.
 | If the resulting string is estimated to be too long to fit into shortstring,
 | routine returns FALSE giving the caller a chance to return the exponential
 | representation.
 | Otherwise, it returns TRUE.
 |
 | Not implemented [and why to do it at all?]:
 |     Here also a good place to limit the fixed point formatting by exponent
 |     range, falling back to exponential notation (just return FALSE).
 |
 *-------------------------------------------------------*)
function try_return_fixed( out str: string; minus: boolean; const digits: TAsciiDigits; n_digits_have, fixed_dot_pos, min_width, frac_digits: integer ): boolean;
var
    rounded: boolean;
    temp_round: TAsciiDigits;
    i, j, len, cut_digits_at: integer;
    n_spaces, n_spaces_max, n_before_dot, n_before_dot_pad0, n_after_dot_pad0, n_after_dot, n_tail_pad0: integer;
begin
    Result := false;
    // Round digits if necessary
    rounded := false;
    cut_digits_at := fixed_dot_pos + frac_digits;
    if ( cut_digits_at < 0 ) then
        // zero
        n_digits_have := 0
    else
    if ( cut_digits_at < n_digits_have ) then
    begin
        // round digits
        if ( n_digits_have > 0 ) then
            move( digits, temp_round, n_digits_have * sizeof( digits[0] ) );
        inc( fixed_dot_pos, round_digits( temp_round, n_digits_have, cut_digits_at, false ) );
        rounded := true;
    end;
    // Before dot: digits, pad0
    if ( fixed_dot_pos <= 0 ) or ( n_digits_have = 0 ) then
    begin
        n_before_dot := 0;
        n_before_dot_pad0 := 1;
    end
    else
    if ( fixed_dot_pos > n_digits_have ) then
    begin
        n_before_dot := n_digits_have;
        n_before_dot_pad0 := fixed_dot_pos - n_digits_have;
    end
    else
    begin
        n_before_dot := fixed_dot_pos;
        n_before_dot_pad0 := 0;
    end;
    // After dot: pad0, digits, pad0
    if ( fixed_dot_pos < 0 ) then
        n_after_dot_pad0 := - fixed_dot_pos
    else
        n_after_dot_pad0 := 0;
    if ( n_after_dot_pad0 > frac_digits ) then
        n_after_dot_pad0 := frac_digits;
    n_after_dot := n_digits_have - n_before_dot;
    n_tail_pad0 := frac_digits - n_after_dot - n_after_dot_pad0;
    // Estimate string length
    len := ord( minus ) + n_before_dot + n_before_dot_pad0;
    if ( frac_digits > 0 ) then
        inc( len, n_after_dot_pad0 + n_after_dot + n_tail_pad0 + 1 );
    n_spaces_max := C_MAX_WIDTH - len;
    if ( n_spaces_max < 0 ) then
        exit;
    // Calculate space-padding length
    n_spaces := min_width - len;
    if ( n_spaces > n_spaces_max ) then
        n_spaces := n_spaces_max;
    if ( n_spaces > 0 ) then
        inc( len, n_spaces );
    // Allocate storage
    SetLength( str, len );
    i := 1;
    // Leading spaces
    if ( n_spaces > 0 ) then
    begin
        do_fillchar( str, i, n_spaces, ' ' );
        inc( i, n_spaces );
    end;
    // Sign
    if minus then
    begin
        str[i] := '-';
        inc( i );
    end;
    // Integer significant digits
    j := 0;
    if rounded then
        while ( n_before_dot > 0 ) do
        begin
            str[i] := Chr( temp_round[j] + ord('0') );
            inc( i );
            inc( j );
            dec( n_before_dot );
        end
    else
        while ( n_before_dot > 0 ) do
        begin
            str[i] := Chr( digits[j] + ord('0') );
            inc( i );
            inc( j );
            dec( n_before_dot );
        end;
    // Integer 0-padding
    if ( n_before_dot_pad0 > 0 ) then
    begin
        do_fillchar( str, i, n_before_dot_pad0, '0' );
        inc( i, n_before_dot_pad0 );
    end;
    //
    if ( frac_digits <> 0 ) then
    begin
        // Dot
        str[i] := '.';
        inc( i );
        // Pre-fraction 0-padding
        if ( n_after_dot_pad0 > 0 ) then
        begin
            do_fillchar( str, i, n_after_dot_pad0, '0' );
            inc( i, n_after_dot_pad0 );
        end;
        // Fraction significant digits
        if rounded then
            while ( n_after_dot > 0 ) do
            begin
                str[i] := Chr( temp_round[j] + ord('0') );
                inc( i );
                inc( j );
                dec( n_after_dot );
            end
        else
            while ( n_after_dot > 0 ) do
            begin
                str[i] := Chr( digits[j] + ord('0') );
                inc( i );
                inc( j );
                dec( n_after_dot );
            end;
        // Tail 0-padding
        if ( n_tail_pad0 > 0 ) then
            do_fillchar( str, i, n_tail_pad0, '0' );
    end;
    //
    Result := true
end;

(*-------------------------------------------------------
 | return_exponential [local]
 |
 | Formats the number in the exponential representation.
 |
 *-------------------------------------------------------*)
procedure return_exponential( out str: string; minus: boolean; const digits: TAsciiDigits; n_digits_have, n_digits_req, d_exp, n_digits_exp, min_width: integer );
var
    e_minus: boolean;
    i, j, len, n_exp, n_spaces, n_spaces_max: integer;
    buf_exp: TAsciiDigits;
begin
    // Prepare exponent
    e_minus := ( d_exp < 0 );
    if e_minus then
        d_exp := - d_exp;
    n_exp := gen_digits_32( buf_exp, 0, d_exp, false );
    if ( n_exp <= n_digits_exp ) then
        len := n_digits_exp
    else
        len := n_exp;
    // Estimate string length
    inc( len, 1{sign} + n_digits_req + 1{E} + 1{E-sign} );
    if ( n_digits_req > 1 ) then
        inc( len ); // dot
    // Calculate space-padding length
    n_spaces_max := C_MAX_WIDTH - len;
    n_spaces := min_width - len;
    if ( n_spaces > n_spaces_max ) then
        n_spaces := n_spaces_max;
    if ( n_spaces > 0 ) then
        inc( len, n_spaces );
    // Allocate storage
    SetLength( str, len );
    i := 1;
    // Leading spaces
    if ( n_spaces > 0 ) then
    begin
        do_fillchar( str, i, n_spaces, ' ' );
        inc( i, n_spaces );
    end;
    // Sign
    if minus then
        str[i] := '-'
    else
        str[i] := ' ';
    inc( i );
    // Integer part
    if ( n_digits_have > 0 ) then
        str[i] := Chr( digits[0] + ord('0') )
    else
        str[i] := '0';
    inc( i );
    // Dot
    if ( n_digits_req > 1 ) then
    begin
        str[i] := '.';
        inc( i );
    end;
    // Fraction significant digits
    j := 1;
    while ( j < n_digits_have ) and ( j < n_digits_req ) do
    begin
        str[i] := Chr( digits[j] + ord('0') );
        inc( i );
        inc( j );
    end;
    // Fraction 0-padding
    j := n_digits_req - j;
    if ( j > 0 ) then
    begin
        do_fillchar( str, i, j, '0' );
        inc( i, j );
    end;
    // Exponent designator
    str[i] := 'E';
    inc( i );
    // Exponent sign
    if e_minus then
        str[i] := '-'
    else
        str[i] := '+';
    inc( i );
    // Exponent 0-padding
    j := n_digits_exp - n_exp;
    if ( j > 0 ) then
    begin
        do_fillchar( str, i, j, '0' );
        inc( i, j );
    end;
    // Exponent digits
    for j := 0 to n_exp - 1 do
    begin
        str[i] := Chr( buf_exp[j] + ord('0') );
        inc( i );
    end;
end;

(*-------------------------------------------------------
 | return_special [local]
 |
 | This routine formats one of special results.
 |
 *-------------------------------------------------------*)
procedure return_special( out str: string; sign: integer; const spec: string; min_width: integer );
var
    i, slen, len, n_spaces, n_spaces_max: integer;
begin
    slen := length(spec);
    if ( sign = 0 ) then
        len := slen
    else
        len := slen + 1;
    n_spaces_max := C_MAX_WIDTH - len;
    // Calculate space-padding length
    n_spaces := min_width - len;
    if ( n_spaces > n_spaces_max ) then
        n_spaces := n_spaces_max;
    if ( n_spaces > 0 ) then
        inc( len, n_spaces );
    // Allocate storage
    SetLength( str, len );
    i := 1;
    // Leading spaces
    if ( n_spaces > 0 ) then
    begin
        do_fillchar( str, i, n_spaces, ' ' );
        inc( i, n_spaces );
    end;
    // Sign
    if ( sign <> 0 ) then
    begin
        if ( sign > 0 ) then
            str[i] := '+'
        else
            str[i] := '-';
        inc( i );
    end;
    // Special
    while slen>0 do
      begin
        str[i+slen-1] := spec[slen];
        dec(slen);
      end;
end;

(*-------------------------------------------------------
 | count_leading_zero [local]
 |
 | Counts number of 0-bits at most significant bit position.
 |
 *-------------------------------------------------------*)
function count_leading_zero( const X: UInt64 ): integer;
begin
    Result := 63 - BSRqword( X );
end;

(*-------------------------------------------------------
 | k_comp [local]
 |
 | Calculates the exp10 of a factor required to bring the binary exponent
 | of the original number into selected [ alpha .. gamma ] range:
 |     result := ceiling[ ( alpha - e ) * log10(2) ]
 |
 *-------------------------------------------------------*)
function k_comp( e, alpha{, gamma}: integer ): integer;
///////////////
//
// HardFloat implementation
//
// If available, use double math for all types >VALREAL_32
var
    dexp: double;
const
    // log10(2): FPC's literal 0.301029995663981195213738894724493027 as the bits of the Double that
    // FPC for x86_64 and for i386, dcc32 and dcc64 all read it as, so that no compiler reads a decimal
    D_LOG10_2_BITS: UInt64 = UInt64($3FD34413509F79FF);
var
    x, n: integer;
begin
    x := alpha - e;
    dexp := x * PDouble(@D_LOG10_2_BITS)^;
    // ceil( dexp )
    n := trunc( dexp );
    if ( x > 0 ) then
        if ( dexp <> n ) then
            inc( n ); // round-up
    Result := n;
end;

(****************************************************************************)
var
    w, D: TDIY_FP;
    c_mk: TDIY_FP_Power_of_10;
    n, mk, dot_pos, n_digits_exp, n_digits_need, n_digits_have: integer;
    n_digits_req, n_digits_sci: integer;
    minus: boolean;
    fl, one_maskl: UInt64;
    one_e: integer;
    one_mask, f: Cardinal;
    buf: TAsciiDigits;
begin
    // Limit parameters
    if ( frac_digits > 216 ) then
        frac_digits := 216; // Delphi compatible
    if ( min_width <= C_NO_MIN_WIDTH ) then
        min_width := -1 // no minimal width
    else
        if ( min_width < 0 ) then
            min_width := 0 // minimal width is as short as possible
        else
            if ( min_width > C_MAX_WIDTH ) then
                min_width := C_MAX_WIDTH;

    // Format profile: select "n_digits_need" and "n_digits_exp"
    n_digits_req := C_S64_DIG_MANTISSA;
    n_digits_exp := C_S64_DIG_EXP10;
    // number of digits to be calculated by Grisu
    n_digits_need := C_S64_DIG_MANTISSA;
    if ( n_digits_req < n_digits_need ) then
        n_digits_need := n_digits_req;
    // number of mantissa digits to be printed in exponential notation
    if ( min_width < 0 ) then
        n_digits_sci := n_digits_req
    else
    begin
        n_digits_sci := min_width - 1{sign} - 1{dot} - 1{E} - 1{E-sign} - n_digits_exp;
        if ( n_digits_sci < 2 ) then
            n_digits_sci := 2; // at least 2 digits
        if ( n_digits_sci > n_digits_req ) then
            n_digits_sci := n_digits_req; // at most requested by real_type
    end;

    // Float -> DIY_FP
    w := unpack_float( v, minus );

    // Handle Zero
    if ( w.e = 0 ) and ( w.f = 0 ) then
    begin
        buf[0] := 0; // to avoid "warning: uninitialized"
        if ( frac_digits >= 0 ) then
            if try_return_fixed( str, minus, buf, 0, 1, min_width, frac_digits ) then
                exit;
        return_exponential( str, minus, buf, 0, n_digits_sci, 0, n_digits_exp, min_width );
        exit;
    end;

    // Handle specials
    if ( w.e = C_EXP2_SPECIAL ) then
    begin
        if ( min_width < 0 ) then
            // backward compat..
            min_width := C_S64_DIG_MANTISSA + C_S64_DIG_EXP10 + 4;
        n := 1 - ord(minus) * 2; // default special sign [-1|+1]
        if ( w.f = 0 ) then
        begin
           // Inf
           return_special( str, n, C_STR_INF, min_width );
        end
        else
        begin
           // NaN [also pseudo-NaN, pseudo-Inf, non-normal for floatx80]
           // GRISU1_F2A_NAN_SIGNLESS
           n := 0;
           return_special( str, n, C_STR_QNAN, min_width );
        end;
        exit;
    end;

    // Handle denormals
    if ( w.e <> 0 ) then
    begin
        // normal
        w.f := w.f or C_MANT2_INTEGER;
        n := C_DIY_FP_Q - C_FRAC2_BITS - 1;
    end
    else
    begin
        // denormal
        n := count_leading_zero( w.f );
        inc( w.e );
    end;

    // Final normalization
    w.f := w.f shl n;
    dec( w.e, C_EXP2_BIAS + n + C_FRAC2_BITS );

    //
    // 1. Find the normalized "c_mk = f_c * 2^e_c" such that "alpha <= e_c + e_w + q <= gamma"
    // 2. Define "V = D * 10^k": multiply the input number by "c_mk", do not normalize to land into [ alpha .. gamma ]
    // 3. Generate digits ( n_digits_need + "round" )
    //

    if ( C_GRISU_ALPHA <= w.e ) and ( w.e <= C_GRISU_GAMMA ) then
    begin
        // no scaling required
        D := w;
        c_mk.e10 := 0;
    end
    else
    begin
        mk := k_comp( w.e, C_GRISU_ALPHA{, C_GRISU_GAMMA} );
        diy_fp_cached_power10( mk, c_mk );
        // Let "D = f_D * 2^e_D := w (*) c_mk"
        if c_mk.e10 = 0 then
            D := w
        else
            D := diy_fp_multiply( w, c_mk.c, FALSE );
    end;

    // Generate digits: integer part
    n_digits_have := gen_digits_64( buf, 0, D.f shr ( - D.e ) );
    dot_pos := n_digits_have;

    // Generate digits: fractional part
    f := 0; // "sticky" digit
    if ( D.e < 0 ) then
    repeat
        // MOD by ONE
        one_e := D.e;
        one_maskl := UInt64( 1 ) shl ( - D.e ) - 1;
        fl := D.f and one_maskl;

        // 64-bit loop
        while ( one_e < -29 ) and ( n_digits_have < n_digits_need + 1 ) and ( fl <> 0 ) do
        begin
            // f := f * 5;
            inc( fl, fl shl 2 );
            // one := one / 2
            one_maskl := one_maskl shr 1;
            inc( one_e );
            // DIV by one
            buf[ n_digits_have ] := fl shr ( - one_e );
            // MOD by one
            fl := fl and one_maskl;
            // next
            inc( n_digits_have );
        end;
        if ( n_digits_have >= n_digits_need + 1 ) then
        begin
            // only "sticky" digit remains
            f := ord( fl <> 0 );
            break;
        end;
        one_mask := qlo( one_maskl );
        f := qlo( fl );

        // 32-bit loop
        while ( n_digits_have < n_digits_need + 1 ) and ( f <> 0 ) do
        begin
            // f := f * 5;
            inc( f, f shl 2 );
            // one := one / 2
            one_mask := one_mask shr 1;
            inc( one_e );
            // DIV by one
            buf[ n_digits_have ] := f shr ( - one_e );
            // MOD by one
            f := f and one_mask;
            // next
            inc( n_digits_have );
        end;
    until true;

    // Append "sticky" digit if any
    if ( f <> 0 ) and ( n_digits_have >= n_digits_need + 1 ) then
    begin
        // single "<>0" digit is enough
        n_digits_have := n_digits_need + 2;
        buf[ n_digits_need + 1 ] := 1;
    end;

    // Round to n_digits_need using "roundTiesToEven"
    if ( n_digits_have > n_digits_need ) then
        inc( dot_pos, round_digits( buf, n_digits_have, n_digits_need ) );

    // Generate output
    if ( frac_digits >= 0 ) then
        if try_return_fixed( str, minus, buf, n_digits_have, dot_pos - c_mk.e10, min_width, frac_digits ) then
            exit;
    if ( n_digits_have > n_digits_sci ) then
        inc( dot_pos, round_digits( buf, n_digits_have, n_digits_sci, false ) );
    return_exponential( str, minus, buf, n_digits_have, n_digits_sci, dot_pos - c_mk.e10 - 1, n_digits_exp, min_width );
end;

(*==========================================================================*
 *                                                                          *
 *                              ASCII -> Float                              *
 *                                                                          *
 *==========================================================================*)

{ ---- flt_core.inc lines 1927-2748: val_real, with flt_pack.inc's pack_float (lines 190-220) ---- }

function val_real( const src: string; out err_pos: Integer ): Double;

// flt_pack.inc: double; format [MSB]: 1 sign bit, 11 bit exponent, 52 bit mantissa
procedure pack_float( out f: Double; minus: boolean; exp: integer; const m: UInt64 );
type
    TSplitFloat = packed record
      case byte of
        0: ( f: Double );
        1: ( b: array [ 0 .. 7 ] of byte );
        2: ( w: array [ 0 .. 3 ] of word );
        3: ( d: array [ 0 .. 1 ] of Cardinal );
        4: ( l: UInt64 );
    end;
var
    doublebits: TSplitFloat;
begin
    doublebits.l := m;
    doublebits.w[3] := doublebits.w[3] + ( exp and $7FF ) shl 4;
    if minus then
        doublebits.b[7] := doublebits.b[7] or $80;
    f := doublebits.f;
end;

{ NOTE: C_MAX_DIGITS_ACCEPTED should fit into unsigned integer which forms DIY_FP }
const
    C_MAX_DIGITS_ACCEPTED = 19;
    C_EXP10_OVER = 1000;
    C_DIY_FP_Q   = 64;
    C_FRAC2_BITS = 52;
    C_EXP2_BIAS  = 1023;

(****************************************************************************)
    // handy const
    C_EXP2_SPECIAL   = C_EXP2_BIAS * 2 + 1;
    C_DIY_SHR_TO_FLT = C_DIY_FP_Q - 1 - C_FRAC2_BITS;
    C_DIY_EXP_TO_FLT = C_DIY_FP_Q - 1 + C_EXP2_BIAS;
    C_DIY_ROUND_BIT  = 1 shl ( C_DIY_SHR_TO_FLT - 1 );
    C_DIY_ROUND_MASK = ( C_DIY_ROUND_BIT shl 2 ) - 1;

    C_FLT_INT_BIT    = UInt64(1) shl C_FRAC2_BITS;
    C_FLT_FRAC_MASK  = UInt64(C_FLT_INT_BIT) - 1;

    // specials
    C_FLT_MANT_INF  = UInt64($0000000000000000);
    C_FLT_MANT_QNAN = UInt64($0008000000000000);

(*-------------------------------------------------------
 | factor_10_inexact [local]
 |
 | Calculates an arbitrary normalized power of 10 required for final scaling.
 | The result of this calculation may be off by several ulp's from exact.
 |
 | Returns an overflow/underflow status:
 |    "<0": underflow
 |    "=0": ok
 |    ">0": overflow
 |
 *-------------------------------------------------------*)
function factor_10_inexact( const exp10: integer; out C: TDIY_FP_Power_of_10 ): integer;
const
    factor: array [ 0 .. 17 ] of TDIY_FP_Power_of_10 = (
        ( c: ( f: UInt64($8000000000000000); e:  -63); e10:   0 ),
        ( c: ( f: UInt64($CCCCCCCCCCCCCCCD); e:  -67); e10:  -1 ),
        ( c: ( f: UInt64($A3D70A3D70A3D70A); e:  -70); e10:  -2 ),
        ( c: ( f: UInt64($83126E978D4FDF3B); e:  -73); e10:  -3 ),
        ( c: ( f: UInt64($D1B71758E219652C); e:  -77); e10:  -4 ),
        ( c: ( f: UInt64($A7C5AC471B478423); e:  -80); e10:  -5 ),
        ( c: ( f: UInt64($8637BD05AF6C69B6); e:  -83); e10:  -6 ),
        ( c: ( f: UInt64($D6BF94D5E57A42BC); e:  -87); e10:  -7 ),
        ( c: ( f: UInt64($ABCC77118461CEFD); e:  -90); e10:  -8 ),
        ( c: ( f: UInt64($89705F4136B4A597); e:  -93); e10:  -9 ),
        ( c: ( f: UInt64($DBE6FECEBDEDD5BF); e:  -97); e10: -10 ),
        ( c: ( f: UInt64($AFEBFF0BCB24AAFF); e: -100); e10: -11 ),
        ( c: ( f: UInt64($8CBCCC096F5088CC); e: -103); e10: -12 ),
        ( c: ( f: UInt64($E12E13424BB40E13); e: -107); e10: -13 ),
        ( c: ( f: UInt64($B424DC35095CD80F); e: -110); e10: -14 ),
        ( c: ( f: UInt64($901D7CF73AB0ACD9); e: -113); e10: -15 ),
        ( c: ( f: UInt64($E69594BEC44DE15B); e: -117); e10: -16 ),
        ( c: ( f: UInt64($B877AA3236A4B449); e: -120); e10: -17 )
    );
var
    i: integer;
    a, b: TDIY_FP_Power_of_10;
begin
    diy_fp_cached_power10( exp10, a );
    i := a.e10 - exp10;
    if ( i < 0 ) then
    begin
        Result := 1; // overflow
        exit;
    end;
    if ( i > high( factor ) ) then
    begin
        Result := -1; // underflow
        exit;
    end;
    b := factor[i];
    if ( b.e10 = 0 ) then
       C := a
    else
    if ( a.e10 = 0 ) then
       C := b
    else
    begin
        C.c := diy_fp_multiply( a.c, b.c, TRUE );
        C.e10 := exp10;
    end;
    Result := 0; // no error
end;

(*-------------------------------------------------------
 | count_leading_zero [local] <<<duplicate>>>
 |
 | Counts number of 0-bits at most significant bit position.
 |
 *-------------------------------------------------------*)
function count_leading_zero( const X: UInt64 ): integer;
begin
    Result := 63 - BSRqword( X );
end;

(*-------------------------------------------------------
 | match_special [local]
 |
 | Routine compares source string tail with the string representing
 | one of special values: Inf | QNaN | SNaN
 |
 *-------------------------------------------------------*)
function match_special( src_pos: integer; const src, spec: string ): boolean;
var
    sl, xl: integer;
begin
    Result := false;
    xl := length( src );
    sl := length( spec );
    if ( sl <> xl - src_pos + 1 ) then
        exit;
    repeat
        if ( upcase_ascii( src[xl] ) <> upcase_ascii( spec[sl] ) ) then
            exit;
        dec( xl );
        dec( sl );
    until sl <= 0;
    Result := true;
end;

(****************************************************************************)
var
    a: Char;
    mantissa, bit_round, bit_round_mask: UInt64;
    dig_num, exp10, overflow, n, src_pos, src_len: integer;
    exp_read, exp_temp: Integer;
    b, dig_round, dig_sticky: byte;
    minus, exp_minus, special: boolean;
    C: TDIY_FP_Power_of_10;
    D: TDIY_FP;
begin
    err_pos := 1;
    src_pos := 1;
    src_len := length(src);

    // Pre-initialize result
    // GRISU1_A2F_ERROR_RET0
    pack_float( Result, false, 0, 0 );

    // search for a sign skipping leading spaces
    minus := false;
    while ( src_pos <= src_len ) do
    begin
        a := src[src_pos];
        case a of
        '+':
            begin
                inc( src_pos );
                break;
            end;
        '-':
            begin
                minus := true;
                inc( src_pos );
                break;
            end;
        else
            if a <> ' ' then
                break;
        end;
        inc( src_pos );
    end;
    if ( src_pos > src_len ) then
    begin
        // syntax: nothing to evaluate
        err_pos := src_pos;
        exit;
    end;

    // handle specials
    case src[src_pos] of
       '0' .. '9', '.', 'E', 'e': special := false;
    else
        special := true;
    end;
    if special then
    begin
        mantissa := C_FLT_MANT_INF;
        if not match_special( src_pos, src, C_STR_INF ) then
        begin
            if match_special( src_pos, src, C_STR_QNAN ) then
            begin
                // GRISU1_A2F_QNAN_REAL_INDEFINITE
                minus := TRUE;
                mantissa := C_FLT_MANT_QNAN;
            end
            else
                special := false;
        end;
        if special then
        begin
            pack_float( Result, minus, C_EXP2_SPECIAL, mantissa );
            src_pos := 0;
        end;
        err_pos := src_pos;
        exit;
    end;

    // consume mantissa digits skipping leading zeroes
    // empty mantissa ("0.E#", ".0E#", ".E#", "E#") is allowed at least in D5
    mantissa := 0;
    dig_num := 0;
    exp10 := 0;
    dig_round := 0;
    dig_sticky := 0;

    // leading zero loop
    while ( src_pos <= src_len ) and ( src[src_pos] = '0' ) do
        inc( src_pos );

    // integer part loop
    while ( src_pos <= src_len ) do
    begin
        a := src[src_pos];
        if ( a < '0' ) or ( a > '9' ) then
            break;
        b := ord(a) - ord('0');
        if ( dig_num < C_MAX_DIGITS_ACCEPTED ) then
            // normal digit
            inc( mantissa, ( mantissa shl 3 ) + mantissa + b )
        else
        begin
            // over-required digits: use them for rounding later
            if ( dig_num = C_MAX_DIGITS_ACCEPTED ) then
                dig_round := b // main digit for rounding
            else
                dig_sticky := dig_sticky or b; // just "<>0" to judge "round to even" case later
            inc( exp10 ); // move [yet virtual] dot to the right
        end;
        inc( dig_num );
        inc( src_pos );
    end;

    // fraction part
    if ( src_pos <= src_len ) and ( src[src_pos] = '.' ) then
    begin
        // skip dot
        inc( src_pos );
        // leading zero loop, if integer part was 0
        if dig_num = 0 then
            while ( src_pos <= src_len ) and ( src[src_pos] = '0' ) do
            begin
                dec( exp10 ); // move the dot to the left
                inc( src_pos );
            end;
        // fraction part loop
        while ( src_pos <= src_len ) do
        begin
            a := src[src_pos];
            if ( a < '0' ) or ( a > '9' ) then
                break;
            b := ord(a) - ord('0');
            if ( dig_num < C_MAX_DIGITS_ACCEPTED ) then
            begin
                // normal digit
                inc( mantissa, ( mantissa shl 3 ) + mantissa + b );
                dec( exp10 ); // move the dot to the left
            end
            else
            begin
                // over-required digits: use them for rounding later
                if ( dig_num = C_MAX_DIGITS_ACCEPTED ) then
                    dig_round := b // main digit for rounding
                else
                    dig_sticky := dig_sticky or b; // just "<>0" to judge "round to even" case later
            end;
            inc( dig_num );
            inc( src_pos );
        end;
    end;

    // round digits (GRISU1_A2F_HALF_ROUNDUP is not defined: ties to even)
    if ( dig_round = 5 ) and ( dig_sticky = 0 ) and ( mantissa and 1 = 0 ) then
        // need to "round to even", and already even..
        dec( dig_round ); // ..so force no round-up

    if ( dig_round >= 5 ) then
    begin
        // round-up
        inc( mantissa );
    end;

    // consume exponent digits
    exp_read := 0;
    if ( src_pos <= src_len ) then
    begin
        exp_minus := false;
        case src[src_pos] of
        'e', 'E':;
        else
            // syntax: "E" expected
            err_pos := src_pos;
            exit;
        end;
        inc( src_pos );
        if ( src_pos > src_len ) then
        begin
            // syntax: empty exponent
            err_pos := src_pos;
            exit;
        end;
        case src[src_pos] of
        '+':
            inc( src_pos );
        '-':
            begin
                exp_minus := true;
                inc( src_pos );
            end;
        end;
        while ( src_pos <= src_len ) do
        begin
            a := src[src_pos];
            if ( a < '0' ) or ( a > '9' ) then
            begin
                // syntax: bad digit
                err_pos := src_pos;
                exit;
            end;
            if ( exp_read < 100000 ) then
                inc( exp_read, ( exp_read shl 3 ) + exp_read + ord(a) - ord('0') );
         // else just syntax check
            inc( src_pos );
        end;
        if exp_minus then
            exp_read := - exp_read;
    end;
    exp_temp := exp_read + exp10;
    if ( exp_read >= 100000 ) or ( exp_temp >= C_EXP10_OVER ) then
        exp10 := C_EXP10_OVER
    else
    if ( exp_read <= - 100000 ) or ( exp_temp <= - C_EXP10_OVER ) then
        exp10 := - C_EXP10_OVER
    else
        exp10 := exp_temp;

    // nothing should remain in the "src" here
    if ( src_pos <= src_len ) then
    begin
        err_pos := src_pos;
        exit;
    end;

    // zero [or negative exponent overflow]
    if ( mantissa = 0 )
    or ( exp10 <= - C_EXP10_OVER ) then
    begin
        pack_float( Result, minus, 0, 0 ); // +0|-0
        err_pos := 0;
        exit;
    end;

    if ( exp10 >= C_EXP10_OVER ) then
        // exponent overflowed -> return Inf
        overflow := 1
    else
    begin
        // make DIY_FP
        n := count_leading_zero( mantissa );
        D.f := mantissa shl n;
        D.e := - n;
        // get factor
        overflow := factor_10_inexact( exp10, C ); // <>0 -> over/underflow
    end;

    if ( overflow = 0 ) then
    begin
        // multiply
        if ( C.e10 <> 0 ) then
            // C <> 1
            D := diy_fp_multiply( D, C.c, TRUE );
        // calculate round increment
        if ( D.f and C_DIY_ROUND_MASK = C_DIY_ROUND_BIT ) then
            // round to even and already even
            b := 0
        else
            b := ord( D.f and C_DIY_ROUND_BIT <> 0 );
        // shift and round
        D.f := ( D.f shr C_DIY_SHR_TO_FLT ) + b;
        // handle round overflow
        if ( D.f and ( C_FLT_INT_BIT shl 1 ) <> 0 ) then
        begin
            D.f := D.f shr 1;
            inc( D.e );
        end;

        // calculate exponent
        D.e := D.e + C_DIY_EXP_TO_FLT;
        if ( D.e >= C_EXP2_SPECIAL ) then
          ///////////////////
          //
          // overflow
          //
          ///////////////////
            overflow := 1
        else
        if ( D.e < - C_FRAC2_BITS ) then
          ///////////////////
          //
          // underflow
          //
          ///////////////////
            overflow := -1
        else
        if ( D.e <= 0 ) then
        begin
          ///////////////////
          //
          // denormal (and also an extreme case of "D.e=-C_FRAC2_BITS", where
          // rounding may produce either the lowest denormal or underflow)
          //
          ///////////////////
            n := 1 - D.e; // SHR amount
            // round bit
            bit_round := UInt64(1) shl ( n - 1 );
            // mask for ulp and all least bits including the round one
            bit_round_mask := ( bit_round shl 2 ) - 1;
            // round increment
            if ( D.f and bit_round_mask = bit_round ) then
                // round to even and already even -> no round-up
                b := 0
            else
                b := ord( ( D.f and bit_round ) <> 0 );
            // shift and round
            if ( D.e = - C_FRAC2_BITS ) then
            begin
                // extreme case: rounding may result in either lowest denormal or zero
                D.f := b;
                if ( b = 0 ) then
                    overflow := -1; // underflow
            end
            else
                D.f := ( D.f shr n ) + b;
            D.e := 0;
        end
        else
        begin
          ///////////////////
          //
          // normal: 0 < D.e < C_EXP2_SPECIAL
          //
          ///////////////////
            // clear the implicit integer bit
            D.f := D.f and C_FLT_FRAC_MASK;
        end;
    end;

    // final result
    if ( overflow < 0 ) then
    begin
        // underflow [+0|-0]
        pack_float( Result, minus, 0, 0 );
    end
    else
    if ( overflow > 0 ) then
    begin
        // overflow [+Inf|-Inf]
        pack_float( Result, minus, C_EXP2_SPECIAL, C_FLT_MANT_INF );
    end
    else
    begin
        // no error
        pack_float( Result, minus, D.e, D.f );
    end;
    err_pos := 0;
end;

{ ---- sstrings.inc lines 501-504 (fpc_shortstr_float) and astrings.inc lines 1202-1211
  (fpc_AnsiStr_Float): Str(AValue, S) is str_real with no width and no fraction digits ---- }

function TyStrFloat(AValue: Double): string;
begin
  str_real(C_STR_NO_MIN_WIDTH, -1, AValue, Result);
end;

{ ---- astrings.inc lines 1010-1022 (fpc_Val_Real_AnsiStr) and sstrings.inc lines 1898-1901
  (fpc_Val_Real_ShortStr) ---- }

function TyValFloat(const AText: string; out AValue: Double): Integer;
begin
  AValue := 0;
  if Length(AText) > 255 then
    Exit(256);
  AValue := val_real(AText, Result);
end;

{ ---- sysstr.inc lines 1299-1351 (TextToFloat with fvDouble), 1371-1374 (TryStrToFloat of a
  Double), 624-636 (Trim) and syspch.inc lines 33-36 (StrPas) ---- }

{ StrPas(PChar(Pointer(S))): the text up to its first #0 }
function text_before_nul(const S: string): string;
var
  p: Integer;
begin
  p := Pos(#0, S);
  if p = 0 then
    Result := S
  else
    Result := Copy(S, 1, p - 1);
end;

{ Trim: blank characters, #0 to ' ', stripped off both ends }
function trim_blanks(const S: string): string;
var
  ofs, len: Integer;
begin
  len := Length(S);
  while (len > 0) and (S[len] <= ' ') do
    Dec(len);
  ofs := 1;
  while (ofs <= len) and (S[ofs] <= ' ') do
    Inc(ofs);
  Result := Copy(S, ofs, 1 + len - ofs);
end;

function TyTextToFloat(const AText: string; out AValue: Double; ADecimalSep: Char;
  AThousandSep: Char): Boolean;
var
  e, p: Integer;
  s: string;
begin
  s := text_before_nul(AText);
  // ThousandSeparator not allowed as by Delphi specs
  if (AThousandSep <> ADecimalSep) and (Pos(AThousandSep, s) <> 0) then
    Exit(False);
  if (ADecimalSep <> '.') and (Pos('.', s) <> 0) then
    Exit(False);
  p := Pos(ADecimalSep, s);
  if p <> 0 then
    s[p] := '.';
  s := trim_blanks(s);
  e := TyValFloat(s, AValue);
  Result := e = 0;
end;

{ ---- sysstr.inc lines 1390-1395 (maxdigits: 17 where FPC_HAS_TYPE_EXTENDED is defined, else 15),
  1402-1532 (FloatToStrFIntl, the ffGeneral branch for fvDouble) and 1696-1697 (its last statement,
  with RemoveLeadingNegativeSign at 1408-1429) ---- }

const
  { 17 where Extended is wider than Double, which under FPC is where FPC_HAS_TYPE_EXTENDED is defined,
    else 15: THE PRECISION CLAMP in the unit's header }
  maxdigits = 15 + 2 * Ord(SizeOf(Extended) > SizeOf(Double));

function float_to_str_general(const Value: Double; Precision: Integer; DS: Char): string;
var
  P, PE, Q, Exponent: Integer;

  // removes negative sign in case when result is zero eg. -0.00; FPC's also lets the thousand
  // separator through, which can matter only when it is a digit 1 to 9
  function RemoveLeadingNegativeSign(var AValue: string): Boolean;
  var
    i: Integer;
  begin
    Result := False;
    for i := 2 to Length(AValue) do
    begin
      Result := (AValue[i] = '0') or (AValue[i] = DS) or (AValue[i] = 'E') or (AValue[i] = '+');
      if not Result then
        Break;
    end;
    if Result then
      Delete(AValue, 1, 1);
  end;

begin
  If (Precision = -1) Or (Precision > maxdigits) Then Precision := maxdigits;
  { First convert to scientific format, with correct precision. The width, Precision + 7, reaches
    str_real cut to 16 bits, as in FPC: Str passes it to fpc_AnsiStr_Float's SizeInt len, which goes
    to str_real's min_width, an integer of the system unit (SmallInt). }
  str_real(SmallInt(Precision + 7), -1, Value, Result);
  { Delete leading spaces }
  while Result[1] = ' ' do
    Delete(Result, 1, 1);
  P := Pos('.', Result);
  if P <> 0 then
    Result[P] := DS
  else
    Exit; { NAN or other special case }
  { Consider removing exponent }
  PE := Pos('E', Result);
  if PE > 0 then begin
    { Read exponent }
    Q := PE + 2;
    Exponent := 0;
    while (Q <= Length(Result)) do begin
      Exponent := Exponent * 10 + Ord(Result[Q]) - Ord('0');
      Inc(Q);
    end;
    if Result[PE + 1] = '-' then
      Exponent := -Exponent;
    if (P + Exponent < PE) and (Exponent > -6) then begin
      { OK to remove exponent }
      SetLength(Result, PE - 1); { Trim exponent }
      if Exponent >= 0 then begin
        { Shift point to right }
        for Q := 0 to Exponent - 1 do begin
          Result[P] := Result[P + 1];
          Inc(P);
        end;
        Result[P] := DS;
        P := 1;
        if Result[P] = '-' then
          Inc(P);
        while (Result[P] = '0') and (P < Length(Result)) and (Result[P + 1] <> DS) do
          { Trim leading zeros; conversion above should not give any, but occasionally does
            because of rounding }
          Delete(Result, P, 1);
      end else begin
        { Add zeros at start }
        Insert(Copy('00000', 1, -Exponent), Result, P - 1);
        Result[P - Exponent] := Result[P - Exponent - 1]; { Copy leading digit }
        Result[P] := DS;
        if Exponent <> -1 then
          Result[P - Exponent - 1] := '0';
      end;
      { Remove trailing zeros }
      Q := Length(Result);
      while (Q > 0) and (Result[Q] = '0') do
        Dec(Q);
      if Result[Q] = DS then
        Dec(Q); { Remove trailing decimal point }
      if (Q = 0) or ((Q = 1) and (Result[1] = '-')) then
        Result := '0'
      else
        SetLength(Result, Q);
    end else begin
      { Need exponent, but remove superfluous characters }
      { Delete trailing zeros }
      while Result[PE - 1] = '0' do begin
        Delete(Result, PE - 1, 1);
        Dec(PE);
      end;
      { If number ends in decimal point, remove it }
      if Result[PE - 1] = DS then begin
        Delete(Result, PE - 1, 1);
        Dec(PE);
      end;
      { delete superfluous + in exponent }
      if Result[PE + 1] = '+' then
        Delete(Result, PE + 1, 1)
      else
        Inc(PE);
      while Result[PE + 1] = '0' do
        { Delete leading zeros in exponent }
        Delete(Result, PE + 1, 1)
    end;
  end;
  if (Length(Result) > 1) and (Result[1] = '-') then
    RemoveLeadingNegativeSign(Result);
end;

{ sysstr.inc lines 1840-1846: FloatToStrF of a Double }
function TyFloatToStrG(AValue: Double; APrecision, ADigits: Integer; ADecimalSep: Char): string;
begin
  Result := float_to_str_general(AValue, APrecision, ADecimalSep);
end;

{ sysstr.inc lines 1729-1735: FloatToStr of a Double }
function TyFloatToStr(AValue: Double; ADecimalSep: Char): string;
begin
  Result := float_to_str_general(AValue, 15, ADecimalSep);
end;

{ ---- sstrings.inc lines 1086-1141: InitVal ---- }

function init_val(const s: string; out negativ: boolean; out base: byte): Integer;
var
  Code : Integer;
begin
  code:=1;
  negativ:=false;
  base:=10;
  if length(s)=0 then
    begin
      Result:=code;
      Exit;
    end;
{Skip Spaces and Tab}
  while (code<=length(s)) and ((s[code]=' ') or (s[code]=#9)) do
   inc(code);
{Sign}
  { FPC reads s[code] here also when code is past the end, in a shortstring's buffer; the port reads a
    sign only within the text }
  if code<=length(s) then
  case s[code] of
   '-' : begin
           negativ:=true;
           inc(code);
         end;
   '+' : inc(code);
  end;
{Base}
  if code<=length(s) then
   begin
     case s[code] of
      '$',
      'X',
      'x' : begin
              base:=16;
              inc(code);
            end;
      '%' : begin
              base:=2;
              inc(code);
            end;
      '&' : begin
              Base:=8;
              inc(code);
            end;
      '0' : begin
              if (code < length(s)) and ((s[code+1]='x') or (s[code+1]='X')) then
              begin
                inc(code, 2);
                base := 16;
              end;
            end;
     end;
  end;
  { strip leading zeros }
  while ((code < length(s)) and (s[code] = '0')) do begin
    inc(code);
  end;
  Result:=code;
end;

{ ---- sstrings.inc lines 1144-1201: fpc_Val_SInt_ShortStr, where ValSInt is Int64 and ValUInt UInt64
  (a 64-bit CPU) ---- }

const
  // rtl/inc/systemh.inc lines 631-632
  MaxSIntValue = High(Int64);
  MaxUIntValue = High(UInt64);

function val_sint(DestSize: Integer; const S: string; out Code: Integer): Int64;
var
  temp, prev, maxPrevValue, maxNewValue: UInt64;
  base,u : byte;
  negative : boolean;
begin
  Result := 0;
  Temp:=0;
  Code:=init_val(s,negative,base);
  if Code>length(s) then
   exit;
  if (s[Code]=#0) then
    begin
      if (Code>1) and (s[Code-1]='0') then
        Code:=0;
      exit;
    end;
  maxPrevValue := UInt64(MaxUIntValue) div UInt64(Base);
  if (base = 10) then
    maxNewValue := UInt64(MaxSIntValue) + UInt64(ord(negative))
  else
    maxNewValue := MaxUIntValue;
  while Code<=Length(s) do
   begin
     case s[Code] of
       '0'..'9' : u:=Ord(S[Code])-Ord('0');
       'A'..'F' : u:=Ord(S[Code])-(Ord('A')-10);
       'a'..'f' : u:=Ord(S[Code])-(Ord('a')-10);
       #0 : break;
     else
      u:=16;
     end;
     Prev := Temp;
     Temp := Temp*UInt64(base);
     If (u >= base) or
        (UInt64(maxNewValue-UInt64(u)) < Temp) or
        (prev > maxPrevValue) Then
       Begin
         Result := 0;
         Exit
       End;
     Temp:=Temp+UInt64(u);
     inc(code);
   end;
  code := 0;
  Result := Int64(Temp);
  If Negative Then
    Result := -Result;
  If Not(Negative) and (base <> 10) Then
   {sign extend the result to allow proper range checking}
    Case DestSize of
      1: Result := shortint(Result);
      2: Result := smallint(Result);
      4: Result := Integer(Result);
    End;
end;

{ ---- sstrings.inc lines 1211-1246: fpc_Val_UInt_Shortstr, where ValUInt is UInt64 (a 64-bit CPU) ---- }

function val_uint(const S: string; out Code: Integer): UInt64;
var
  base,u : byte;
  negative : boolean;
begin
  Result:=0;
  Code:=init_val(s,negative,base);
  If Negative or (Code>length(s)) Then
    Exit;
  if (s[Code]=#0) then
    begin
      if (Code>1) and (s[Code-1]='0') then
        Code:=0;
      exit;
    end;
  while Code<=Length(s) do
   begin
     case s[Code] of
       '0'..'9' : u:=Ord(S[Code])-Ord('0');
       'A'..'F' : u:=Ord(S[Code])-(Ord('A')-10);
       'a'..'f' : u:=Ord(S[Code])-(Ord('a')-10);
       #0 : break;
     else
      u:=16;
     end;
     If (u>=base) or
        (UInt64(MaxUIntValue-UInt64(u)) div UInt64(Base)<Result) then
      begin
        Result:=0;
        exit;
      end;
     Result:=Result*UInt64(base) + UInt64(u);
     inc(code);
   end;
  code := 0;
end;

{ ---- astrings.inc lines 1043-1070: fpc_Val_UInt_AnsiStr and fpc_Val_SInt_AnsiStr ---- }

function val_uint_ansistr(const S: string; out Code: Integer): UInt64;
begin
  Result := 0;
  if length(S) > 255 then
    code := 256
  else
    Result := val_uint(S, code);
end;

function val_sint_ansistr(DestSize: Integer; const S: string; out Code: Integer): Int64;
begin
  Result:=0;
  if length(S)>255 then
    code:=256
  else
    Result := val_sint(DestSize, S, Code);
end;

{ Val into an Integer: fpc_Val_SInt_AnsiStr with DestSize 4, its Int64 cut to 32 bits }
function TyValInt(const AText: string; out AValue: Integer): Integer;
begin
  AValue := Integer(val_sint_ansistr(4, AText, Result));
end;

{ Val into an Int64: fpc_Val_SInt_AnsiStr with DestSize 8 }
function TyValInt64(const AText: string; out AValue: Int64): Integer;
begin
  AValue := val_sint_ansistr(8, AText, Result);
end;

{ Val into a UInt64: fpc_Val_UInt_AnsiStr }
function TyValUInt64(const AText: string; out AValue: UInt64): Integer;
begin
  AValue := val_uint_ansistr(AText, Result);
end;

{ ---- sysstr.inc lines 962-1052: the StrToInt family, with sysconst.pp line 79 ---- }

const
  // sysconst.pp line 79: SInvalidInteger
  C_SINVALIDINTEGER = '"%s" is an invalid integer';

{ sysstr.inc lines 962-967: TryStrToInt }
function TyTextToInt(const AText: string; out AValue: Integer): Boolean;
begin
  Result := TyValInt(AText, AValue) = 0;
end;

{ sysstr.inc lines 972-977: StrToInt }
function TyStrToInt(const AText: string): Integer;
begin
  if TyValInt(AText, Result) <> 0 then
    raise EConvertError.CreateFmt(C_SINVALIDINTEGER, [AText]);
end;

{ sysstr.inc lines 980-985: StrToInt64 }
function TyStrToInt64(const AText: string): Int64;
begin
  if TyValInt64(AText, Result) <> 0 then
    raise EConvertError.CreateFmt(C_SINVALIDINTEGER, [AText]);
end;

{ sysstr.inc lines 988-993: TryStrToInt64 }
function TyTextToInt64(const AText: string; out AValue: Int64): Boolean;
begin
  Result := TyValInt64(AText, AValue) = 0;
end;

{ sysstr.inc lines 1003-1006 (StrToUInt64) and 996-1001 (StrToQWord, which it calls) }
function TyStrToUInt64(const AText: string): UInt64;
begin
  if TyValUInt64(AText, Result) <> 0 then
    raise EConvertError.CreateFmt(C_SINVALIDINTEGER, [AText]);
end;

{ sysstr.inc lines 1027-1030 (TryStrToUInt) and 1015-1020 (TryStrToDWord, which it calls): Val into a
  DWord, which a 64-bit CPU compiles to fpc_Val_UInt_AnsiStr with its UInt64 cut to 32 bits }
function TyTextToUInt(const AText: string; out AValue: Cardinal): Boolean;
var
  v: UInt64;
begin
  Result := TyValUInt64(AText, v) = 0;
  AValue := Cardinal(v);
end;

{ sysstr.inc lines 1039-1042 (TryStrToUInt64) and 1032-1037 (TryStrToQWord, which it calls) }
function TyTextToUInt64(const AText: string; out AValue: UInt64): Boolean;
begin
  Result := TyValUInt64(AText, AValue) = 0;
end;

{ sysstr.inc lines 1047-1052: StrToIntDef }
function TyStrToIntDef(const AText: string; ADefault: Integer): Integer;
begin
  if TyValInt(AText, Result) <> 0 then
    Result := ADefault;
end;

{ ---- sysstr.inc lines 2075-2112 (TryStrToBool with a TFormatSettings) and 2019-2031 (CheckBoolStrs),
  astrings.inc lines 1451-1458 (UpCase of an AnsiString) ---- }

{ UpCase of a string: each character with UpCase, 'a' to 'z' upper-cased (FPC's sets the result's
  length and fills it; here a copy is upper-cased in place) }
function upcase_text(const s: string): string;
var
  i: Integer;
begin
  Result := s;
  for i := 1 to length(Result) do
    Result[i] := upcase_ascii(Result[i]);
end;

function TyTextToBool(const AText: string; out AValue: Boolean; ADecimalSep: Char;
  AThousandSep: Char): Boolean;
var
  Temp : string;
  D : Double;
  Code: Integer;
begin
  Temp:=upcase_text(AText);
  Code:=TyValFloat(Temp,D);
  Result:=true;
  If (Code=0) or TyTextToFloat(AText,D,ADecimalSep,AThousandSep) then
    AValue:=(D<>0.0)
  else
    begin
      // CheckBoolStrs: TrueBoolStrs is ['True'] and FalseBoolStrs ['False'], each compared upper-cased
      if Temp='TRUE' then
        begin
          AValue:=true;
          exit;
        end;
      if Temp='FALSE' then
        begin
          AValue:=false;
          exit;
        end;
      Result:=false;
    end;
end;

{$I tyControls.AdvanceChart.ChecksBack.inc}
end.
