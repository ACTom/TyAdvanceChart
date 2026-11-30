#!/usr/bin/env python3
"""Writes tests/fixtures/numtext-corpus.txt, the texts tyControls.NumberText's readers are checked on.

    python scripts/numtext-corpus.py [--check]

The texts are the classes of the plan's research (docs/superpowers/research/2026-11-30-numbers-census,
Q2, Q8 and tools/syntax_probe.dpr), drawn from a fixed seed, so every run writes the same bytes; --check
writes nothing and exits 1 when the file differs from what this script makes.

Who reads it: tests/test.advchart.numbertext.pas (TAdvChartNumberTextTest compares the unit's readers
with FPC's own Val, TryStrToFloat, the StrToInt family and TryStrToBool on every text) and the number
transcript's text and int sections (delphi/tests/tyadvchart_num.text.inc and tyadvchart_num.int.inc,
built with FPC, dcc32 and dcc64).

The format, one text per line, UTF-8 with LF line ends (.gitattributes keeps them so):
- a line that starts with '#' names the section the texts after it belong to;
- every other line is one text; an empty line is the empty text;
- a character outside printable ASCII (below 0x20 or above 0x7E), a backslash, a space at the start or
  the end of a text, and a '#' that starts a text are written as \\xHH (two upper-case hexadecimal
  digits). A reader turns each \\xHH into the character of that code (in FPC's string, the byte), so the
  readers see the same codes under every compiler; a text such as the UTF-8 of a full-width digit is
  written as its bytes.

Sections: rdec (random decimals of 1 to 25 digits, value exponents -400 to 400, in several layouts),
half, halfup and halfdn (the exact midpoint of two neighbouring doubles, and that plus and minus a
relative 1e-40), short (short decimals), rt17 (repr and %.17g of random doubles), shapes (every odd
shape of Q8 and syntax_probe.dpr, and more of the grammar's corners), edge (the research's edge texts),
long (texts of 255 characters and more: FPC's Val refuses those over 255, with code 256), int (the
integer readers' texts: the 92 shapes of the research's tools/int_probe.dpr, more corners of Val's
integer grammar and of TryStrToBool, the values around the 32-bit and 64-bit limits in every base Val
knows, random integers in decimal and in '$' hexadecimal, and texts of 255 characters and more)."""
import argparse
import math
import os
import random
import struct
import sys
from decimal import Decimal, getcontext

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, 'tests', 'fixtures', 'numtext-corpus.txt')
SEED = 20261130

COUNT_RDEC = 20000
COUNT_HALF = 2500     # per class: half, halfup, halfdn
COUNT_SHORT = 10000
COUNT_RT17 = 8000
COUNT_INT = 2000      # random integers, each written in decimal and in '$' hexadecimal

getcontext().prec = 2000


def dbl(b):
    return struct.unpack('<d', struct.pack('<Q', b))[0]


def plain(dec):
    """A Decimal in fixed notation, trailing zeros of the fraction and a trailing point dropped."""
    s = format(dec, 'f')
    if '.' in s:
        s = s.rstrip('0').rstrip('.')
    return s


def rdec(r):
    out = []
    for _ in range(COUNT_RDEC):
        d = r.randint(1, 25)
        m = str(r.randint(10 ** (d - 1), 10 ** d - 1))
        e10 = r.randint(-400, 400)
        sign = '-' if r.random() < .2 else ''
        if r.random() < .5:
            t = '%s%s%se%d' % (sign, m[0], ('.' + m[1:]) if len(m) > 1 else '', e10)
        else:
            p = e10 + 1  # digits before the point
            if -20 <= p <= 25:
                if p <= 0:
                    t = sign + '0.' + '0' * (-p) + m
                elif p >= len(m):
                    t = sign + m + '0' * (p - len(m))
                else:
                    t = sign + m[:p] + '.' + m[p:]
            else:
                k = r.randint(1, len(m))
                frac = m[k:]
                t = '%s%s%sE%+d' % (sign, m[:k], ('.' + frac) if frac else '', e10 - k + 1)
        out.append(t)
    return out


def halves(r):
    half, up, dn = [], [], []
    for _ in range(COUNT_HALF):
        e = r.randint(-40, 60)
        x = r.uniform(1, 2) * 2.0 ** e
        y = math.nextafter(x, math.inf)
        mid = (Decimal(x) + Decimal(y)) / 2
        half.append(plain(mid))
        tiny = Decimal(10) ** (mid.adjusted() - 40)
        up.append(plain(mid + tiny))
        dn.append(plain(mid - tiny))
    return half, up, dn


