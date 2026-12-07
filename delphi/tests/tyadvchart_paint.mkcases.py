"""Writes the text cases of the paint program's text transcript (delphi/tests/tyadvchart_paint.dpr):
strings, fonts, sizes, weights, PPIs and wrap widths for the painter's text routines (TyControls'
tyControls.Painter on Lazarus, delphi/painter's tyControls.PainterText on Delphi), as a neutral Pascal
include (FPC and Delphi read it alike), ASCII only, non-ASCII characters as contiguous runs of UTF-8
byte escapes (CONTRIBUTING's rule for string constants both compilers read alike).

    python -I -B delphi/tests/tyadvchart_paint.mkcases.py delphi/tests/tyadvchart_paint.textcases.inc

The same bytes on every run. The transcript itself is tyadvchart_paint.texttranscript.inc; what it
prints is delphi/tests/expected/paint.text.txt (scripts/delphi-probe.py --paint)."""
import sys

STRINGS = [
    "Hello, World", "New", "Open", "Ag",
    "The quick brown fox jumps over the lazy dog 0123456789",
    "AVAWATAY To Wa Ty", "fi fl ffi",
    "\u4f60\u597d\u4e16\u754c",
    "\u6570\u636e\u53ef\u89c6\u5316\u56fe\u8868 2024\u5e74",
    "\u65e5\u672c\u8a9e\u306e\u30c6\u30ad\u30b9\u30c8",
    "\ud55c\uad6d\uc5b4 \ud14d\uc2a4\ud2b8",
    "\u0645\u0631\u062d\u0628\u0627 \u0628\u0627\u0644\u0639\u0627\u0644\u0645",
    "\u05e9\u05dc\u05d5\u05dd \u05e2\u05d5\u05dc\u05dd",
    "Sales \u9500\u552e\u989d \u00a51,234.56",
    "abc \u0645\u0631\u062d\u0628\u0627 123",
    "\u00dcn\u00efc\u00f6d\u00e9 \u0395\u03bb\u03bb\u03b7\u03bd\u03b9\u03ba\u03ac \u041a\u0438\u0440\u0438\u043b\u043b\u0438\u0446\u0430",
    "\U0001F600 smile",
    "a\tb", "line1\nline2", "", "&File &&Save", "W", "iiiiiiiiii",
    "Revenue by region \u6309\u5730\u533a\u7edf\u8ba1\u7684\u6536\u5165 Q1 Q2 Q3 Q4 \u2014 2023/2024 \u5bf9\u6bd4 (unit: \u4e07\u5143)",
    "Supercalifragilisticexpialidocious antidisestablishmentarianism pneumonoultramicroscopic",
    "a  b   c    d",
    "  leading and trailing  ",
    "tab\tseparated\twords\tin\ta\trow",
    "line one\nline two\r\nline three\rline four",
    "\n\nafter two blank lines",
    "ends with a break\n",
    "middle\n\nblank",
    "\u6df7\u5408 mixed \u6587\u672c text\uff0c\u6807\u70b9\u3002\u6e2c\u8a66\u300c\u5f15\u865f\u300d",
    "\u56fe\u8868Chart\u6570\u636edata2024\u5e74\u7b2c\u4e00\u5b63\u5ea6\u9500\u552e\u989d\u7edf\u8ba1",
    "\u65e5\u672c\u8a9e\u306e\u30c6\u30ad\u30b9\u30c8\u3068English words\u304c\u6df7\u3056\u308b",
    "\ud55c\uad6d\uc5b4 \ud14d\uc2a4\ud2b8\uc640 English \ub2e8\uc5b4",
    "\u0645\u0631\u062d\u0628\u0627 \u0628\u0627\u0644\u0639\u0627\u0644\u0645 \u0647\u0630\u0627 \u0646\u0635 \u0639\u0631\u0628\u064a \u0637\u0648\u064a\u0644",
    "\u05e9\u05dc\u05d5\u05dd \u05e2\u05d5\u05dc\u05dd \u05d6\u05d4 \u05d8\u05e7\u05e1\u05d8 \u05d1\u05e2\u05d1\u05e8\u05d9\u05ea",
    "RTL mark \u200f here", "\u202bembedded\u202c", "\u2067isolate\u2069", "\u2068first strong\u2069",
    "presentation \ufb50\ufe70", "Adlam \U0001e900\U0001e901", "Cypriot \U00010800",
    "CJK Ext B \U00020000\U00020001\U0002a6d6 end",
    "e\u0301 combining", "zero\u200bwidth", "Hello\u00adsoft hyphen",
    "\U0001F600\U0001F601\U0001F602 emoji \U0001F44D\U0001F3FD",
    "a", "\u5b57", "\U00020000",
    "Armenian \u0531\u0532", "Syriac \u0710", "Thaana \u0780", "NKo \u07ca", "Samaritan \u0800",
    "Arabic Ext-A \u08a0\u08ff", "Devanagari \u0915", "below \ufb1c", "top \ufdff", "below \ufe6f",
    "bom \ufeff", "fullwidth \uff21\uff22\uff23 \uff11\uff12", "halfwidth \uff71\uff72 kana",
    "Hangul jamo \u1100\u1161", "Yi \ua000\ua001",
    "word-with-hyphens and/slashes and_underscores",
    ("The quick brown fox jumps over the lazy dog 0123456789 " * 12).strip(),
    ("\u6570\u636e\u53ef\u89c6\u5316" * 20),
]

