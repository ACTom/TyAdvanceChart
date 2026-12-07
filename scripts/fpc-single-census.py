#!/usr/bin/env python3
"""Finds single-precision code in the assembler FPC writes for the chart's neutral units.

    python scripts/fpc-single-census.py [--fpc PATH] [--lazarus DIR] [--tycontrols DIR] [--write]
    python scripts/fpc-single-census.py --selftest

FPC picks a Single overload when a call mixes an integer and a Double (Math.Min(1, x)) and, without
{$MINFPCONSTPREC 64}, makes a constant a Single. Delphi computes both in Double, so the same source gives
different numbers. This script builds the units that scripts/delphi-probe.py --all compiles from source/
(the list comes from that script) with fpc -al -s into a temporary folder (assembler written, never
assembled or linked) and lists every routine that calls a symbol with $SINGLE in it or uses one of the
single-precision SSE instructions in SSE_MNEMONICS.

The routines that are meant to be single precision are listed in scripts/fpc-single-census.txt, one
per line: unit TAB routine TAB why (lines starting with # are comments). The script compares the two:
an extra routine or a listed one that is gone prints SINGLE CENSUS FAILED and exits 1; equal prints
SINGLE CENSUS OK. --write rewrites the list when nothing is extra (it only drops what is gone).
Only the neutral units are covered: not the control unit, nor the units that need the LCL or FPC's
run-time type information (delphi-probe.py's EXCLUDED).

--tycontrols is the TyControls source tree (its source/ and, when built, lib/<cpu>-<os>/); the
default is the environment variable TY_CORE_DIR. --lazarus is Lazarus' folder (its lazutils are on the
path: Option uses LazUTF8 under FPC). --bgrabitmap is the folder with BGRABitmap's .ppu files."""
import argparse
import collections
import glob
import importlib.util
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
LIST_FILE = os.path.join(HERE, 'fpc-single-census.txt')
DEFAULT_LAZARUS = r'C:\lazarus'
TIMEOUT = 1500

SSE_MNEMONICS = ['cvtsi2ss', 'cvtss2sd', 'cvtsd2ss', 'mulss', 'divss', 'addss', 'subss', 'sqrtss', 'comiss',
                 'ucomiss', 'minss', 'maxss']
SINGLE_SYMBOL = re.compile(r'\$SINGLE(?=\$|\s|$)')


def load_probe():
    """scripts/delphi-probe.py, imported by its path (its name has a dash)."""
    spec = importlib.util.spec_from_file_location('delphi_probe', os.path.join(HERE, 'delphi-probe.py'))
    mod = importlib.util.module_from_spec(spec)
    sys.dont_write_bytecode = True  # the import must not leave scripts/__pycache__ in the repo
    spec.loader.exec_module(mod)
    return mod


def neutral_units(probe):
    """The chart's own units --all compiles, named as the probe names them (the name after its PREFIX, or
    the full name of one of its SOURCE_FULL_NAMES); the core copy's are TyControls'."""
    return [u for u in probe.all_units() if not u.startswith(probe.CORE_TAG)]


def find_single(asm_text):
    """The routines of one .s file with single-precision code, as {routine: set of the reasons}."""
    found = collections.OrderedDict()
    routine = None
    for raw in asm_text.split('\n'):
        line = raw.rstrip('\r')
        if line and not line[0].isspace() and line.endswith(':') and not line.startswith('.'):
            routine = line[:-1]
            continue
        s = line.strip()
        if routine is None or not s or s.startswith('#') or s.startswith('.'):
            continue
        parts = s.split(None, 1)
        mn = parts[0]
        # cvtsi2ssl / cvtsi2ssq carry the operand size
        base = mn[:-1] if mn.startswith('cvtsi2ss') and mn[-1] in 'lq' else mn
        if base in SSE_MNEMONICS:
            found.setdefault(routine, set()).add(base)
        elif mn == 'call' and len(parts) > 1 and SINGLE_SYMBOL.search(parts[1]):
            found.setdefault(routine, set()).add('call $SINGLE')
    return found


def short_routine(symbol, unit_name=''):
    """The mangled name without the repeated unit prefix: TYCONTROLS.ADVANCECHART.JSMATH_$$_X -> X, and
    for a unit named otherwise (UNIT_NAME, its Pascal name) TYCONTROLS.NUMBERTEXT_$$_X -> X."""
    i = symbol.find('_$$_')
    s = symbol.upper()
    if i >= 0 and (s.startswith('TYCONTROLS.ADVANCECHART') or (unit_name and s.startswith(unit_name.upper()))):
        return symbol[i + 4:]
    return symbol


def read_list(path):
    rows = collections.OrderedDict()
    if not os.path.isfile(path):
        return rows, []
    lines = open(path, encoding='ascii').read().split('\n')
    for l in lines:
        l = l.rstrip('\r')
        if not l or l.startswith('#'):
            continue
        f = l.split('\t')
        if len(f) != 3:
            raise SystemExit('%s: not unit TAB routine TAB why: %r' % (path, l))
        rows[(f[0], f[1])] = f[2]
    return rows, lines