def short(r):
    out = []
    for _ in range(COUNT_SHORT):
        d = r.randint(1, 15)
        m = str(r.randint(10 ** (d - 1), 10 ** d - 1))
        k = r.randint(0, d)
        t = m if k == d else (m[:k] or '0') + '.' + m[k:]
        if r.random() < .15:
            t = '-' + t
        out.append(t)
    return out


def rt17(r):
    out = []
    while len(out) < COUNT_RT17:
        b = r.getrandbits(63)
        if (b >> 52) & 0x7FF == 0x7FF:
            continue
        x = dbl(b)
        out.append('%.17g' % x if r.random() < .5 else repr(x))
    return out


def shapes():
    """syntax_probe.dpr's inputs in its order, then Q8's that it lacks, then more corners of the
    grammar (signs, specials, exponents, separators, white space and #0, the 19 digits val_real keeps,
    non-ASCII)."""
    probe = ['12', ' 12', '12 ', '\t12', '12\t', '12\n', '\n12', '12\r\n', '\xa012', '+12', '-12', '+-12',
             '--12', '.5', '5.', '-.5', '.', '1e', '1e+', '1e5', '1E5', '1e-5', '1e+05', 'e5', '1.5e3', '1.5E+3x',
             '1d5', '1.5.5', '1 2', '1,000', '1,5', '1.000,5', '1_000', '$ff', '$FF', '$80000000', '$FFFFFFFF',
             '$100000000', '$7FFFFFFFFFFFFFFF', '$FFFFFFFFFFFFFFFF', '0x1F', '0X1f', '0b101', '0o17', '%101', '&17',
             '&o17', '$1.5', '2147483647', '2147483648', '4294967296', '9223372036854775807',
             '9223372036854775808', '18446744073709551616', 'Inf', 'inf', 'INF', '+Inf', '-Inf', 'Infinity',
             '-Infinity', '+Infinity', 'NaN', 'nan', 'Nan', 'NAN', '-NaN', '', ' ', '0', '-0', '0.0', '-0.0',
             '00012', '0012.50', '1e400', '-1e400', '1e-400', '5e-324', '2.4703282292062328e-324',
             '1.7976931348623159e308', '0.' + '0' * 300 + '1', '1' + '0' * 300, '1' * 254 + '.5', '1' * 256,
             '1e2147483648', '1e-2147483649', '0x', '$', '1e1000000000', '12px', '50%', 'true',
             '\uff11\uff12'.encode('utf-8').decode('latin-1')]
    q8 = ['\r\n12', '12\r\n ', ' 12 ', '\t12\t', '  +12  ', ' -.5 ', '-NAN', 'nAn', 'iNf', '+NaN', ' NaN',
          'NaN ', '\tInf', 'Inf\t', '-inf ', '\t \t', '\n', '\r\n']
    more = ['+', '-', '+.', '-.', '.e5', '-e5', '+e5', 'E5', 'e', 'E', '.E-5', '0.E3', '0e999999999',
            '0e-999999999', '1e99999', '1e100000', '1e-99999', '1e-100000', '1e+0000000000000000000005',
            '1e-0000000000000000000400', '1e+', '1e-', '1e+-5', '1e5.5', '1e5e5', '1ee5', '1e 5', '1 e5',
            '- 1', '+ 1', '-+1', '+-1', '- Inf', '-+Inf', 'In', 'Infx', 'Inff', 'NaNx', 'Na', 'SNaN', 'sNaN',
            'QNaN', 'infinity', '1f', '1e5f', '0x10', '1L', '1.0d0', '1.5f',
            '12345678901234567895', '12345678901234567885', '12345678901234567885000001',
            '1234567890123456788500000', '1234567890123456789500000', '9999999999999999999',
            '99999999999999999999', '999999999999999999999999', '0.12345678901234567895',
            '0.12345678901234567885', '1.2345678901234567885e10', '000000000000000000000000001',
            '0.000000000000000000000000001', '.000000000000000000000000001e27', '100000000000000000000e-20',
            '1.7976931348623157e308', '1.7976931348623158e308', '1.79769313486231580793728971405301e308',
            '-1.7976931348623159e308', '4.9406564584124654e-324', '2.4703282292062327e-324', '1e-323',
            '2.2250738585072011e-308', '2.2250738585072012e-308', '2.2250738585072014e-308',
            '1,5', ',5', '5,', ',', '1,5e3', '1,5,5', '1.5,5', ' 1,5 ', '-1,5', '1,000.5', '1.000.5', ',.',
            '.,', '1,', '1,e5',
            '\x0012', '1\x002', '12\x00', '\x00', '\x00 12', ' \x0012', '\x01 12 \x1f', '\x1f12\x01', '\x7f12',
            '12\x7f', '\x0b12\x0c', ' \t\r\n12\n\r\t ',
            '1\xc2\xb72', '\xc2\xa012', '12\xc2\xa0', '\xef\xbb\xbf12', '\xe2\x88\x921', '1\xe2\x80\x8a2',
            '\x80', '\xff12']
    seen = set()
    out = []
    for t in probe + q8 + more:
        if t not in seen:
            seen.add(t)
            out.append(t)
    return out


