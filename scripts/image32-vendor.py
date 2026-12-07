#!/usr/bin/env python3
"""Vendors Image32 (AngusJohnson/Image32) into delphi/image32/ with a 'ty' prefix on every unit.

    python -B scripts/image32-vendor.py --src DIR     regenerate delphi/image32/ from DIR
    python -B scripts/image32-vendor.py --check DIR   regenerate into a temp folder, compare byte for byte

DIR is the folder that holds source/ and LICENSE.txt (a checkout of the upstream repo at the
commit named in delphi/image32/SOURCE). The unit list is read from delphi/image32/SOURCE.
DIR is untrusted downloaded data: it is only ever read, never run or used as a working directory.

What it does to the upstream text (everything else stays byte for byte, CRLF included):
  * every listed unit and include file gets the prefix: Img32.Draw.pas -> tyImg32.Draw.pas;
    the 'unit' header, the 'uses' entries, '{$I ...}' directives and unit-qualified identifiers
    in code follow. Strings and comments are never touched (token-aware scan).
  * the framework block in Img32.inc (the one defining USING_LCL / USING_VCL_LCL / USING_FMX /
    USING_VCL) is replaced by one comment line; matched by its exact text, found exactly once.
  * the closure is verified: every Image32/Clipper unit named in a 'uses' clause (with the four
    framework symbols taken as never defined) must be in the list.
Files this script writes are recorded in delphi/image32/.generated; stale ones are removed.
ASCII only.
"""
import argparse
import os
import re
import shutil
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'delphi', 'image32')
SOURCE_FILE = os.path.join(OUT, 'SOURCE')
OWNED = '.generated'          # the list of files this script wrote, one per line
PREFIX = 'ty'
FRAMEWORK_SYMS = ('USING_VCL', 'USING_LCL', 'USING_VCL_LCL', 'USING_FMX')
UPSTREAM_NAMES = ('Img32', 'Clipper')     # first dotted component of names we may have to rename

FRAMEWORK_BLOCK = (
    '{$IFNDEF CONSOLE}\r\n'
    '  {$IF DEFINED(FPC)}\r\n'
    '    {$DEFINE USING_LCL}\r\n'
    '    {$DEFINE USING_VCL_LCL}\r\n'
    '  {$ELSEIF declared(FireMonkeyVersion) OR DEFINED(FRAMEWORK_FMX)}\r\n'
    '    {$DEFINE USING_FMX}\r\n'
    '  {$ELSE}\r\n'
    '    {$DEFINE USING_VCL}\r\n'
    '    {$DEFINE USING_VCL_LCL}\r\n'
    '  {$IFEND}\r\n'
    '{$IFEND}\r\n')
FRAMEWORK_REPLACEMENT = (
    '// TyAdvanceChart: the USING_LCL / USING_VCL_LCL / USING_FMX / USING_VCL block was removed here; '
    'frameworks supply their own codecs and canvas glue.' + chr(13) + chr(10))


class Fail(Exception):
    pass


def read_bytes(path):
    with open(path, 'rb') as f:
        return f.read().decode('latin-1')     # latin-1 maps every byte, so the round trip is exact


def parse_source():
    """(url, commit, license, [file names]) from delphi/image32/SOURCE."""
    if not os.path.isfile(SOURCE_FILE):
        raise Fail('missing %s' % SOURCE_FILE)
    url = commit = lic = None
    files = []
    for raw in read_bytes(SOURCE_FILE).splitlines():
        line = raw.split('#', 1)[0].strip()
        if not line:
            continue
        m = re.match(r'(url|commit|license)\s*:\s*(.+)$', line, re.I)
        if m:
            key, val = m.group(1).lower(), m.group(2).strip()
            if key == 'url':
                url = val
            elif key == 'commit':
                commit = val
            else:
                lic = val
            continue
        if not re.match(r'^[A-Za-z0-9_.]+\.(pas|inc)$', line):
            raise Fail('SOURCE: cannot read the line: ' + raw)
        if line in files:
            raise Fail('SOURCE: listed twice: ' + line)
        files.append(line)
    if not files:
        raise Fail('SOURCE lists no units')
    return url, commit, lic, files