FONTS = ['sans-serif', 'Microsoft YaHei', 'Segoe UI']
SIZES = [9, 1001400, 1001050]             # 9 pt, 14 px, 10.5 px
WEIGHTS = [400, 700 | 0x10000]            # regular, bold italic
PPIS = [96, 144]
WIDTHS = [0, 1, 15, 40, 80, 150, 300]
HEIGHT_PPIS = [96, 120, 144, 192]
HEIGHT_SIZES = (list(range(-2, 41)) + [48, 72, 96]
                + [1000000 + k * 25 for k in range(1, 161)]
                + [1000001, 1000049, 1000050, 1000051, 1000099, 1001033, 1001067, 1001125,
                   1001250, 1001333, 1001667, 1001750, 1002550, 1010000, 1100000])


def pas(s):
    """A Pascal string expression: ASCII runs quoted, control characters as #n, every non-ASCII
    character as a contiguous run of its UTF-8 byte escapes; split with + between characters
    into parts of at most about 160 source characters (Delphi takes 255 elements a literal)."""
    if s == '':
        return "''"
    parts = []
    cur = []
    quoted = []
    size = [0]

    def flush():
        if quoted:
            cur.append("'" + ''.join(quoted) + "'")
            quoted.clear()

    def end_part():
        flush()
        if cur:
            parts.append(''.join(cur))
            cur.clear()
        size[0] = 0

    for ch in s:
        o = ord(ch)
        if 32 <= o < 127:
            tok = "''" if ch == "'" else ch
            quoted.append(tok)
        elif o < 32:
            flush()
            tok = '#%d' % o
            cur.append(tok)
        else:
            flush()
            tok = ''.join('#$%02X' % b for b in ch.encode('utf-8'))
            cur.append(tok)
        size[0] += len(tok)
        if size[0] >= 160:
            end_part()
    end_part()
    return (' +' + chr(13) + chr(10) + '      ').join(parts)


def arr(name, typ, items, per_line=1):
    lines = ['  %s: array[0..%d] of %s = (' % (name, len(items) - 1, typ)]
    for i, it in enumerate(items):
        lines.append('    ' + it + (',' if i < len(items) - 1 else ');'))
    return lines


def int_arr(name, vals):
    body = []
    row = []
    for v in vals:
        row.append(str(v))
        if len(row) == 12:
            body.append(', '.join(row))
            row = []
    if row:
        body.append(', '.join(row))
    lines = ['  %s: array[0..%d] of Integer = (' % (name, len(vals) - 1)]
    for i, b in enumerate(body):
        lines.append('    ' + b + (',' if i < len(body) - 1 else ');'))
    return lines


out = [
    '{ TEXT CASES of the painter\'s text routines (TyControls\' tyControls.Painter on Lazarus,',
    '  tyControls.PainterText on Delphi) for tyadvchart_paint\'s text transcript. A neutral include: FPC and',
    '  Delphi read it alike (ASCII; a non-ASCII character is a contiguous run of its UTF-8 byte',
    '  escapes). Generated by tyadvchart_paint.mkcases.py; do not edit by hand.',
    '  Sizes are logical sizes: points, or tyControls.FontUnits\' px encoding (1000000 + hundredths). }',
    'const',
]
out += arr('TextCaseFonts', 'string', [pas(f) for f in FONTS])
out += int_arr('TextCaseSizes', SIZES)
out += int_arr('TextCaseWeights', WEIGHTS)
out += int_arr('TextCasePPIs', PPIS)
out += int_arr('TextCaseWidths', WIDTHS)
out += int_arr('TextCaseHeightPPIs', HEIGHT_PPIS)
out += int_arr('TextCaseHeightSizes', HEIGHT_SIZES)
out += arr('TextCaseStrings', 'string', [pas(s) for s in STRINGS])
# the number of UTF-16 units of each string, so a program can tell its strings were read right
out += int_arr('TextCaseUnits', [len(s.encode('utf-16-le')) // 2 for s in STRINGS])
text = '\r\n'.join(out) + '\r\n'
for line in text.split(chr(13) + chr(10)):
    assert len(line) < 250, line[:60]
assert all(ord(c) < 128 for c in text)
open(sys.argv[1], 'w', encoding='ascii', newline='').write(text)
print(len(STRINGS), 'strings,', len(HEIGHT_SIZES), 'height sizes')