def edge():
    jsonnum = ['0.5', '1.5', '-2.25', '1e3', '1E+2', '0.1', '3.14', '-0.0', '1e0', '1e-999', '5e-324',
               '1.7976931348623157e308', '0.1e-5', '123456789012345678', '0.30000000000000004', '9007199254740993',
               '1.0000000000000002', '2.2250738585072014e-308', '4.35', '1e21', '1e22', '1e23', '0.6', '0.3',
               '144.79460245155357', '0.8', '7.557373003909573', '-8.901463875624668', '1.13', '8.3', '-0.07',
               '1.2', '2.4', '917.54', '44.63431373', '45.12972', '39.54', '44.61', '43.36', '40.91', '36.58',
               '24.384', '37.67568', '25.8', '42.97564103', '48.6', '37.41086957', '29.93047652', '44.75',
               '45.21', '70.9124', '71.3262', '72.6', '71.3', '71.7', '55.21862745', '73.1', '60.51078431',
               '64.998', '66.336', '69.134', '123456789012345678901234567890']
    more = ['1e309', '2e308', '1e400', '-1e400', '1.8e308', '1e4000', '1e999', '-1e999',
            '2.4703282292062327e-324', '2.4703282292062328e-324', '1.7976931348623158e308',
            '1.7976931348623159e308', '4.9406564584124654e-324', '2.2250738585072011e-308',
            '2.2250738585072012e-308', '0.000001', '1e-7', '100', '1e+21', '-0', '0', '00012.50',
            '9007199254740993', '9007199254740992.5',
            '1.00000000000000011102230246251565404236316680908203125',
            '1.00000000000000011102230246251565404236316680908203124',
            '1.00000000000000011102230246251565404236316680908203126']
    out = []
    for t in jsonnum + more:
        if t not in out:
            out.append(t)
    return out


def long_texts():
    """Texts of 255 characters and more. Val refuses a text over 255 characters with code 256 before
    it looks at it; TryStrToFloat trims white space first, so padding can bring a text back under."""
    return ['1' * 255, '1' * 256, '1' * 300, '0.' + '0' * 253, '0.' + '0' * 254, '0.' + '1' * 253 + 'e5',
            '1' * 254 + '.', '1' * 254 + '.5', '-' + '9' * 254, '-' + '9' * 255, 'x' + '1' * 255,
            'x' + '1' * 254, '1' * 255 + 'x', ' ' * 254 + '1', ' ' * 255 + '1', ' ' * 300 + '1',
            '1' + ' ' * 254, '1' + ' ' * 255, ' ' * 150 + '2.5' + ' ' * 150, '\t' * 256 + '7',
            '7' + '\n' * 256, '\x00' + '1' * 300, '1' * 100 + '\x00' + '1' * 200, '1e' + '0' * 253,
            '1e' + '0' * 254 + '5', 'Inf' + ' ' * 253, ' ' * 253 + 'NaN', '5' + 'e' + '1' * 300,
            ('12345678901234567890' * 13)[:257], '0.' + '0' * 300 + '1', '1' + '0' * 300,
            '1,' + '0' * 300, '\uff11'.encode('utf-8').decode('latin-1') * 86]