def default_bgrabitmap():
    """The compiled BGRABitmap of Lazarus' online package manager (TyControls' painter uses it), or None."""
    base = os.path.join(os.environ.get('LOCALAPPDATA', ''), 'lazarus', 'onlinepackagemanager', 'packages',
                        'BGRABitmap', 'bgrabitmap', 'lib', 'x86_64-win64*')
    found = sorted(glob.glob(base))
    return found[-1] if found else None


def build(fpc, lazarus, tycontrols, bgrabitmap, units, tmp):
    """Runs fpc over a program that uses every unit (UNITS: their Pascal names); returns (error lines, the folder
    with the .s files)."""
    out = os.path.join(tmp, 'out')
    os.mkdir(out)
    stub = os.path.join(tmp, 'singlecensus.pas')
    with open(stub, 'w', newline='\n') as f:
        f.write('program singlecensus;\n{$mode objfpc}\nuses\n  ')
        f.write(',\n  '.join(units))
        f.write(';\nbegin\nend.\n')
    src = os.path.join(ROOT, 'source')
    cmd = [fpc, '-B', '-MObjFPC', '-Scghi', '-O1', '-g', '-gl', '-al', '-s', '-vewnq',
           '-Fu' + src, '-Fi' + src]
    # the Lazarus side of the units that exist twice (tyControls.Bitmap: Measure uses it)
    cmd += ['-Fu' + os.path.join(src, 'lazarus')]
    # the compiled core, then its sources; Lazarus' lazutils (LazUTF8)
    cmd += ['-Fu' + os.path.join(tycontrols, 'lib', 'x86_64-win64'), '-Fu' + os.path.join(tycontrols, 'source'),
            '-Fi' + os.path.join(tycontrols, 'source')]
    cmd += ['-Fu' + os.path.join(lazarus, 'components', 'lazutils', 'lib', 'x86_64-win64'),
            '-Fu' + os.path.join(lazarus, 'packager', 'units', 'x86_64-win64')]
    # Graphics and the like, for the units that only touch a font or a bitmap type
    cmd += ['-Fu' + os.path.join(lazarus, 'lcl', 'units', 'x86_64-win64'),
            '-Fu' + os.path.join(lazarus, 'lcl', 'units', 'x86_64-win64', 'win32'),
            '-Fu' + os.path.join(lazarus, 'components', 'freetype', 'lib', 'x86_64-win64'), '-dLCL', '-dLCLwin32']
    if bgrabitmap:
        cmd += ['-Fu' + bgrabitmap]
    cmd += ['-FU' + out, '-FE' + out, stub]
    p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=TIMEOUT, cwd=tmp)
    log = p.stdout.decode('utf-8', 'replace').split('\n')
    errs = [l.strip() for l in log if re.search(r'\b(Error|Fatal):', l)]
    if p.returncode != 0 and not errs:
        errs = ['fpc exit code %d: %s' % (p.returncode, ' | '.join(l.strip() for l in log[-4:]))]
    return errs, out


def census(fpc, lazarus, tycontrols, bgrabitmap, units, unit_name):
    """The single-precision routines of the units, as {(unit, routine): why}; UNIT_NAME gives a unit's Pascal name
    (scripts/delphi-probe.py's unit_name). Raises SystemExit on a build error."""
    tmp = tempfile.mkdtemp(prefix='fpc-single-census-')
    try:
        errs, out = build(fpc, lazarus, tycontrols, bgrabitmap, [unit_name(u) for u in units], tmp)
        if errs:
            print('FPC does not compile the units:')
            for e in errs[:10]:
                print('  ' + e)
            raise SystemExit(2)
        found = {}
        for u in units:
            path = os.path.join(out, unit_name(u).lower() + '.s')
            if not os.path.isfile(path):
                raise SystemExit('no assembler for %s in %s' % (u, out))
            text = open(path, encoding='latin-1').read()
            for routine, why in find_single(text).items():
                found[(u, short_routine(routine, unit_name(u)))] = ' '.join(sorted(why))
        return found
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def compare(found, listed):
    extra = sorted(k for k in found if k not in listed)
    gone = sorted(k for k in listed if k not in found)
    return extra, gone


