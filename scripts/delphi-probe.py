#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""Compile the chart's units and the core copy with Delphi's command-line compilers.

    python scripts/delphi-probe.py [--bin <Delphi bin directory>] [--verbose]
                                   [--all] [--standins DIR] [--values]
    python scripts/delphi-probe.py --fcl [--write-expected] [--fpc PATH] [--bin <Delphi bin directory>]
    python scripts/delphi-probe.py --num [--write-expected] [--fpc PATH] [--bin <Delphi bin directory>]
    python scripts/delphi-probe.py --core [--write-expected] [--bin <Delphi bin directory>]
    python scripts/delphi-probe.py --tests [--write-expected] [--jobs N] [--suite-timeout S] [--fpc PATH]
                                   [--bin <Delphi bin directory>]

Windows only: it runs dcc32.exe and dcc64.exe from a Delphi installation. Nothing is written
into the repository (but by --write-expected, and --tests' two programs, below); the compiled units go
to a temporary directory that is removed at the end.

For every unit in UNITS and for both compilers it prints the number of errors and warnings of
that compiler call, then per compiler the warnings and the hints summed up by code, then per
compiler the number of units that compiled, then PROBE OK or PROBE FAILED. The sums come in groups,
one for the files under source/, one for those under delphi/core/units/, one each for delphi/painter/,
delphi/chart/ and delphi/image32/; they count each message once (one file, line and code, however many
calls compiled that file) and leave out every other file (the Delphi side of the copy, the FCL ports).
With --verbose the error and the warning lines are printed too.

dcc's unit and include paths are, in this order: source/; delphi/core-delphi (the Delphi side of the
units and of the include that exist twice); delphi/core/units (the copy of TyControls' core);
delphi/fcl; delphi/painter (the Delphi painter: tyControls.Bitmap, the raster, the text,
tyControls.Painter); delphi/chart (the Delphi side of the chart's units that exist twice:
AdvanceChart.Images, AdvanceChart.FastBatch, AdvanceChart.DeepSame); delphi/image32 (Image32,
ty-prefixed); the --standins folder. delphi/core/lazarus is never on them: it holds the Lazarus side of
the same names. It is a folder of its own because dcc looks for an include next to the source file
before it looks on the include path. Nor is source/lazarus,
the Lazarus side of the chart's own units that exist twice (tyControls.Bitmap, AdvanceChart.Images,
AdvanceChart.FastBatch, AdvanceChart.DeepSame).

