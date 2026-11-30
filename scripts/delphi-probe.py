#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""Compile the chart's units and the core copy with Delphi's command-line compilers.

    python scripts/delphi-probe.py [--bin <Delphi bin directory>] [--verbose]
                                   [--all] [--standins DIR] [--values]
    python scripts/delphi-probe.py --fcl [--write-expected] [--fpc PATH] [--bin <Delphi bin directory>]
    python scripts/delphi-probe.py --num [--write-expected] [--fpc PATH] [--bin <Delphi bin directory>]
    python scripts/delphi-probe.py --core [--write-expected] [--bin <Delphi bin directory>]

Windows only: it runs dcc32.exe and dcc64.exe from a Delphi installation. Nothing is written
into the repository; the compiled units go to a temporary directory that is removed at the end.

For every unit in UNITS and for both compilers it prints the number of errors and warnings of
that compiler call, then per compiler the warnings and the hints summed up by code, then per
compiler the number of units that compiled, then PROBE OK or PROBE FAILED. The sums come in two
groups, one for the files under source/ and one for those under delphi/core/units/; they count each
message once (one file, line and code, however many calls compiled that file) and leave out every
other file (the Delphi side of the copy, the FCL ports, the placeholders). With --verbose the error
and the warning lines are printed too.

dcc's unit and include paths are, in this order: source/; delphi/core-delphi (the Delphi side of the
units and of the include that exist twice); delphi/core/units (the copy of TyControls' core);
delphi/fcl; delphi/tests/compile-only (the two placeholders); the --standins folder. delphi/core/lazarus
is never on them: it holds the Lazarus side of the same names. It is a folder of its own because dcc
looks for an include next to the source file before it looks on the include path.

--standins DIR   puts DIR (compile-only stand-ins) last on the unit and include paths.
--all            compiles every unit under source/ except the control and the units that need the LCL
                 (see EXCLUDED), and the core copy except the units dcc does not compile yet
                 (CORE_EXCLUDED); those show up as core.<name>. A unit under source/ shows up by its name
                 without PREFIX, one of SOURCE_FULL_NAMES by its full name. The units share one output
                 folder per compiler and dcc's own make logic reuses what compiled. A unit whose first error
                 is in another file failed because of a unit it uses; its line says which file.
--values         builds delphi/tests/tyadvchart_values.dpr with both compilers, runs it, and requires
                 exit code 0 and DELPHI VALUES OK as the last output line.
--fcl            builds delphi/tests/tyadvchart_fcl.dpr with FPC (FPC's own FCL units; unit path source/ only)
                 and with dcc32 and dcc64 (the ports in delphi/fcl), runs each, and compares its output line
                 by line with delphi/tests/expected/fcl.txt (trailing carriage returns dropped first).
                 The program runs with delphi/tests as its working directory (it reads files by paths
                 relative to it). FPC must give every line. dcc must give as many lines, and every line that does not
                 start with '~ '; the '~ ' lines (informational) that differ are pinned per compiler: they
                 must be exactly the lines of delphi/tests/expected/fcl.<compiler>.txt, written one per line
                 as '<line number><tab><the line dcc printed>' (a differing line that is not there fails,
                 and so does one there that no longer differs or now differs otherwise). Prints one line
                 per compiler, and the first 10 differences of a compiler that fails; compiles no chart
                 unit on its own and prints no unit summary.
--num            the same for delphi/tests/tyadvchart_num.dpr, the number transcript (what the chart's
                 arithmetic gives, compiled with the chart's switches: the program includes
                 tyControls.AdvanceChart.Compiler.inc): built and run as --fcl builds and runs its program,
                 compared with delphi/tests/expected/num.txt by the same rules, its informational lines
                 pinned in num.dcc32.txt and num.dcc64.txt.
--core           builds delphi/tests/tyadvchart_core.dpr with dcc32 and dcc64, runs each on
                 delphi/tests/core-fixtures, and compares its output with delphi/tests/expected/core.txt, FPC's
                 transcript, which scripts/core-copy-check.py run writes and checks. The rules are those of
                 --fcl: as many lines, every line that does not start with '~ ' equal, and the '~ ' lines that
                 differ exactly the ones pinned in core.dcc32.txt and core.dcc64.txt.
--write-expected with --fcl: builds and runs the program with all three compilers; when every compared
                 line of dcc32 and dcc64 equals FPC's, writes FPC's output to delphi/tests/expected/fcl.txt
                 and each dcc's differing informational lines to fcl.dcc32.txt and fcl.dcc64.txt; else
                 prints the differences and writes nothing. With --num: the same for num.txt,
                 num.dcc32.txt and num.dcc64.txt. With --core: the same for core.dcc32.txt and
                 core.dcc64.txt; core.txt itself is not written here.
--fpc PATH       FPC's command-line compiler for --fcl and --num (default: DEFAULT_FPC, FPC 3.2.2 of the
                 Lazarus installation).
Every dcc call and every run of the values program has a timeout (TIMEOUT seconds); a timeout is an error.

Exit code: 0 no errors, 1 at least one error or no unit compiled with a compiler, 2 the compilers
(or, for --fcl and --num, FPC) were not found.
The list of default units grows with the later plans (every unit added reaches only units already
listed or the RTL).
"""
import argparse
import collections
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'source')
DEFAULT_BIN = r'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin'
PREFIX = 'tyControls.AdvanceChart.'

# the units under source/ whose name does not start with PREFIX, by their full name. They are named after
# TyControls' units (decision 3 of plan 5: they move there later), and UNITS, --all and the summaries name
# them so; they are compiled from source/ like the others, never taken for a unit of the core copy.
SOURCE_FULL_NAMES = ['tyControls.NumberText']

UNITS = ['Types', 'StrConsts', 'JsMath', 'JsRegExp', 'Jitter', 'Locate', 'GeoFix', 'Connect', 'Catalog', 'NativeStr',
         'HashList', 'tyControls.NumberText']
COMPILERS = ['dcc32', 'dcc64']
# --all leaves out the control unit itself (PREFIX without the dot) and these, which need the LCL
EXCLUDED = ['Render', 'Images', 'DirtyRect', 'ToolboxDlg', 'KeyNav']
CORE_PREFIX = 'tyControls.'
CORE_TAG = 'core.'  # how --all names a unit of the core copy
CORE_DIR = os.path.join(ROOT, 'delphi', 'core', 'units')
# --all leaves these out of the core copy: the controller needs the painter and the control classes
CORE_EXCLUDED = ['Controller']
# the Lazarus side of what exists twice; never on dcc's paths
CORE_LAZARUS_DIR = os.path.join(ROOT, 'delphi', 'core', 'lazarus')
VALUES_DPR = os.path.join(ROOT, 'delphi', 'tests', 'tyadvchart_values.dpr')
FCL_DIR = os.path.join(ROOT, 'delphi', 'fcl')
# dcc's unit and include paths, after source/
DCC_PATH = [os.path.join(ROOT, 'delphi', 'core-delphi'), CORE_DIR, FCL_DIR,
            os.path.join(ROOT, 'delphi', 'tests', 'compile-only')]
# what the summaries count, as (the name printed, the folder)
MESSAGE_GROUPS = [('source/', SRC), ('delphi/core/units/', CORE_DIR)]
FCL_DPR = os.path.join(ROOT, 'delphi', 'tests', 'tyadvchart_fcl.dpr')
FCL_EXPECTED = os.path.join(ROOT, 'delphi', 'tests', 'expected', 'fcl.txt')
FCL_PINNED = os.path.join(ROOT, 'delphi', 'tests', 'expected', 'fcl.%s.txt')  # % the dcc compiler
FCL_END = 'FCL TRANSCRIPT END'
NUM_DPR = os.path.join(ROOT, 'delphi', 'tests', 'tyadvchart_num.dpr')
NUM_EXPECTED = os.path.join(ROOT, 'delphi', 'tests', 'expected', 'num.txt')
NUM_PINNED = os.path.join(ROOT, 'delphi', 'tests', 'expected', 'num.%s.txt')  # % the dcc compiler
NUM_END = 'NUM TRANSCRIPT END'
# the transcripts FPC, dcc32 and dcc64 all build, by their option's name: (the program, FPC's output,
# the pinned lines of a dcc compiler, the program's last line)
TRANSCRIPTS = {'fcl': (FCL_DPR, FCL_EXPECTED, FCL_PINNED, FCL_END),
               'num': (NUM_DPR, NUM_EXPECTED, NUM_PINNED, NUM_END)}
CORE_DPR = os.path.join(ROOT, 'delphi', 'tests', 'tyadvchart_core.dpr')
CORE_FIXTURES = os.path.join(ROOT, 'delphi', 'tests', 'core-fixtures')
CORE_EXPECTED = os.path.join(ROOT, 'delphi', 'tests', 'expected', 'core.txt')
CORE_PINNED = os.path.join(ROOT, 'delphi', 'tests', 'expected', 'core.%s.txt')  # % the dcc compiler
CORE_END = 'CORE TRANSCRIPT END'
DEFAULT_FPC = r'C:\lazarus\fpc\3.2.2\bin\x86_64-win64\fpc.exe'
TIMEOUT = 120

MSG_RE = re.compile(r'\b([EWFH])(\d{4})\b')


def all_units():
    """The core copy first (the chart's units use it), then the chart's units: the name after PREFIX, or
    the full name of one of SOURCE_FULL_NAMES. A unit under source/ that is neither stops the script."""
    skip = [CORE_PREFIX + x for x in CORE_EXCLUDED]
    names = sorted(f[:-4] for f in os.listdir(CORE_DIR) if f.endswith('.pas'))
    core = [CORE_TAG + n[len(CORE_PREFIX):] for n in names if n not in skip]
    skip = [PREFIX[:-1]] + [PREFIX + x for x in EXCLUDED]
    names = sorted(f[:-4] for f in os.listdir(SRC) if f.endswith('.pas'))
    chart = []
    for n in names:
        if n in skip:
            continue
        if n in SOURCE_FULL_NAMES:
            chart.append(n)
        elif n.startswith(PREFIX):
            chart.append(n[len(PREFIX):])
        else:
            raise SystemExit('source/%s.pas: its name does not start with %s and it is not in SOURCE_FULL_NAMES'
                             % (n, PREFIX))
    return core + chart


def unit_name(unit):
    """The Pascal name of a unit as all_units and UNITS name it."""
    if unit.startswith(CORE_TAG):
        return CORE_PREFIX + unit[len(CORE_TAG):]
    if unit in SOURCE_FULL_NAMES:
        return unit
    return PREFIX + unit


def unit_file(unit):
    """(the folder, the file name) of a unit as all_units and UNITS name it."""
    return (CORE_DIR if unit.startswith(CORE_TAG) else SRC), unit_name(unit) + '.pas'


def dcc_args(tmp, standins):
    extra = DCC_PATH + ([standins] if standins else [])
    return ['-Q', '-NSSystem;Winapi;System.Win', '--codepage:65001', '-U' + ';'.join([SRC, tmp] + extra),
            '-I' + ';'.join([SRC] + extra), '-NU' + tmp, '-E' + tmp]


def run_dcc(cmd, cwd):
    """Returns (return code, output lines); a timeout gives return code -1 and says so."""
    try:
        p = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        return -1, ['timeout: no result after %d seconds' % TIMEOUT]
    return p.returncode, p.stdout.decode('utf-8', 'replace').splitlines()


def compile_unit(exe, unit, tmp, standins=None, rebuild=True):
    folder, name = unit_file(unit)
    cmd = [exe] + dcc_args(tmp, standins) + (['-B'] if rebuild else []) + [name]
    rc, out = run_dcc(cmd, folder)
    errors, warnings, hints = [], [], []
    for line in out:
        m = MSG_RE.search(line)
        if not m:
            continue
        if m.group(1) in 'EF':
            errors.append(line.strip())
        elif m.group(1) == 'W':
            warnings.append((m.group(2), line.strip()))
        elif m.group(1) == 'H':
            hints.append((m.group(2), line.strip()))
    if rc != 0 and not errors:
        errors.append('compiler exit code %d: %s' % (rc, ' | '.join(out[-3:])))
    return errors, warnings, hints


def message_place(line, cwd):
    """(group, file, line number) of a message about a file of one of MESSAGE_GROUPS, None for any other
    file. dcc names a file of another folder on the unit path without its folder too, so a bare name is
    looked up in the groups' folders; one with a folder is relative to CWD, where dcc ran."""
    m = re.match(r'(.*?)\((\d+)\)', line)
    if not m:
        return None
    name = m.group(1)
    tries = [os.path.join(cwd, name)] if os.path.dirname(name) else [os.path.join(d, name) for _, d in MESSAGE_GROUPS]
    for path in tries:
        path = os.path.normcase(os.path.abspath(path))
        for group, folder in MESSAGE_GROUPS:
            if os.path.dirname(path) == os.path.normcase(os.path.abspath(folder)) and os.path.isfile(path):
                return group, path, int(m.group(2))
    return None


def error_file(line):
    """The source file an error line is about, '' when it names none."""
    m = re.match(r'(.*?)\(\d+\)', line)
    return os.path.basename(m.group(1)) if m else ''


def run_values(exe, tmp):
    """Builds and runs the values program; returns the list of errors (empty when it is fine)."""
    rc, out = run_dcc([exe] + dcc_args(tmp, None) + ['-B', VALUES_DPR], os.path.dirname(VALUES_DPR))
    if rc != 0:
        errs = [l.strip() for l in out if MSG_RE.search(l) and MSG_RE.search(l).group(1) in 'EF']
        return ['values program does not compile: ' + (errs[0] if errs else ' | '.join(out[-3:]))]
    try:
        p = subprocess.run([os.path.join(tmp, 'tyadvchart_values.exe')], cwd=tmp,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        return ['values program: timeout after %d seconds' % TIMEOUT]
    lines = p.stdout.decode('utf-8', 'replace').splitlines()
    last = lines[-1].strip() if lines else ''
    if p.returncode != 0 or last != 'DELPHI VALUES OK':
        return ['values program: exit code %d, output: %s' % (p.returncode, ' | '.join(l.strip() for l in lines))]
    return []


def run_program(exe, cwd, arguments=()):
    """Runs a built program; returns (exit code, output lines without their carriage returns), or (None, [why])."""
    try:
        p = subprocess.run([exe] + list(arguments), cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        return None, ['timeout after %d seconds' % TIMEOUT]
    except OSError as e:
        return None, ['cannot run %s: %s' % (exe, e)]
    lines = [l.rstrip('\r') for l in p.stdout.decode('utf-8', 'replace').split('\n')]
    if lines and lines[-1] == '':
        lines = lines[:-1]
    return p.returncode, lines


def transcript(compiler, exe, tmp, dpr, end):
    """Builds and runs the transcript program DPR, whose last line must be END; returns (output lines,
    errors)."""
    if compiler == 'fpc':
        cmd = [exe, '-B', '-Fu' + SRC, '-Fi' + SRC, '-FU' + tmp, '-FE' + tmp, dpr]
        rc, out = run_dcc(cmd, os.path.dirname(dpr))
        errs = [l.strip() for l in out if re.search(r'\b(Error|Fatal):', l)]
    else:
        rc, out = run_dcc([exe] + dcc_args(tmp, None) + ['-B', dpr], os.path.dirname(dpr))
        errs = [l.strip() for l in out if MSG_RE.search(l) and MSG_RE.search(l).group(1) in 'EF']
    if rc != 0:
        return None, ['transcript program does not compile: ' + (errs[0] if errs else ' | '.join(out[-3:]))]
    exe_name = os.path.splitext(os.path.basename(dpr))[0] + '.exe'
    rc, lines = run_program(os.path.join(tmp, exe_name), os.path.dirname(dpr))
    if rc is None:
        return None, ['transcript program: ' + lines[0]]
    if rc != 0 or not lines or lines[-1] != end:
        return None, ['transcript program: exit code %d, last lines: %s' % (rc, ' | '.join(lines[-5:]))]
    return lines, []


def compare_transcript(compiler, got, expected):
    """Returns (differences, the informational lines that differ as '<line number>\t<line got>'). For FPC
    every line counts."""
    diffs = []
    info = []
    if len(got) != len(expected):
        diffs.append('%d lines, expected %d' % (len(got), len(expected)))
    for i in range(min(len(got), len(expected))):
        if got[i] == expected[i]:
            continue
        if compiler != 'fpc' and expected[i].startswith('~ '):
            info.append('%d\t%s' % (i + 1, got[i]))
            continue
        diffs.append('line %d: expected [%s], got [%s]' % (i + 1, expected[i], got[i]))
    return diffs, info


def read_lines(path):
    """The lines of a UTF-8 file, trailing carriage returns dropped, without a last empty line."""
    with open(path, encoding='utf-8', newline='') as f:
        lines = [l.rstrip('\r') for l in f.read().split('\n')]
    if lines and lines[-1] == '':
        lines = lines[:-1]
    return lines


def write_lines(path, lines):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(''.join(l + '\n' for l in lines))


def compare_pinned(info, pinned):
    """The differences between the informational lines that differ (INFO) and the pinned ones."""
    got, want = set(info), set(pinned)
    diffs = []
    for entry in sorted(got ^ want, key=lambda e: (int(e.split('\t', 1)[0]), e in got)):
        n, text = entry.split('\t', 1)
        if entry in want:
            diffs.append('line %s: pinned [%s], not printed' % (n, text))
        else:
            diffs.append('line %s: differs and is not pinned: [%s]' % (n, text))
    return diffs


def main_transcript(args, exes, tmp, name):
    """--fcl or --num, by NAME (a key of TRANSCRIPTS); returns the number of errors."""
    dpr, expected_path, pinned_path, end = TRANSCRIPTS[name]
    errors = 0
    expected = None
    pinned = {}
    if not args.write_expected:
        for path in [expected_path] + [pinned_path % c for c in COMPILERS]:
            if not os.path.isfile(path):
                print('no expected transcript: ' + path + ' (write it with --%s --write-expected)' % name)
                return 1
        expected = read_lines(expected_path)
        pinned = {c: read_lines(pinned_path % c) for c in COMPILERS}
    written = {}  # with --write-expected: what to write, per compiler
    for c in ['fpc'] + COMPILERS:
        d = os.path.join(tmp, name + '-' + c)
        os.mkdir(d)
        lines, errs = transcript(c, exes[c], d, dpr, end)
        if errs:
            errors += len(errs)
            print('%-9s %-6s errors %d' % (name, c, len(errs)))
            for e in errs:
                print('    ' + e)
            continue
        if args.write_expected and c == 'fpc':
            expected = lines
            written[c] = lines
            print('%-9s %-6s %d lines' % (name, c, len(lines)))
            continue
        if expected is None:
            errors += 1
            print('%-9s %-6s not compared: FPC gave no transcript' % (name, c))
            continue
        diffs, info = compare_transcript(c, lines, expected)
        if diffs:
            errors += 1
            print('%-9s %-6s TRANSCRIPT DIFFERS (%d differences)' % (name, c, len(diffs)))
            for dline in diffs[:10]:
                print('    ' + dline)
            continue
        if c == 'fpc':
            print('%-9s %-6s TRANSCRIPT OK (%d lines, 0 informational lines differ)' % (name, c, len(lines)))
            continue
        if args.write_expected:
            written[c] = info
            print('%-9s %-6s compared lines OK (%d lines, %d informational lines differ)'
                  % (name, c, len(lines), len(info)))
            continue
        diffs = compare_pinned(info, pinned[c])
        if diffs:
            errors += 1
            print('%-9s %-6s PINNED LINES DIFFER (%d differences from %s)'
                  % (name, c, len(diffs), os.path.relpath(pinned_path % c, ROOT)))
            for dline in diffs[:10]:
                print('    ' + dline)
        else:
            print('%-9s %-6s TRANSCRIPT OK (%d lines, %d informational lines differ, pinned)'
                  % (name, c, len(lines), len(info)))
    if args.write_expected:
        if errors:
            print('nothing written')
            return errors
        write_lines(expected_path, written['fpc'])
        print('%-9s %-6s wrote %s (%d lines)' % (name, 'fpc', os.path.relpath(expected_path, ROOT),
                                                len(written['fpc'])))
        for c in COMPILERS:
            write_lines(pinned_path % c, written[c])
            print('%-9s %-6s wrote %s (%d lines)' % (name, c, os.path.relpath(pinned_path % c, ROOT),
                                                    len(written[c])))
    return errors


def core_transcript(exe, tmp):
    """Builds the core transcript program with a dcc compiler and runs it; returns (output lines, errors)."""
    rc, out = run_dcc([exe] + dcc_args(tmp, None) + ['-B', CORE_DPR], os.path.dirname(CORE_DPR))
    if rc != 0:
        errs = [l.strip() for l in out if MSG_RE.search(l) and MSG_RE.search(l).group(1) in 'EF']
        return None, ['transcript program does not compile: ' + (errs[0] if errs else ' | '.join(out[-3:]))]
    rc, lines = run_program(os.path.join(tmp, 'tyadvchart_core.exe'), tmp, [CORE_FIXTURES])
    if rc is None:
        return None, ['transcript program: ' + lines[0]]
    if rc != 0 or not lines or lines[-1] != CORE_END:
        return None, ['transcript program: exit code %d, last lines: %s' % (rc, ' | '.join(lines[-5:]))]
    return lines, []


def main_core(args, exes, tmp):
    """--core; returns the number of errors."""
    for path in [CORE_EXPECTED] + ([] if args.write_expected else [CORE_PINNED % c for c in COMPILERS]):
        if not os.path.isfile(path):
            print('no expected transcript: ' + path)
            return 1
    expected = read_lines(CORE_EXPECTED)
    errors = 0
    written = {}
    for c in COMPILERS:
        d = os.path.join(tmp, 'core-' + c)
        os.mkdir(d)
        lines, errs = core_transcript(exes[c], d)
        if errs:
            errors += len(errs)
            print('%-9s %-6s errors %d' % ('core', c, len(errs)))
            for e in errs:
                print('    ' + e)
            continue
        diffs, info = compare_transcript(c, lines, expected)
        if diffs:
            errors += 1
            print('%-9s %-6s TRANSCRIPT DIFFERS (%d differences)' % ('core', c, len(diffs)))
            for dline in diffs[:10]:
                print('    ' + dline[:400])
            continue
        if args.write_expected:
            written[c] = info
            print('%-9s %-6s compared lines OK (%d lines, %d informational lines differ)'
                  % ('core', c, len(lines), len(info)))
            continue
        diffs = compare_pinned(info, read_lines(CORE_PINNED % c))
        if diffs:
            errors += 1
            print('%-9s %-6s PINNED LINES DIFFER (%d differences from %s)'
                  % ('core', c, len(diffs), os.path.relpath(CORE_PINNED % c, ROOT)))
            for dline in diffs[:10]:
                print('    ' + dline[:400])
        else:
            print('%-9s %-6s TRANSCRIPT OK (%d lines, %d informational lines differ, pinned)'
                  % ('core', c, len(lines), len(info)))
    if args.write_expected:
        if errors:
            print('nothing written')
            return errors
        for c in COMPILERS:
            write_lines(CORE_PINNED % c, written[c])
            print('%-9s %-6s wrote %s (%d lines)' % ('core', c, os.path.relpath(CORE_PINNED % c, ROOT), len(written[c])))
    return errors


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--bin', default=DEFAULT_BIN, help='Delphi bin directory (default: %(default)s)')
    ap.add_argument('--verbose', action='store_true', help='print the error and warning lines')
    ap.add_argument('--standins', help='folder of compile-only stand-ins, last on the unit and include paths')
    ap.add_argument('--all', action='store_true', help="compile every neutral unit and the core copy")
    ap.add_argument('--values', action='store_true', help='build and run delphi/tests/tyadvchart_values.dpr')
    ap.add_argument('--fcl', action='store_true',
                    help='build and run delphi/tests/tyadvchart_fcl.dpr with FPC, dcc32 and dcc64; '
                         'compare with delphi/tests/expected/fcl.txt')
    ap.add_argument('--num', action='store_true',
                    help='build and run delphi/tests/tyadvchart_num.dpr with FPC, dcc32 and dcc64; '
                         'compare with delphi/tests/expected/num.txt')
    ap.add_argument('--core', action='store_true',
                    help='build and run delphi/tests/tyadvchart_core.dpr with dcc32 and dcc64; '
                         'compare with delphi/tests/expected/core.txt')
    ap.add_argument('--write-expected', action='store_true',
                    help="with --fcl: write FPC's output to delphi/tests/expected/fcl.txt and the informational "
                         "lines dcc32 and dcc64 print differently to fcl.dcc32.txt and fcl.dcc64.txt; with --num: "
                         "the same for num.txt, num.dcc32.txt and num.dcc64.txt; with --core: "
                         "write those lines to core.dcc32.txt and core.dcc64.txt")
    ap.add_argument('--fpc', default=DEFAULT_FPC, help="FPC's command-line compiler (default: %(default)s)")
    args = ap.parse_args()
    modes = [m for m in ('fcl', 'num', 'core') if getattr(args, m)]
    if args.write_expected and not modes:
        ap.error('--write-expected needs --fcl, --num or --core')
    if len(modes) > 1:
        ap.error('--%s does not go with %s' % (modes[0], ' or '.join('--' + m for m in modes[1:])))
    if modes and (args.all or args.values or args.standins):
        ap.error('--fcl, --num and --core do not go with --all, --values or --standins')
    if args.standins and not os.path.isdir(args.standins):
        ap.error('--standins: no such folder: ' + args.standins)
    standins = os.path.abspath(args.standins) if args.standins else None
    if standins and os.path.normcase(standins) == os.path.normcase(os.path.abspath(CORE_LAZARUS_DIR)):
        ap.error("--standins: delphi/core/lazarus is the Lazarus side of the copy and never goes on dcc's paths")

    exes = {c: os.path.join(args.bin, c + '.exe') for c in COMPILERS}
    missing = [e for e in exes.values() if not os.path.isfile(e)]
    if missing:
        print('Delphi compilers not found: ' + ', '.join(missing))
        print('Give the bin directory of a Delphi installation with --bin.')
        return 2
    if (args.fcl or args.num) and not os.path.isfile(args.fpc):
        print('FPC not found: ' + args.fpc)
        print('Give its command-line compiler with --fpc.')
        return 2
    if modes:
        exes['fpc'] = args.fpc
        tmp = tempfile.mkdtemp(prefix='delphi-probe-')
        try:
            errors = main_core(args, exes, tmp) if args.core else main_transcript(args, exes, tmp, modes[0])
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
        if errors:
            print('PROBE FAILED (%d errors)' % errors)
            return 1
        print('PROBE OK')
        return 0

    tmp = tempfile.mkdtemp(prefix='delphi-probe-')
    tmps = {c: os.path.join(tmp, c) for c in COMPILERS}  # the units of both compilers are .dcu files
    for d in tmps.values():
        os.mkdir(d)
    units = all_units() if args.all else UNITS
    total_errors = 0
    # each message once: the set of (group, file, line, code) per compiler and kind, MESSAGE_GROUPS' files only
    seen = {c: {'W': set(), 'H': set()} for c in COMPILERS}
    compiled = {c: 0 for c in COMPILERS}
    try:
        for unit in units:
            for c in COMPILERS:
                errors, warnings, hints = compile_unit(exes[c], unit, tmps[c], standins, rebuild=not args.all)
                total_errors += len(errors)
                if not errors:
                    compiled[c] += 1
                for kind, msgs in (('W', warnings), ('H', hints)):
                    for code, line in msgs:
                        place = message_place(line, unit_file(unit)[0])
                        if place:
                            seen[c][kind].add(place + (kind + code,))
                note = ''
                if errors and args.all:
                    f = error_file(errors[0])
                    if f and f != unit_file(unit)[1]:
                        note = '  (first error in ' + f + ')'
                print('%-9s %-6s errors %d  warnings %d%s' % (unit, c, len(errors), len(warnings), note))
                if args.verbose:
                    for e in errors:
                        print('    ' + e)
                    for _, w in warnings:
                        print('    ' + w)
        if args.values:
            for c in COMPILERS:
                errors = run_values(exes[c], tmps[c])
                total_errors += len(errors)
                print('%-9s %-6s %s' % ('values', c, 'DELPHI VALUES OK' if not errors else 'errors %d' % len(errors)))
                for e in errors:
                    print('    ' + e)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    for group, _folder in MESSAGE_GROUPS:
        for kind, what in (('W', 'warnings'), ('H', 'hints')):
            for c in COMPILERS:
                by_code = collections.Counter(code for g, _, _, code in seen[c][kind] if g == group)
                print('%s by code, %s (each once, %s only):' % (what, c, group))
                for code, n in sorted(by_code.items()):
                    print('  %s: %d' % (code, n))
                if not by_code:
                    print('  none')
    for c in COMPILERS:
        print('units, %s: %d' % (c, compiled[c]))
    if total_errors:
        print('PROBE FAILED (%d errors)' % total_errors)
        return 1
    if not all(compiled.values()):
        print('PROBE FAILED (no unit compiled with %s)' % ', '.join(c for c in COMPILERS if not compiled[c]))
        return 1
    print('PROBE OK')
    return 0


if __name__ == '__main__':
    sys.exit(main())