def new_name(name):
    return PREFIX + name


# ---------------------------------------------------------------------------------------------
# Scanner: splits Pascal text into ('code' | 'comment' | 'string' | 'directive', text) pieces.

def scan(text):
    pieces = []
    i, n = 0, len(text)
    code_start = 0

    def flush(upto):
        if upto > code_start:
            pieces.append(('code', text[code_start:upto]))

    while i < n:
        c = text[i]
        if c == "'":
            flush(i)
            j = i + 1
            while True:
                k = text.find("'", j)
                if k < 0:
                    raise Fail('unterminated string literal')
                if k + 1 < n and text[k + 1] == "'":
                    j = k + 2
                    continue
                break
            pieces.append(('string', text[i:k + 1]))
            i = code_start = k + 1
        elif c == '/' and text.startswith('//', i):
            flush(i)
            k = text.find('\n', i)
            k = n if k < 0 else k            # the line break itself stays code
            pieces.append(('comment', text[i:k]))
            i = code_start = k
        elif c == '{':
            flush(i)
            k = text.find('}', i)
            if k < 0:
                raise Fail('unterminated { comment')
            kind = 'directive' if text.startswith('{$', i) else 'comment'
            pieces.append((kind, text[i:k + 1]))
            i = code_start = k + 1
        elif c == '(' and text.startswith('(*', i):
            flush(i)
            k = text.find('*)', i + 2)
            if k < 0:
                raise Fail('unterminated (* comment')
            kind = 'directive' if text.startswith('(*$', i) else 'comment'
            pieces.append((kind, text[i:k + 2]))
            i = code_start = k + 2
        else:
            i += 1
    flush(n)
    return pieces


IDENT_CHAIN = re.compile(r'[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*')
INCLUDE_DIR = re.compile(r'^(\{\$|\(\*\$)(I|INCLUDE)(\s+)([^\s}*]+)(.*)$', re.I | re.S)


def rename_chain(chain, units, all_upstream):
    """Renames a dotted identifier chain that names a listed unit.
    A chain with a listed unit of two or more components as its prefix (Img32.Vector.X, also in a
    different case) is a unit-qualified name. A single-component unit name (Img32, Clipper) is
    renamed only when spelled exactly so: a lowercase img32 is a parameter or variable in the
    upstream code (img32.Width), and Delphi cannot tell them apart without a symbol table."""
    parts = chain.split('.')
    for k in range(len(parts), 0, -1):
        low = '.'.join(parts[:k]).lower()
        if low in units and (k >= 2 or parts[0] in UPSTREAM_NAMES):
            parts[0] = PREFIX + parts[0]
            return '.'.join(parts)
    for k in range(len(parts), 1, -1):
        if '.'.join(parts[:k]).lower() in all_upstream:
            raise Fail('code names the upstream unit %s which is not in the list' % '.'.join(parts[:k]))
    return chain


def transform_text(text, units, all_upstream, incs):
    out = []
    for kind, s in scan(text):
        if kind == 'code':
            out.append(IDENT_CHAIN.sub(lambda m: rename_chain(m.group(0), units, all_upstream), s))
        elif kind == 'directive':
            m = INCLUDE_DIR.match(s)
            if m:
                target = m.group(4)
                if target.lower() not in incs:
                    raise Fail('include %s is not in the list' % target)
                s = m.group(1) + m.group(2) + m.group(3) + new_name(target) + m.group(5)
            out.append(s)
        else:
            out.append(s)
    return ''.join(out)


# ---------------------------------------------------------------------------------------------
# Closure: the Image32/Clipper units named in 'uses', framework symbols never defined.

DIRECTIVE_BODY = re.compile(r'^(?:\{\$|\(\*\$)\s*([A-Za-z]+)\s*(.*?)\s*(?:\}|\*\))$', re.S)


def cond_value(word, arg):
    """True / False when the directive is a conditional on the framework symbols alone, None when
    it does not touch them (both branches stay), raises when it touches them in a form we cannot read."""
    touches = any(re.search(r'\b%s\b' % s, arg, re.I) for s in FRAMEWORK_SYMS)
    if not touches:
        return None
    w = word.upper()
    if w in ('IFDEF', 'IFNDEF') and arg.upper() in FRAMEWORK_SYMS:
        return w == 'IFNDEF'
    if w == 'IF':
        v = eval_expr(arg)
        if v is not None:
            return v
    raise Fail('cannot evaluate the conditional %s %s' % (word, arg))