def int_texts(r):
    """The integer readers' texts. FPC's Val for integers skips spaces and tabs, takes one sign, then
    '$', 'x', 'X' or '0x' for hexadecimal, '%' for binary, '&' for octal, and stops at a #0; it wraps
    a value that fits 64 bits into a 32-bit variable. TryStrToBool reads a number first (Val of the
    upper-cased text, then TryStrToFloat), then 'TRUE' and 'FALSE'."""
    # tools/int_probe.dpr's 92 shapes, in its order ('-1' is there twice; the section keeps the first)
    probe = ['0', '7', '12', '100', '2147483647', '4294967294', '9007199254740993',
             '$ff', '$FF', '$7FFFFFFF', '$80000000', '$FFFFFFFF', '$100000000', '$FFFFFFFFFFFFFFFF',
             '%101', '&17', '&o17', '0x1F', '0X1f', '0b101', '0o17', 'x1F', '#12', '$', '0x',
             '-$ff', '+$ff', '$-1',
             '+12', '-12', '-0', '+0', '--1', '+-1', ' 12', '12 ', ' 12 ', '\t12', '12\t',
             '\n12', '12\n', '12\r\n', '\r12', '1 2', '012', '00', '1_000', '1,000',
             '1.0', '1.5', '1e3', '1E3', '.5', '5.', '12px', 'Inf', 'NaN', 'true',
             '2147483648', '-2147483648', '-2147483649', '4294967295', '4294967296', '9223372036854775807',
             '9223372036854775808', '-9223372036854775808', '-9223372036854775809', '18446744073709551615',
             '18446744073709551616', '99999999999999999999', '-1', '-5',
             '', ' ', '0' * 254 + '1', '0' * 255 + '1', '0' * 300 + '7',
             'True', 'TRUE', 'false', 'False', '1', '-1', '2', 'yes', 'no', 't', 'f',
             ' true', 'true ', '0.5', '1e0']
    more = [
        # a #0 ends the number where it stands
        '12\x00', '12\x0034', '0\x00', '00\x00', '-0\x00', '+0\x00', '\x00', '\x0012', '-\x00', '+\x00',
        '$\x00', '$0\x00', '$1\x00', '$FF\x00junk', '0x\x00', '0x0\x00', '0x1\x00', 'x\x00', '%\x00',
        '%1\x00', '&\x00', '&7\x00', ' \x00', ' 0\x00', '\t\x00', '-12\x00', '1\x00x', '12 \x00',
        # prefixes alone, doubled, after a sign, and digits out of their base
        'x', 'X', 'X1F', 'x1f', '0X', '0x0', '0X0', '00x1', '0xx1', '0x0x1', '-0x10', '+0x10', '-x10',
        '+X10', '$$1', '$x1', 'x$1', '0$1', '%', '&', '%2', '%102', '&8', '&9', '&78', '-%101', '+&17',
        '-&17', '%-1', '&-1', '$+1', '0%1', '0&1', '#1', '0b1', '0o7', '0d9', '0h', '1h', '0FFh',
        '$G', '$fg', '$aBcDeF', '$abcdef0123456789', '$0123456789ABCDEF', '$0123456789ABCDEF0',
        '$8000000000000000', '-$8000000000000000', '$FFFFFFFFFFFFFFFF0', '$7fffffff', '$80000001',
        '-$80000000', '-$80000001', '-$FFFFFFFF', '-$100000000', '-$FFFFFFFFFFFFFFFF',
        '1A', '1a', 'A', 'F', 'f', 'ff', 'FF', 'a1',
        # signs and white space
        '-', '+', '- 1', '+ 1', ' -1', '\t-1', ' \t -1', '-\t1', '- 0', '--0', '-+0', '+-0', '++1',
        '\t', '  ', '\t\t12', '\n', '\r', '\x0b12', '\x0c12', '12\x0b', '\xa012', '12\xa0',
        # leading zeros
        '0000000000000000000000000000012', '-000000000000000000000000000000012',
        '$000000000000000000000000000FF', '0x00000000000000000000000001', '%0000000001', '&000017',
        '000000000018446744073709551615', '-00000000009223372036854775808', '0000000000000000000000000',
        '-0000000000000000000000000', '$0000000000000000000000000', '00012', '-00012']
    # decimal digit counts at the limits
    for k in (9, 10, 18, 19, 20):
        for v in (10 ** k - 1, 10 ** k, 10 ** k + 1):
            more += ['%d' % v, '-%d' % v]
    more += [
        # what TryStrToBool reads: numbers, then TRUE and FALSE in any case
        'TRUE', 'True', 'true', 'tRuE', 'FALSE', 'False', 'false', 'fAlSe', 'True\x00', 'TRUE\x00x',
        'T', 'F', 'Y', 'N', 'yes', 'no', 'on', 'off', 'tru', 'truee', 'falsee', ' TRUE', 'TRUE ',
        '\tTRUE', 'TRUE\t', 'tru\xe9', 'TRU\xc9', 'tr\xc3\xbce',
        '0.0', '-0.0', '+0.0', '0e0', '0e999', '0e-999', '1e-400', '-1e-400', '4.9e-324', '1e400', '-1e400',
        '-Inf', '+Inf', 'Infinity', 'inf', '0,0', '1,5', '0,5', ',5', ',0', '0,', '1.000,5', '1,000.5',
        '0.000', '.0', '0.', '.', 'e', 'E0', '0e', '-.0', '0x0', '$0', '$1', '%0', '&0', '-$0', '-00',
        '0 ', ' 0', '0\t', '\t0', '0\n', '\n0',
        'NaN', 'nan', '-nan', '+NaN', ' NaN', 'NaN ', 'NAN\x00', 'NaN\x00x', 'nAn', '-NaN ', '\tNaN\t']
    # the 32-bit and 64-bit limits, three either side, in every base Val knows
    limits = []
    for b in (1 << 31, 1 << 32, 1 << 63, 1 << 64):
        for v in range(b - 3, b + 4):
            limits += ['%d' % v, '+%d' % v, '-%d' % v, '$%X' % v, '$%x' % v, '0x%X' % v, '-$%X' % v,
                       '%' + format(v, 'b'), '&%o' % v]
    # random integers of 1 to 68 bits, in decimal and in '$' hexadecimal, a third of them signed
    rand = []
    for _ in range(COUNT_INT):
        bits = r.randint(1, 68)
        v = r.randint(1 << (bits - 1), (1 << bits) - 1)
        x = r.random()
        sign = '-' if x < .3 else '+' if x < .35 else ''
        rand.append(sign + '%d' % v)
        rand.append(sign + '$' + (('%X' if r.random() < .5 else '%x') % v))
    # 255 characters and more: Val refuses a text over 255 with code 256 before it looks at it;
    # TryStrToBool's TryStrToFloat trims white space first and cuts at a #0
    longs = ['0' * 255, '0' * 256, ' ' * 254 + '1', ' ' * 255 + '1', '\t' * 254 + '1', '\t' * 255 + '1',
             '-' + '0' * 254, '-' + '0' * 255, '+' + '0' * 253 + '12', '$' + '0' * 254, '$' + '0' * 255 + 'F',
             '0x' + '0' * 253, '0x' + '0' * 254, '%' + '0' * 254, '&' + '0' * 255 + '7', '1' * 256, '9' * 300,
             '0' * 254 + 'x', 'x' + '0' * 255, '1' + ' ' * 255, '1' + '\x00' * 255, '12\x00' + '9' * 300,
             '0' * (255 - 10) + '2147483648', '0' * (256 - 10) + '2147483648',
             '-' + '0' * (254 - 19) + '9223372036854775808', '-' + '0' * (255 - 19) + '9223372036854775808',
             '$' + '0' * (254 - 16) + 'FFFFFFFFFFFFFFFF', '$' + '0' * (255 - 16) + 'FFFFFFFFFFFFFFFF',
             'TRUE' + ' ' * 252, ' ' * 251 + 'TRUE', '1.5' + ' ' * 253, ' ' * 253 + '0.0', '0' * 300,
             ' ' * 300 + 'NaN', '1,5' + ' ' * 253]
    seen = set()
    out = []
    for t in probe + more + limits + rand + longs:
        if t not in seen:
            seen.add(t)
            out.append(t)
    return out