def selftest():
    asm = '\n'.join([
        '.section .text.n_a',
        'TYCONTROLS.ADVANCECHART.JSMATH_$$_TYJSFROUND$DOUBLE$$DOUBLE:',
        '# [672] s := AX;',
        '\tcvtsd2ss\t%xmm0,%xmm0',
        '\tcvtss2sd\t%xmm0,%xmm0',
        '.Lj3:',
        '\tmovss\t%xmm0,8(%rsp)',
        'TYCONTROLS.ADVANCECHART.A_$$_CLEAN$DOUBLE$$DOUBLE:',
        '\tmulsd\t%xmm1,%xmm0',
        '\tcall\tFPC_SQRT_DOUBLE',
        '\tcall\tSYSTEM_$$_MAX$INT64$SINGLE$$SINGLE',
        'TYCONTROLS.ADVANCECHART.A_$$_CALLS$DOUBLE:',
        '\tcall\tMATH_$$_MAX$SINGLE$SINGLE$$SINGLE',
        '\tcall\tFOO_$$_SINGLEMAN$DOUBLE',
        '\tcvtsi2ssq\t%rax,%xmm1',
        '\tcvtsi2sdq\t%rax,%xmm1',
        '\tucomiss\t%xmm1,%xmm0',
        '# comiss in a comment',
        ''])
    got = find_single(asm)
    want = collections.OrderedDict([
        ('TYCONTROLS.ADVANCECHART.JSMATH_$$_TYJSFROUND$DOUBLE$$DOUBLE', {'cvtsd2ss', 'cvtss2sd'}),
        ('TYCONTROLS.ADVANCECHART.A_$$_CLEAN$DOUBLE$$DOUBLE', {'call $SINGLE'}),
        ('TYCONTROLS.ADVANCECHART.A_$$_CALLS$DOUBLE', {'call $SINGLE', 'cvtsi2ss', 'ucomiss'}),
    ])
    assert got == want, (got, want)
    assert short_routine('TYCONTROLS.ADVANCECHART.JSMATH_$$_TYJSFROUND$DOUBLE$$DOUBLE') == 'TYJSFROUND$DOUBLE$$DOUBLE'
    assert short_routine('OTHER_$$_X') == 'OTHER_$$_X'
    assert short_routine('TYCONTROLS.NUMBERTEXT_$$_K$LONGINT$$LONGINT', 'tyControls.NumberText') == 'K$LONGINT$$LONGINT'
    assert short_routine('TYCONTROLS.NUMBERTEXT_$$_K') == 'TYCONTROLS.NUMBERTEXT_$$_K'
    extra, gone = compare({('A', 'x'): 'w', ('A', 'y'): 'w'}, {('A', 'y'): 'w', ('B', 'z'): 'w'})
    assert extra == [('A', 'x')] and gone == [('B', 'z')], (extra, gone)
    print('SELFTEST OK')


def main():
    ap = argparse.ArgumentParser(description='Finds single-precision code in the assembler of the neutral units.')
    ap.add_argument('--fpc', default=None, help="FPC's command-line compiler (default: delphi-probe.py's DEFAULT_FPC)")
    ap.add_argument('--lazarus', default=DEFAULT_LAZARUS, help="Lazarus' folder (default: %(default)s)")
    ap.add_argument('--tycontrols', default=os.environ.get('TY_CORE_DIR'),
                    help='the TyControls tree (default: the environment variable TY_CORE_DIR)')
    ap.add_argument('--bgrabitmap', default=default_bgrabitmap(),
                    help="the compiled BGRABitmap's unit folder (default: the one in Lazarus' online package manager)")
    ap.add_argument('--write', action='store_true', help='rewrite the list, dropping what is gone, if nothing is extra')
    ap.add_argument('--selftest', action='store_true', help='check the assembler parser on a built-in text and exit')
    args = ap.parse_args()
    if args.selftest:
        selftest()
        return 0
    probe = load_probe()
    fpc = args.fpc or probe.DEFAULT_FPC
    if not os.path.isfile(fpc):
        print('FPC not found: %s (give it with --fpc)' % fpc)
        return 2
    if not args.tycontrols or not os.path.isdir(args.tycontrols):
        print('TyControls not found: give --tycontrols or set TY_CORE_DIR')
        return 2
    units = neutral_units(probe)
    found = census(fpc, args.lazarus, args.tycontrols, args.bgrabitmap, units, probe.unit_name)
    listed, lines = read_list(LIST_FILE)
    extra, gone = compare(found, listed)
    for k in extra:
        print('EXTRA   %s\t%s\t%s' % (k[0], k[1], found[k]))
    for k in gone:
        print('GONE    %s\t%s\t%s' % (k[0], k[1], listed[k]))
    if args.write and not extra:
        keep = [l for l in lines if l.startswith('#') or (l and tuple(l.split('\t')[:2]) in found)]
        with open(LIST_FILE, 'w', newline='\n') as f:
            f.write('\n'.join(keep) + '\n')
        print('wrote %s: %d routines (%d dropped)' % (os.path.relpath(LIST_FILE, ROOT), len(listed) - len(gone),
                                                      len(gone)))
        return 0
    if extra or gone:
        print('SINGLE CENSUS FAILED: %d extra, %d listed but not found (%d units, %d routines found)'
              % (len(extra), len(gone), len(units), len(found)))
        return 1
    print('SINGLE CENSUS OK: %d routines, all listed (%d units)' % (len(found), len(units)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