def eval_expr(expr):
    """Three-valued evaluation of DEFINED(x) / NOT / AND / OR with the framework symbols false and
    every other symbol unknown (None). Anything else in the expression gives a Fail."""
    toks = re.findall(r'DEFINED\s*\(\s*\w+\s*\)|\(|\)|\w+', expr, re.I)
    if ''.join(re.sub(r'\s+', '', t) for t in toks).lower() != re.sub(r'\s+', '', expr).lower():
        raise Fail('cannot evaluate the conditional expression ' + expr)
    pos = [0]

    def peek():
        return toks[pos[0]].upper() if pos[0] < len(toks) else None

    def take():
        pos[0] += 1
        return toks[pos[0] - 1]

    def atom():
        t = take()
        if t.upper() == 'NOT':
            v = atom()
            return None if v is None else (not v)
        if t == '(':
            v = orx()
            if take() != ')':
                raise Fail('bad conditional ' + expr)
            return v
        m = re.match(r'DEFINED\s*\(\s*(\w+)\s*\)$', t, re.I)
        if not m:
            raise Fail('cannot evaluate the conditional expression ' + expr)
        return False if m.group(1).upper() in FRAMEWORK_SYMS else None

    def andx():
        v = atom()
        while peek() == 'AND':
            take()
            r = atom()
            v = False if (v is False or r is False) else (None if (v is None or r is None) else True)
        return v

    def orx():
        v = andx()
        while peek() == 'OR':
            take()
            r = andx()
            v = True if (v is True or r is True) else (None if (v is None or r is None) else False)
        return v

    v = orx()
    if pos[0] != len(toks):
        raise Fail('bad conditional ' + expr)
    return v


def active_code(text):
    """The code pieces of text with strings and comments dropped and the regions that exist only
    when a framework symbol is defined cut out."""
    stack = []        # entries: [known, active_branch_taken_by_condition]; known=None means keep all
    chunks = []
    for kind, s in scan(text):
        if kind == 'directive':
            m = DIRECTIVE_BODY.match(s)
            word = m.group(1).upper() if m else ''
            arg = m.group(2) if m else ''
            if word in ('IFDEF', 'IFNDEF', 'IF'):
                v = cond_value(word, arg)
                stack.append([v is not None, v])
            elif word == 'ELSE':
                if stack and stack[-1][0]:
                    stack[-1][1] = not stack[-1][1]
            elif word == 'ELSEIF':
                if stack and stack[-1][0]:
                    raise Fail('cannot evaluate {$ELSEIF} inside a framework conditional')
            elif word in ('ENDIF', 'IFEND'):
                if stack:
                    stack.pop()
            continue
        if kind != 'code':
            continue
        if all((not known) or taken for known, taken in stack):
            chunks.append(s)
    return ' '.join(chunks)


USES = re.compile(r'\buses\b(.*?);', re.I | re.S)


def uses_of(text):
    names = []
    for m in USES.finditer(active_code(text)):
        for part in m.group(1).split(','):
            nm = part.strip().split()
            if nm:
                names.append(nm[0])
    return names


# ---------------------------------------------------------------------------------------------