def escape(t):
    out = []
    for i, ch in enumerate(t):
        o = ord(ch)
        if o > 0xFF:
            raise SystemExit('a text has a character above 0xFF: %r' % t)
        lead_or_trail = (i == 0 or i == len(t) - 1) and ch == ' '
        if o < 0x20 or o > 0x7E or ch == '\\' or lead_or_trail or (i == 0 and ch == '#'):
            out.append('\\x%02X' % o)
        else:
            out.append(ch)
    return ''.join(out)


def make():
    r = random.Random(SEED)
    sections = [('rdec', rdec(r))]
    h, u, d = halves(r)
    sections += [('half', h), ('halfup', u), ('halfdn', d), ('short', short(r)), ('rt17', rt17(r)),
                 ('shapes', shapes()), ('edge', edge()), ('long', long_texts()), ('int', int_texts(r))]
    lines = []
    for name, texts in sections:
        lines.append('#' + name)
        lines.extend(escape(t) for t in texts)
    return ('\n'.join(lines) + '\n').encode('ascii'), sections


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--check', action='store_true', help='compare with the file, write nothing')
    args = ap.parse_args()
    data, sections = make()
    count = sum(len(t) for _, t in sections)
    summary = ', '.join('%s %d' % (n, len(t)) for n, t in sections)
    if args.check:
        same = os.path.isfile(OUT) and open(OUT, 'rb').read() == data
        print('%s: %s (%d texts, %d bytes; %s)' % (os.path.relpath(OUT, ROOT), 'same' if same else 'DIFFERS',
                                                    count, len(data), summary))
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'wb') as f:
        f.write(data)
    print('wrote %s: %d texts, %d bytes; %s' % (os.path.relpath(OUT, ROOT), count, len(data), summary))
    return 0


if __name__ == '__main__':
    sys.exit(main())