--standins DIR   puts DIR (compile-only stand-ins) last on the unit and include paths.
--all            compiles every unit under source/ except the control and the units that need the LCL
                 (see EXCLUDED), the core copy except the units dcc does not compile yet
                 (CORE_EXCLUDED), which show up as core.<name>, and every unit of delphi/image32,
                 delphi/painter and delphi/chart (DELPHI_DIRS), which show up as image32.<name>,
                 painter.<name> and chart.<name> by their full names. A unit under source/ shows up by its
                 name without PREFIX, one of SOURCE_FULL_NAMES by its full name. The units share one output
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
--tests          the neutral test set (the units of tests/ and tests/support/ that include
                 tests/tyadvchart.tests.inc) under Delphi. Builds delphi/tests/tyadvchart_dtests.dpr, the
                 program that runs them, with dcc32 and dcc64 (unit path: that of --all, then TESTS_UNITS:
                 tests/, tests/support/ and delphi/tests/fpcunit/, the stand-in of FPC's fpcunit). Its
                 --list must give the tests of delphi/tests/expected/tests.txt line by line (Suite.Test, in
                 the order FPC lists them). Then it runs every suite in a process of its own, --jobs at a
                 time (default 8), and kills a suite that runs longer than --suite-timeout seconds (default
                 300): the suite has hung, which fails the run. A suite must print a whole report (every
                 one of its tests, and numbers that agree with them) and exit with the code the runner
                 gives for its failures and errors (FPC's rule: 1 for a failure, 2 for an error, 3 for
                 both, else 0), or the run fails: a suite that dies after its report does not pass.
                 dcc64 runs twice, as a Delphi program starts and with TY_FP_MASK_FPC=1 (the runner
                 unmasks the floating-point exceptions an FPC program starts with unmasked, and says so
                 on standard error: every suite of that run must write MASK_FPC_SAID there, or the run
                 fails), dcc32 once. The tests that did not pass must be exactly the lines of
                 delphi/tests/expected/tests.dcc64.txt (both runs) or tests.dcc32.txt: the test as
                 Suite.Test, its outcome (failure, error or ignored) and why, separated by tabs, in the
                 order of tests.txt; a why that is empty or TODO fails, and so does a line that pins a
                 hang (Suite.*, hang): a hang is fixed, not pinned.
                 Prints per compiler and run a line 'tests <compiler>: run N, ignored I, failures F,
                 errors E, hangs H', and for the TY_FP_MASK_FPC=1 run how many suites said so. It also
                 builds delphi/tests/tyadvchart_fpcunit.dpr, the stand-in's
                 self-test, with FPC (FPC's own fpcunit and runner, no debug information: --fpc) and with
                 dcc32 and dcc64 (the stand-in), runs each with --list and with --all --format=plain, and
                 requires of dcc the exit codes and the output FPC gives, line by line, once the times and
                 the code addresses are replaced by fixed text.
                 The two runner programs are copied into tests/, as tyadvchart_dtests_dcc32.exe and
                 tyadvchart_dtests_dcc64.exe, while they run, and removed at the end: the tests find their
                 files from the program's folder as they do under Lazarus, whose runner is
                 tests/tyadvchart_tests.exe (tests/fixtures/ beside it; ../source/ and ../tests/ for
                 TAdvChartDelphiSyntaxTest). Git ignores *.exe, and the suites run there under Lazarus too.
--write-expected with --fcl: builds and runs the program with all three compilers; when every compared
                 line of dcc32 and dcc64 equals FPC's, writes FPC's output to delphi/tests/expected/fcl.txt
                 and each dcc's differing informational lines to fcl.dcc32.txt and fcl.dcc64.txt; else
                 prints the differences and writes nothing. With --num: the same for num.txt,
                 num.dcc32.txt and num.dcc64.txt. With --core: the same for core.dcc32.txt and
                 core.dcc64.txt; core.txt itself is not written here. With --tests: writes
                 delphi/tests/expected/tests.txt from the Lazarus runner's --list
                 (tests/tyadvchart_tests.exe, which must be built), keeping the suites that the units of
                 the set register (RegisterTest in their code), and tests.dcc32.txt and tests.dcc64.txt
                 from this run: a line pinned before with the same outcome keeps its why, any other gets
                 TODO, so that the next --tests fails until it is filled in. It writes nothing when a
                 program does not build, the self-test or a list differs, a suite's report or exit code
                 is wrong, a suite of the TY_FP_MASK_FPC=1 run does not say so or dcc64's two runs
                 differ.
--jobs N         with --tests: suites run at the same time (default 8).
--suite-timeout S  with --tests: seconds a suite may run before it is killed as hung (default 300).
--fpc PATH       FPC's command-line compiler for --fcl, --num and --tests (default: DEFAULT_FPC, FPC 3.2.2 of
                 the Lazarus installation).
Every dcc call and every run of the values program has a timeout (TIMEOUT seconds; TESTS_BUILD_TIMEOUT for
the test runner); a timeout is an error.

Exit code: 0 no errors, 1 at least one error or no unit compiled with a compiler, 2 the compilers
(or, for --fcl, --num and --tests, FPC) were not found.
The list of default units grows with the later plans (every unit added reaches only units already
listed or the RTL).
"""
import argparse
import collections
import concurrent.futures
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
# --all leaves out the control unit itself (PREFIX without the dot) and these, which need the LCL or a
# control. AdvanceChart.Images, AdvanceChart.FastBatch and AdvanceChart.DeepSame are not under source/:
# their Lazarus side is in source/lazarus/, which all_units does not read and no dcc path holds, their
# Delphi side in delphi/chart/.
EXCLUDED = ['ToolboxDlg', 'KeyNav']
CORE_PREFIX = 'tyControls.'
CORE_TAG = 'core.'  # how --all names a unit of the core copy
CORE_DIR = os.path.join(ROOT, 'delphi', 'core', 'units')
# --all leaves these out of the core copy: the controller needs the control classes (the LCL's Controls,
# Forms, ExtCtrls)
CORE_EXCLUDED = ['Controller']
# the Delphi-only folders --all compiles every unit of, as (the tag --all names a unit with, the folder),
# in the order they are compiled (each uses only the ones before it, the core copy and the RTL)
DELPHI_DIRS = [('image32.', os.path.join(ROOT, 'delphi', 'image32')),
               ('painter.', os.path.join(ROOT, 'delphi', 'painter')),
               ('chart.', os.path.join(ROOT, 'delphi', 'chart'))]
# the Lazarus side of what exists twice; never on dcc's paths
CORE_LAZARUS_DIR = os.path.join(ROOT, 'delphi', 'core', 'lazarus')
VALUES_DPR = os.path.join(ROOT, 'delphi', 'tests', 'tyadvchart_values.dpr')
FCL_DIR = os.path.join(ROOT, 'delphi', 'fcl')
# dcc's unit and include paths, after source/
DCC_PATH = [os.path.join(ROOT, 'delphi', 'core-delphi'), CORE_DIR, FCL_DIR,
            os.path.join(ROOT, 'delphi', 'painter'), os.path.join(ROOT, 'delphi', 'chart'),
            os.path.join(ROOT, 'delphi', 'image32')]
# what the summaries count, as (the name printed, the folder)
MESSAGE_GROUPS = [('source/', SRC), ('delphi/core/units/', CORE_DIR),
                  ('delphi/painter/', os.path.join(ROOT, 'delphi', 'painter')),
                  ('delphi/chart/', os.path.join(ROOT, 'delphi', 'chart')),
                  ('delphi/image32/', os.path.join(ROOT, 'delphi', 'image32'))]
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
TESTS_DIR = os.path.join(ROOT, 'tests')
# the Lazarus test runner, whose --list --tests --write-expected reads
LAZARUS_RUNNER = os.path.join(TESTS_DIR, 'tyadvchart_tests.exe')
DTESTS_DPR = os.path.join(ROOT, 'delphi', 'tests', 'tyadvchart_dtests.dpr')
FPCUNIT_DIR = os.path.join(ROOT, 'delphi', 'tests', 'fpcunit')
FPCUNIT_DPR = os.path.join(ROOT, 'delphi', 'tests', 'tyadvchart_fpcunit.dpr')
# dcc's unit and include paths for the test runner, after those of --all
TESTS_UNITS = [TESTS_DIR, os.path.join(TESTS_DIR, 'support'), FPCUNIT_DIR]
TESTS_LIST = os.path.join(ROOT, 'delphi', 'tests', 'expected', 'tests.txt')
TESTS_PINNED = os.path.join(ROOT, 'delphi', 'tests', 'expected', 'tests.%s.txt')  # % the dcc compiler
TESTS_OUTCOMES = ('failure', 'error', 'ignored')  # what a pinned line may say; a hang is fixed, not pinned
# what delphi/tests/fpcunit/tyconsolerunner.pas (RunTestsMain) writes on standard error when TY_FP_MASK_FPC=1
MASK_FPC_SAID = ('TY_FP_MASK_FPC=1: invalid operation, division by zero and overflow unmasked, as an FPC '
                 'program starts')
TESTS_BUILD_TIMEOUT = 900

MSG_RE = re.compile(r'\b([EWFH])(\d{4})\b')


def all_units(delphi=False):
    """The core copy first (the chart's units use it), with DELPHI the units of DELPHI_DIRS next (tag and
    full name), then the chart's units: the name after PREFIX, or the full name of one of
    SOURCE_FULL_NAMES. A unit under source/ that is neither stops the script."""
    skip = [CORE_PREFIX + x for x in CORE_EXCLUDED]
    names = sorted(f[:-4] for f in os.listdir(CORE_DIR) if f.endswith('.pas'))
    core = [CORE_TAG + n[len(CORE_PREFIX):] for n in names if n not in skip]
    if delphi:
        for tag, folder in DELPHI_DIRS:
            core += [tag + f[:-4] for f in sorted(os.listdir(folder)) if f.endswith('.pas')]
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


def delphi_dir(unit):
    """The folder of DELPHI_DIRS a unit as all_units names it is in, None for any other unit."""
    for tag, folder in DELPHI_DIRS:
        if unit.startswith(tag):
            return folder
    return None


def unit_name(unit):
    """The Pascal name of a unit as all_units and UNITS name it."""
    if unit.startswith(CORE_TAG):
        return CORE_PREFIX + unit[len(CORE_TAG):]
    for tag, _folder in DELPHI_DIRS:
        if unit.startswith(tag):
            return unit[len(tag):]
    if unit in SOURCE_FULL_NAMES:
        return unit
    return PREFIX + unit


def unit_file(unit):
    """(the folder, the file name) of a unit as all_units and UNITS name it."""
    if unit.startswith(CORE_TAG):
        return CORE_DIR, unit_name(unit) + '.pas'
    return (delphi_dir(unit) or SRC), unit_name(unit) + '.pas'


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


def show_capped(lines, limit, indent='    ', width=None):
    """Prints the first LIMIT of LINES, each cut to WIDTH characters when given, and how many it left out."""
    for line in lines[:limit]:
        print(indent + (line[:width] if width else line))
    if len(lines) > limit:
        print(indent + '... and %d more' % (len(lines) - limit))


def plural(n, word):
    """'1 failure', '2 failures'."""
    return '%d %s%s' % (n, word, '' if n == 1 else 's')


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
            show_capped(diffs, 10)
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
            show_capped(diffs, 10)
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
            show_capped(diffs, 10, width=400)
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
            show_capped(diffs, 10, width=400)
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


# ---- --tests: the neutral test set under Delphi, and the self-test of the fpcunit stand-in ----

def pascal_directives_and_code(text):
    """(the directives of a Pascal text, the text with every comment, directive and string blanked) by the
    lexical rules the neutral units follow: { } and (* *) do not nest, // runs to the end of the line, ''
    is a quote inside a string. The blanks keep the line ends."""
    out = []
    directives = []
    i, n = 0, len(text)

    def blank(s):
        return ''.join(c if c in '\r\n' else ' ' for c in s)
    while i < n:
        c = text[i]
        if c == '{':
            j = text.find('}', i)
            j = n if j < 0 else j + 1
            if text.startswith('{$', i):
                directives.append(text[i:j])
            out.append(blank(text[i:j]))
            i = j
        elif text.startswith('(*', i):
            j = text.find('*)', i + 2)
            j = n if j < 0 else j + 2
            out.append(blank(text[i:j]))
            i = j
        elif text.startswith('//', i):
            j = text.find('\n', i)
            j = n if j < 0 else j
            out.append(blank(text[i:j]))
            i = j
        elif c == "'":
            j = i + 1
            while j < n and text[j] not in '\r\n':
                if text[j] == "'":
                    if j + 1 < n and text[j + 1] == "'":
                        j += 2
                        continue
                    j += 1
                    break
                j += 1
            out.append("'" + ' ' * (j - i - 2) + "'" if j - i >= 2 else blank(text[i:j]))
            i = j
        else:
            out.append(c)
            i += 1
    return directives, ''.join(out)


def neutral_test_set():
    """The neutral test set: the units of tests/ and tests/support/ that include tests/tyadvchart.tests.inc
    (an {$I} or {$INCLUDE} directive naming it), as (unit name, the text without comments, directives and
    strings), tests/ first, each folder sorted by name (TAdvChartDelphiSyntaxTest's NeutralTestSet)."""
    found = []
    for folder in (TESTS_DIR, os.path.join(TESTS_DIR, 'support')):
        for name in sorted(os.listdir(folder)):
            if not name.lower().endswith('.pas'):
                continue
            with open(os.path.join(folder, name), encoding='utf-8', errors='replace') as f:
                text = f.read()
            if 'tyadvchart.tests.inc' not in text.lower():
                continue
            directives, code = pascal_directives_and_code(text)
            for d in directives:
                m = re.match(r'(?is)\{\$(i|include)\s+(.*?)\s*\}$', d)
                if m and re.split(r'[\\/]', m.group(2).strip("'"))[-1].lower() == 'tyadvchart.tests.inc':
                    found.append((name[:-4], code))
                    break
    return found


def registered_suites(units):
    """The suites the units register (RegisterTest(TClass) in their code), lower case."""
    suites = set()
    for _name, code in units:
        for m in re.finditer(r'(?i)\bRegisterTest\s*\(([^()]*)\)', code):
            suites.add(m.group(1).split(',')[-1].strip().lower())
    return suites


def list_lines(output_lines):
    """The tests of a runner's --list (FPC's XML) as 'Suite.Test' lines, in order."""
    stack = []
    tests = []
    for line in output_lines:
        m = re.match(r'\s*<Suite Name="([^"]*)">\s*$', line)
        if m:
            stack.append(m.group(1))
            continue
        if re.match(r'\s*</Suite>\s*$', line):
            if stack:
                stack.pop()
            continue
        m = re.match(r'\s*<Test name="([^"]*)"/>\s*$', line)
        if m:
            tests.append('.'.join(stack + [m.group(1)]))
    return tests


def run_capture(cmd, cwd, timeout, env=None):
    """Runs a program with no input; returns (exit code, output lines, standard error's lines), the lines
    without their carriage returns, the exit code None when it was killed after TIMEOUT seconds, or
    (None, [why], []) when it could not start."""
    try:
        p = subprocess.run(cmd, cwd=cwd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                           timeout=timeout, env=env)
    except subprocess.TimeoutExpired:
        return None, ['timeout after %d seconds' % timeout], []
    except OSError as e:
        return None, ['cannot run %s: %s' % (cmd[0], e)], []
    out = []
    for data in (p.stdout, p.stderr):
        lines = [l.rstrip('\r') for l in data.decode('utf-8', 'replace').split('\n')]
        if lines and lines[-1] == '':
            lines = lines[:-1]
        out.append(lines)
    return p.returncode, out[0], out[1]


def build_dcc_program(exe, tmp, dpr, extra_units):
    """Builds DPR with a dcc compiler into TMP, EXTRA_UNITS after the probe's unit path; returns (the
    program's path, errors)."""
    extra = DCC_PATH + extra_units
    cmd = [exe, '-Q', '-NSSystem;Winapi;System.Win', '--codepage:65001',
           '-U' + ';'.join([SRC, tmp] + extra), '-I' + ';'.join([SRC] + extra), '-NU' + tmp, '-E' + tmp, '-B', dpr]
    try:
        p = subprocess.run(cmd, cwd=os.path.dirname(dpr), stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           timeout=TESTS_BUILD_TIMEOUT)
    except subprocess.TimeoutExpired:
        return None, ['%s does not compile: timeout after %d seconds' % (os.path.basename(dpr), TESTS_BUILD_TIMEOUT)]
    out = p.stdout.decode('utf-8', 'replace').splitlines()
    if p.returncode != 0:
        errs = [l.strip() for l in out if MSG_RE.search(l) and MSG_RE.search(l).group(1) in 'EF']
        return None, ['%s does not compile: %s' % (os.path.basename(dpr), errs[0] if errs else ' | '.join(out[-3:]))]
    return os.path.join(tmp, os.path.splitext(os.path.basename(dpr))[0] + '.exe'), []


def selftest_normalised(lines):
    """A self-test program's output with the times and the code addresses replaced by fixed text."""
    out = []
    for line in lines:
        line = re.sub(r'^( +)\d\d(?::\d\d){0,2}\.\d\d\d(  )', r'\1TIME\2', line)
        line = re.sub(r' Time:\d\d(?::\d\d){0,2}\.\d\d\d N:', ' Time:TIME N:', line)
        line = re.sub(r'(\bat +)\$[0-9A-Fa-f]+$', r'\1$ADDRESS', line)
        out.append(line)
    return out


def selftest(exes, tmp):
    """Builds the fpcunit stand-in's self-test with FPC (its own fpcunit) and with dcc32 and dcc64 (the
    stand-in), runs each with --list and with --all --format=plain, and compares; returns the number of
    errors."""
    env = dict(os.environ)
    for v in ('TY_FP_MASK_FPC', 'TY_RUNNER_TRACE'):
        env.pop(v, None)
    errors = 0
    got = {}
    for c in ['fpc'] + COMPILERS:
        d = os.path.join(tmp, 'fpcunit-' + c)
        os.mkdir(d)
        if c == 'fpc':
            cmd = [exes['fpc'], '-B', '-Fu' + SRC, '-Fi' + SRC, '-FU' + d, '-FE' + d, FPCUNIT_DPR]
            rc, out = run_dcc(cmd, os.path.dirname(FPCUNIT_DPR))
            prog = os.path.join(d, 'tyadvchart_fpcunit.exe')
            errs = []
            if rc != 0:
                bad = [l.strip() for l in out if re.search(r'\b(Error|Fatal):', l)]
                errs = ['tyadvchart_fpcunit.dpr does not compile: ' + (bad[0] if bad else ' | '.join(out[-3:]))]
        else:
            prog, errs = build_dcc_program(exes[c], d, FPCUNIT_DPR, [FPCUNIT_DIR])
        if errs:
            errors += 1
            print('%-9s %-6s %s' % ('fpcunit', c, errs[0]))
            continue
        runs = []
        for args in (['--list'], ['--all', '--format=plain']):
            rc, lines, _ = run_capture([prog] + args, d, TIMEOUT, env)
            runs.append((' '.join(args), rc, selftest_normalised(lines)))
        got[c] = runs
    if 'fpc' not in got:  # FPC's build failed, already counted above
        return errors
    for c in COMPILERS:
        if c not in got:
            continue
        diffs = []
        for (args, rc_fpc, want), (_, rc, lines) in zip(got['fpc'], got[c]):
            if rc != rc_fpc:
                diffs.append('%s: exit code %s, FPC %s' % (args, rc, rc_fpc))
            if len(lines) != len(want):
                diffs.append('%s: %d lines, FPC %d' % (args, len(lines), len(want)))
            for i in range(min(len(lines), len(want))):
                if lines[i] != want[i]:
                    diffs.append('%s, line %d: FPC [%s], %s [%s]' % (args, i + 1, want[i], c, lines[i]))
        if diffs:
            errors += 1
            print('%-9s %-6s SELFTEST DIFFERS FROM FPC (%d differences)' % ('fpcunit', c, len(diffs)))
            show_capped(diffs, 10, width=400)
        else:
            print('%-9s %-6s SELFTEST OK (%s lines as FPC prints them)' % (
                'fpcunit', c, ' and '.join('%d' % len(r[2]) for r in got[c])))
    return errors


def suite_results(suite, tests, rc, lines):
    """The outcome of each test of SUITE (TESTS, its 'Suite.Test' names in order) in a runner's plain report:
    {name: (outcome, the first line of its message)} for the tests that did not pass, the number of run
    tests, and the problems found (empty when the report is whole and consistent and RC is the exit code
    the runner gives for it)."""
    if rc is None:
        return {suite + '.*': ('hang', lines[0] if lines else '')}, 0, []
    numbers = {}
    for line in lines:
        m = re.match(r'Number of (run tests|errors|failures):\s*(\d+)$', line)
        if m and m.group(1) not in numbers:
            numbers[m.group(1)] = int(m.group(2))
    if 'run tests' not in numbers:
        return {}, 0, ['%s: no report (exit code %s); last lines: %s' % (suite, rc, ' | '.join(lines[-3:]))]
    results = {}
    problems = []
    at = 0
    for name in tests:
        test = name[len(suite) + 1:]
        pat = re.compile(r'^ +[0-9:.]+  ' + re.escape(test) + r'(?:  (Failed|Error|Ignored test): ?(.*))?$')
        k = at
        while k < len(lines) and not pat.match(lines[k]):
            k += 1
        if k == len(lines):
            problems.append('%s: not in the report' % name)
            continue
        m = pat.match(lines[k])
        at = k + 1
        if m.group(1):
            results[name] = ({'Failed': 'failure', 'Error': 'error', 'Ignored test': 'ignored'}[m.group(1)],
                             m.group(2))
    counted = {o: sum(1 for v in results.values() if v[0] == o) for o in ('failure', 'error')}
    if (numbers.get('run tests'), numbers.get('errors'), numbers.get('failures')) != (
            len(tests) - sum(1 for p in problems if p.endswith('not in the report')), counted['error'],
            counted['failure']):
        problems.append('%s: the report says run %s, errors %s, failures %s; its lines say otherwise' % (
            suite, numbers.get('run tests'), numbers.get('errors'), numbers.get('failures')))
    # The runner's exit code is FPC's (tyconsolerunner.pas, TProgressWriter.GetExitCode, as consoletestrunner
    # does): 1 when a test failed, 2 when one raised an error, 3 for both, else 0; an ignored test counts as
    # neither. A whole report with another code is a process that died after writing it.
    want = (1 if counted['failure'] else 0) | (2 if counted['error'] else 0)
    if rc != want:
        problems.append('%s: exit code %s, but the runner gives %d for %s and %s (did it die after its '
                        'report?)' % (suite, rc, want, plural(counted['failure'], 'failure'),
                                      plural(counted['error'], 'error')))
    return results, numbers['run tests'], problems


def run_suites(prog, suites, tests_of, jobs, timeout, env):
    """Runs every suite of SUITES in a process of its own, JOBS at a time; returns ({name: (outcome, message)}
    for every test that did not pass and every hung suite, run tests, problems, how many suites wrote
    MASK_FPC_SAID on standard error). With TY_FP_MASK_FPC=1 in ENV, a suite that ran to its end without
    writing it is a problem: the variable did not take effect."""
    masked = env.get('TY_FP_MASK_FPC') == '1'

    def one(suite):
        rc, lines, err = run_capture([prog, '--suite=' + suite, '--format=plain'], TESTS_DIR, timeout, env)
        r, n, p = suite_results(suite, tests_of[suite], rc, lines)
        said = MASK_FPC_SAID in err
        if masked and rc is not None and not said:
            p.append('%s: run with TY_FP_MASK_FPC=1, but the runner did not write on standard error: %s'
                     % (suite, MASK_FPC_SAID))
        return r, n, p, said
    results, run, problems, said = {}, 0, [], 0
    with concurrent.futures.ThreadPoolExecutor(max_workers=jobs) as pool:
        for r, n, p, s in pool.map(one, suites):
            results.update(r)
            run += n
            problems += p
            said += s
    return results, run, problems, said


def read_pinned(path):
    """{name: (outcome, why)} and the names in the order of the file, from a pinned file; (None, why) when it
    cannot be read."""
    pinned = {}
    order = []
    for n, line in enumerate(read_lines(path), 1):
        parts = line.split('\t')
        if len(parts) != 3:
            return None, '%s, line %d: not three tab-separated fields' % (os.path.relpath(path, ROOT), n)
        pinned[parts[0]] = (parts[1], parts[2])
        order.append(parts[0])
    return (pinned, order), ''


def pinned_order_key(order):
    """The sort key of a pinned line: its place in tests.txt (a hung suite where its first test is)."""
    index = {}
    for i, name in enumerate(order):
        index.setdefault(name, i)
        index.setdefault(name.split('.', 1)[0] + '.*', i)
    return lambda name: index.get(name, len(index))


def compare_pinned_tests(results, pinned):
    """The differences between what did not pass (RESULTS) and the pinned lines (PINNED)."""
    diffs = []
    for name in sorted(set(results) | set(pinned)):
        if name not in pinned:
            diffs.append('%s: %s and not pinned (%s)' % (name, results[name][0], results[name][1][:200]))
        elif name not in results:
            diffs.append('%s: pinned as %s, but it passed' % (name, pinned[name][0]))
        elif results[name][0] != pinned[name][0]:
            diffs.append('%s: pinned as %s, but %s (%s)' % (name, pinned[name][0], results[name][0],
                                                             results[name][1][:200]))
    for name, (outcome, why) in sorted(pinned.items()):
        if outcome == 'hang':
            diffs.append('%s: pinned as hang, which is refused: a hang is fixed, not pinned' % name)
        elif outcome not in TESTS_OUTCOMES:
            diffs.append('%s: outcome %s is none of %s' % (name, outcome, ', '.join(TESTS_OUTCOMES)))
        if why.strip() in ('', 'TODO'):
            diffs.append('%s: no reason given (%s)' % (name, why or 'empty'))
    return diffs


def main_tests(args, exes, tmp):
    """--tests; returns the number of errors."""
    errors = 0
    if args.write_expected:
        if not os.path.isfile(LAZARUS_RUNNER):
            print('the Lazarus test runner %s is not there: build tests/tyadvchart_tests.lpi first'
                  % os.path.relpath(LAZARUS_RUNNER, ROOT))
            return 1
        rc, lines, _ = run_capture([LAZARUS_RUNNER, '--list'], TESTS_DIR, TIMEOUT)
        suites = registered_suites(neutral_test_set())
        expected = [t for t in list_lines(lines) if t.split('.', 1)[0].lower() in suites]
        if rc != 0 or not expected:
            print('the Lazarus test runner --list: exit code %s, %d tests of the set' % (rc, len(expected)))
            return 1
        found = {t.split('.', 1)[0].lower() for t in expected}
        if found != suites:
            print('suites registered by the set but not in the Lazarus runner\'s list: '
                  + ', '.join(sorted(suites - found)))
            return 1
        print('%-9s %-6s %d tests in %d suites (the Lazarus runner\'s --list)' % ('tests', 'fpc', len(expected),
                                                                                  len(found)))
        old = {}
        for c in COMPILERS:
            if os.path.isfile(TESTS_PINNED % c):
                p, why = read_pinned(TESTS_PINNED % c)
                old[c] = p[0] if p else {}
    else:
        for path in [TESTS_LIST] + [TESTS_PINNED % c for c in COMPILERS]:
            if not os.path.isfile(path):
                print('no expected file: ' + path + ' (write it with --tests --write-expected)')
                return 1
        expected = read_lines(TESTS_LIST)
    pinned = {}
    if not args.write_expected:
        for c in COMPILERS:
            p, why = read_pinned(TESTS_PINNED % c)
            if p is None:
                print(why)
                return 1
            pinned[c] = p[0]
            key = pinned_order_key(expected)
            if p[1] != sorted(p[1], key=key):
                errors += 1
                print('%s: the lines are not in the order of tests.txt' % os.path.relpath(TESTS_PINNED % c, ROOT))
    suites = []
    tests_of = {}
    for t in expected:
        s = t.split('.', 1)[0]
        if s not in tests_of:
            suites.append(s)
            tests_of[s] = []
        tests_of[s].append(t)
    errors += selftest(exes, tmp)
    env = dict(os.environ)
    for v in ('TY_FP_MASK_FPC', 'TY_RUNNER_TRACE'):
        env.pop(v, None)
    runs = {}
    placed = []
    try:
        for c in COMPILERS:
            d = os.path.join(tmp, 'tests-' + c)
            os.mkdir(d)
            prog, errs = build_dcc_program(exes[c], d, DTESTS_DPR, TESTS_UNITS)
            if errs:
                errors += 1
                print('%-9s %-6s %s' % ('tests', c, errs[0]))
                continue
            placed_prog = os.path.join(TESTS_DIR, 'tyadvchart_dtests_%s.exe' % c)
            shutil.copyfile(prog, placed_prog)
            placed.append(placed_prog)
            rc, lines, _ = run_capture([placed_prog, '--list'], TESTS_DIR, TIMEOUT, env)
            listed = list_lines(lines)
            if rc != 0 or listed != expected:
                errors += 1
                print('%-9s %-6s --list DIFFERS from %s (exit code %s, %d tests, expected %d)' % (
                    'tests', c, os.path.relpath(TESTS_LIST, ROOT), rc, len(listed), len(expected)))
                for i in range(max(len(listed), len(expected))):
                    a = listed[i] if i < len(listed) else '(none)'
                    b = expected[i] if i < len(expected) else '(none)'
                    if a != b:
                        print('    line %d: expected %s, got %s' % (i + 1, b, a))
                        break
                continue
            for label, extra in ((c, {}), (c + ' (TY_FP_MASK_FPC=1)', {'TY_FP_MASK_FPC': '1'})):
                if c == 'dcc32' and extra:
                    continue
                e = dict(env)
                e.update(extra)
                results, run, problems, said = run_suites(placed_prog, suites, tests_of, args.jobs,
                                                          args.suite_timeout, e)
                runs[label] = results
                count = lambda o: sum(1 for v in results.values() if v[0] == o)
                print('tests %s: run %d, ignored %d, failures %d, errors %d, hangs %d' % (
                    label, run, count('ignored'), count('failure'), count('error'), count('hang')))
                if extra:
                    print('tests %s: %d of %d suites wrote on standard error: %s' % (label, said, len(suites),
                                                                                   MASK_FPC_SAID))
                if problems:
                    errors += 1
                    show_capped(problems, 10, indent='    ')
                    continue
                if args.write_expected:
                    continue
                diffs = compare_pinned_tests(results, pinned[c])
                if diffs:
                    errors += 1
                    print('%-9s %-6s RESULTS DIFFER FROM %s (%d differences)' % (
                        'tests', label, os.path.relpath(TESTS_PINNED % c, ROOT), len(diffs)))
                    show_capped(diffs, 20)
                else:
                    print('%-9s %-6s RESULTS AS PINNED (%d lines)' % ('tests', label, len(pinned[c])))
    finally:
        for p in placed:
            try:
                os.remove(p)
            except OSError:
                pass
    if args.write_expected:
        outcomes = {k: {name: v[0] for name, v in r.items()} for k, r in runs.items()}
        if 'dcc64' in runs and 'dcc64 (TY_FP_MASK_FPC=1)' in runs and \
                outcomes['dcc64'] != outcomes['dcc64 (TY_FP_MASK_FPC=1)']:
            errors += 1
            print('dcc64 gives other outcomes with TY_FP_MASK_FPC=1:')
            a, b = outcomes['dcc64'], outcomes['dcc64 (TY_FP_MASK_FPC=1)']
            for name in sorted(set(a) | set(b)):
                if a.get(name) != b.get(name):
                    print('    %s: %s / %s' % (name, a.get(name, 'passed'), b.get(name, 'passed')))
        hung = sorted('%s: %s' % (label, name) for label, r in runs.items() for name, v in r.items()
                      if v[0] == 'hang')
        if hung:
            errors += 1
            print('suites that hung (a hang is fixed, not pinned, so none is written):')
            show_capped(hung, 20)
        if errors or any(c not in runs for c in COMPILERS):
            print('nothing written')
            return errors or 1
        write_lines(TESTS_LIST, expected)
        print('%-9s %-6s wrote %s (%d lines)' % ('tests', 'fpc', os.path.relpath(TESTS_LIST, ROOT), len(expected)))
        key = pinned_order_key(expected)
        for c in COMPILERS:
            lines = []
            for name in sorted(runs[c], key=key):
                outcome = runs[c][name][0]
                prev = old.get(c, {}).get(name)
                why = prev[1] if prev and prev[0] == outcome else 'TODO'
                lines.append('%s\t%s\t%s' % (name, outcome, why))
            write_lines(TESTS_PINNED % c, lines)
            print('%-9s %-6s wrote %s (%d lines, %d of them TODO)' % (
                'tests', c, os.path.relpath(TESTS_PINNED % c, ROOT), len(lines),
                sum(1 for l in lines if l.endswith('\tTODO'))))
    return errors


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--bin', default=DEFAULT_BIN, help='Delphi bin directory (default: %(default)s)')
    ap.add_argument('--verbose', action='store_true', help='print the error and warning lines')
    ap.add_argument('--standins', help='folder of compile-only stand-ins, last on the unit and include paths')
    ap.add_argument('--all', action='store_true',
                    help="compile every neutral unit, the core copy and the units of delphi/image32, "
                         "delphi/painter and delphi/chart")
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
    ap.add_argument('--tests', action='store_true',
                    help='build delphi/tests/tyadvchart_dtests.dpr with dcc32 and dcc64, run every suite of the '
                         'neutral test set, compare with delphi/tests/expected/tests*.txt; and the fpcunit '
                         "stand-in's self-test")
    ap.add_argument('--jobs', type=int, default=8, help='with --tests: suites run at the same time (default 8)')
    ap.add_argument('--suite-timeout', type=int, default=300,
                    help='with --tests: seconds before a suite counts as hung (default 300)')
    ap.add_argument('--write-expected', action='store_true',
                    help="with --fcl: write FPC's output to delphi/tests/expected/fcl.txt and the informational "
                         "lines dcc32 and dcc64 print differently to fcl.dcc32.txt and fcl.dcc64.txt; with --num: "
                         "the same for num.txt, num.dcc32.txt and num.dcc64.txt; with --core: "
                         "write those lines to core.dcc32.txt and core.dcc64.txt; with --tests: tests.txt from "
                         "the Lazarus runner's --list and the tests that did not pass to tests.dcc32.txt and "
                         "tests.dcc64.txt")
    ap.add_argument('--fpc', default=DEFAULT_FPC, help="FPC's command-line compiler (default: %(default)s)")
    args = ap.parse_args()
    modes = [m for m in ('fcl', 'num', 'core', 'tests') if getattr(args, m)]
    if args.write_expected and not modes:
        ap.error('--write-expected needs --fcl, --num, --core or --tests')
    if args.jobs < 1 or args.suite_timeout < 1:
        ap.error('--jobs and --suite-timeout must be at least 1')
    if len(modes) > 1:
        ap.error('--%s does not go with %s' % (modes[0], ' or '.join('--' + m for m in modes[1:])))
    if modes and (args.all or args.values or args.standins):
        ap.error('--fcl, --num, --core and --tests do not go with --all, --values or --standins')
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
    if (args.fcl or args.num or args.tests) and not os.path.isfile(args.fpc):
        print('FPC not found: ' + args.fpc)
        print('Give its command-line compiler with --fpc.')
        return 2
    if modes:
        exes['fpc'] = args.fpc
        tmp = tempfile.mkdtemp(prefix='delphi-probe-')
        try:
            if args.core:
                errors = main_core(args, exes, tmp)
            elif args.tests:
                errors = main_tests(args, exes, tmp)
            else:
                errors = main_transcript(args, exes, tmp, modes[0])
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
    units = all_units(delphi=True) if args.all else UNITS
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