def build(src_dir, dest):
    url, commit, lic, files = parse_source()
    src = os.path.join(src_dir, 'source')
    if not os.path.isdir(src):
        raise Fail('no source/ folder in %s' % src_dir)
    pas = [f for f in files if f.endswith('.pas')]
    incs = {f.lower() for f in files if f.endswith('.inc')}
    units = {f[:-4].lower() for f in pas}
    all_upstream = {f[:-4].lower() for f in os.listdir(src) if f.endswith('.pas')}
    all_upstream |= {f[:-4].lower() for f in os.listdir(os.path.join(src, 'Clipper2'))
                     if os.path.isdir(os.path.join(src, 'Clipper2')) and f.endswith('.pas')}

    results = {}
    problems = []
    for f in files:
        path = os.path.join(src, f)
        if not os.path.isfile(path):
            raise Fail('listed file is not in the source: %s' % f)
        text = read_bytes(path)
        if f.lower() == 'img32.inc':
            if text.count(FRAMEWORK_BLOCK) != 1:
                raise Fail('Img32.inc: the framework block was found %d times, expected exactly 1; '
                           'the upstream text differs from what this script knows' % text.count(FRAMEWORK_BLOCK))
            text = text.replace(FRAMEWORK_BLOCK, FRAMEWORK_REPLACEMENT)
        if f.endswith('.pas'):
            for u in uses_of(text):
                head = u.split('.')[0].lower()
                if head in [x.lower() for x in UPSTREAM_NAMES] or u.lower() in all_upstream:
                    if u.lower() not in units:
                        problems.append('%s needs %s, which is not in SOURCE' % (f, u))
        text = transform_text(text, units, all_upstream, incs)
        if f.endswith('.pas'):
            first = re.match(r'unit\s+(\S+?)\s*;', text)
            want = new_name(f[:-4])
            if not first or first.group(1) != want:
                raise Fail('%s: the unit header does not read "unit %s;" after the rename' % (f, want))
        results[new_name(f)] = text
    if problems:
        raise Fail('closure is incomplete:\n  ' + '\n  '.join(problems))
    for name, text in results.items():
        for s in FRAMEWORK_SYMS:
            if re.search(r'\{\$\s*DEFINE\s+%s\b' % s, text, re.I) or re.search(r'\(\*\$\s*DEFINE\s+%s\b' % s, text, re.I):
                raise Fail('%s still defines %s' % (name, s))
    lic_path = os.path.join(src_dir, 'LICENSE.txt')
    if not os.path.isfile(lic_path):
        raise Fail('no LICENSE.txt in %s' % src_dir)

    os.makedirs(dest, exist_ok=True)
    for name, text in results.items():
        with open(os.path.join(dest, name), 'wb') as fh:
            fh.write(text.encode('latin-1'))
    with open(os.path.join(dest, 'LICENSE.txt'), 'wb') as fh:
        fh.write(read_bytes(lic_path).encode('latin-1'))
    written = sorted(list(results) + ['LICENSE.txt'])
    with open(os.path.join(dest, OWNED), 'wb') as fh:
        fh.write(('\n'.join(written) + '\n').encode('ascii'))
    return written


def cmd_src(src_dir):
    old = []
    owned = os.path.join(OUT, OWNED)
    if os.path.isfile(owned):
        old = [l.strip() for l in read_bytes(owned).splitlines() if l.strip()]
    written = build(src_dir, OUT)
    for name in old:
        if name not in written:
            p = os.path.join(OUT, name)
            if os.path.isfile(p):
                os.remove(p)
                print('removed stale', name)
    print('wrote %d files into %s' % (len(written), OUT))


def cmd_check(src_dir):
    tmp = tempfile.mkdtemp(prefix='image32-check-')
    try:
        build(src_dir, tmp)
        names_a = {f for f in os.listdir(tmp)}
        names_b = {f for f in os.listdir(OUT)} - {'SOURCE'} if os.path.isdir(OUT) else set()
        diffs = []
        for f in sorted(names_a | names_b):
            pa, pb = os.path.join(tmp, f), os.path.join(OUT, f)
            if f not in names_b:
                diffs.append('missing in delphi/image32: ' + f)
            elif f not in names_a:
                diffs.append('not generated, extra in delphi/image32: ' + f)
            elif read_bytes(pa) != read_bytes(pb):
                diffs.append('differs: ' + f)
        if diffs:
            print('\n'.join(diffs))
            return 1
        print('IMAGE32 OK')
        return 0
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument('--src', metavar='DIR')
    g.add_argument('--check', metavar='DIR')
    a = ap.parse_args()
    try:
        if a.src:
            cmd_src(a.src)
            return 0
        return cmd_check(a.check)
    except Fail as e:
        print('IMAGE32 FAIL: %s' % e)
        return 2


if __name__ == '__main__':
    sys.exit(main())
