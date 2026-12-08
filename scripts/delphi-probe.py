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
    python scripts/delphi-probe.py --paint [--bench | --write-expected] [--verbose] [--pcp DIR]
                                   [--lazbuild PATH] [--bin <Delphi bin directory>]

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
--paint          the painter under Delphi against TyControls' (decision 12 of plan
                 2026-12-07-delphi-phase2-painter). Builds delphi/tests/tyadvchart_paint.dpr (scenes in its
                 .inc files) with FPC against TyControls' painter -- lazbuild with the private Lazarus
                 configuration --pcp, which must link TyControls, BGRABitmap and this tree's packages, from a
                 copy of the program in a temporary folder (lazbuild never runs with --skip-dependencies left
                 out, nor in the repository) -- and with dcc32 and dcc64 against delphi/painter. Runs each
                 program twice at the same time, 'scenes' (every scene as a raw RGBA picture) and 'text' (the
                 text transcript), and checks: every member of the painter that the chart references
                 (PAINT_MEMBERS, the painter census' members.tsv when it is there) and every operator
                 tyControls.PainterMath's BlendOpOf knows is named in a scene source (the program's .inc
                 files but PAINT_NOT_SCENES), else it lists what is missing; FPC's, dcc32's and dcc64's
                 transcripts equal delphi/tests/expected/paint.text.txt line by line; and every scene of
                 dcc32 and dcc64 against FPC's: d is the largest of a pixel's four channel differences, mad
                 the mean d, and a pixel with d > PAINT_NEAR is an isolated difference when the other
                 picture has no pixel within PAINT_NEAR on all four channels in its 3x3 neighbourhood
                 (counted both ways); a scene passes with mad <= PAINT_MAD and isolated differences <=
                 PAINT_ISOLATED per cent of its pixels. A scene that does not pass must be pinned in
                 delphi/tests/expected/paint.dcc32.txt or paint.dcc64.txt, one per line as '<scene><tab>
                 <mad><tab><isolated %><tab><why>' (the numbers with three decimals, the scenes sorted);
                 a pinned scene that passes, whose numbers moved, or whose why is empty or TODO fails. Prints
                 per compiler the scenes drawn, the transcript's result and the scenes' (with --verbose,
                 every scene's numbers).
--bench          with --paint: decision 13's workloads instead (a typical frame, 5 polylines of 2000 points,
                 20000 scatter symbols, 600 bars, 300 texts at 12 px, and through the chart's Render a large
                 bar series of 20000 and a large scatter of 50000, all at 1200 x 800; the program's
                 --bench: 3 runs to warm up, then the median of 15), for FPC against TyControls' painter,
                 dcc64, dcc32 (informational) and FPC against the carved painter: the TyControls tree --pcp
                 links, copied and carved by scripts/core-copy-check.py carve, built in a private
                 configuration of its own. The four programs run BENCH_ROUNDS times in turn (the two FPC
                 programs back to back, which first changing from round to round), and each workload takes
                 the least of a program's medians. dcc64 must be no slower than FPC, and the carved FPC no
                 slower than BENCH_CARVED times FPC, per workload. Prints one table.
--pcp DIR        with --paint: the private Lazarus configuration (default: the environment variable
                 TY_PCP).
--lazbuild PATH  with --paint: lazbuild (default: DEFAULT_LAZBUILD, that of the Lazarus installation).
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
                 differ. With --paint: writes FPC's transcript to delphi/tests/expected/paint.text.txt and
                 the scenes that do not pass to paint.dcc32.txt and paint.dcc64.txt, a scene pinned before
                 keeping its why and a new one getting TODO (and the run fails until it is filled in); it
                 writes nothing when a program does not build or run, or dcc's transcript differs from FPC's.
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


# ---- --paint: the paint scenes, FPC (TyControls' painter) against dcc32 and dcc64 (delphi/painter) ----

PAINT_DIR = os.path.join(ROOT, 'delphi', 'tests')
PAINT_DPR = os.path.join(PAINT_DIR, 'tyadvchart_paint.dpr')
PAINT_LPI = os.path.join(PAINT_DIR, 'tyadvchart_paint.lpi')
PAINT_TEXT = os.path.join(ROOT, 'delphi', 'tests', 'expected', 'paint.text.txt')
PAINT_PINNED = os.path.join(ROOT, 'delphi', 'tests', 'expected', 'paint.%s.txt')  # % the dcc compiler
PAINT_END = 'PAINT END'
BENCH_END = 'BENCH END'
# the program's includes that are no scene sources for the coverage check: the workloads, and the text cases
# (data the transcript reads)
PAINT_NOT_SCENES = ['tyadvchart_paint.bench.inc', 'tyadvchart_paint.textcases.inc']
PAINT_BUILD_TIMEOUT = 1800
PAINT_RUN_TIMEOUT = 900
# plan decision 12, fixed: d = the largest of a pixel's four channel differences; mad = the mean d; a pixel is
# an isolated difference when d > PAINT_NEAR and one of the two pictures has no pixel within PAINT_NEAR on all
# four channels of the other's pixel in its 3x3 neighbourhood; a scene passes with mad <= PAINT_MAD and
# isolated differences <= PAINT_ISOLATED per cent of its pixels
PAINT_NEAR = 32
PAINT_MAD = 2.0
PAINT_ISOLATED = 0.1
# plan decision 13: the workloads; dcc64 no slower than FPC, and FPC against the carved painter no slower than
# BENCH_CARVED times FPC against the original
BENCH_WORKLOADS = ['frame', 'polylines', 'scatter', 'bars', 'texts', 'largebars', 'largescatter']
BENCH_CARVED = 1.05
# one pass of each program is not steady enough on a desktop machine: over three probe runs of one pass each
# (2026-12-08) the carved/original ratio of a workload moved between 0.84 and 1.28, and which workload broke
# the rule changed from run to run. So the programs run this many times in turn and each workload takes the
# least of its medians, what the machine gives when nothing else disturbs it.
BENCH_ROUNDS = 5
DEFAULT_LAZBUILD = r'C:\lazarus\lazbuild.exe'
CORE_COPY_CHECK = os.path.join(ROOT, 'scripts', 'core-copy-check.py')
PAINTERMATH = os.path.join(CORE_DIR, 'tyControls.PainterMath.pas')
# the painter's members the chart references (TyControls 591575de's tyControls.Painter: every row of the
# painter census' members.tsv, 2026-12-07); each must be named in the code of a scene source. When the census
# is there (docs/superpowers is not published), --paint checks that this is its list.
PAINT_MEMBERS = [
    'TTyFillRule', 'tfrNonZero', 'tfrEvenOdd', 'tlcButt', 'tlcRound', 'tlcSquare', 'tljMiter', 'tljRound',
    'tljBevel', 'TTyVecPoint', 'TTyCanvasScale', 'TTyPainter', 'Create', 'Opacity', 'BeginPaint', 'BeginPaintOn',
    'BeginPaintOnScaled', 'DeviceScale', 'EndPaint', 'Scale', 'MeasureText', 'FillBackground', 'StrokeBorder',
    'DropShadow', 'DrawText', 'Bitmap', 'PPI', 'ScaleF', 'BeginPath', 'ClosePath', 'MoveTo', 'LineTo', 'CurveTo',
    'QuadTo', 'ArcTo', 'PolylineTo', 'RectPath', 'RoundRectPath', 'EllipsePath', 'CirclePath', 'SvgPath',
    'SvgPathIn', 'FillPath', 'FillPathGradient', 'FillPathPattern', 'FillPathWith', 'StrokePath', 'StrokePathKept',
    'FastStrokes', 'StrokePathByDistance', 'StrokePathGradient', 'PathBounds', 'SetLineDash', 'SetLineCap',
    'SetLineJoin', 'SetPenMatrix', 'SaveState', 'RestoreState', 'Translate', 'RotateBy', 'ScaleBy', 'ResetTransform',
    'ClipPath', 'ClipRect', 'SetElementAlpha', 'SetShadow', 'ClearShadow', 'CastShadowOf', 'SetBlendMode',
    'TextBaseline', 'DrawTextRotated', 'TyCanvasDeviceScale', 'TyCanvasRect', 'TyDrawRasterBitmap', 'TyColorToBGRA',
    'TyPinBgraRandom', 'TyUnpinBgraRandom', 'TyWrapTextToWidth', 'TyMeasureTextBlock', 'TyMeasureRenderedTextWidth',
    'TyInvalidateTextMeasureCache', 'TyTextMeasureGeneration', 'TyFallbackFontName', 'TyFallbackFontSize']
PAINT_CENSUS = os.path.join(ROOT, 'docs', 'superpowers', 'research', '2026-12-07-painter-census', 'members.tsv')


def pascal_strings(text):
    """The string literals of a Pascal text outside its comments, '' read as one quote (the lexical rules of
    pascal_directives_and_code; #nn escapes and concatenations are not joined)."""
    strings = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == '{':
            j = text.find('}', i)
            i = n if j < 0 else j + 1
        elif text.startswith('(*', i):
            j = text.find('*)', i + 2)
            i = n if j < 0 else j + 2
        elif text.startswith('//', i):
            j = text.find('\n', i)
            i = n if j < 0 else j
        elif c == "'":
            j = i + 1
            s = []
            while j < n and text[j] not in '\r\n':
                if text[j] == "'":
                    if j + 1 < n and text[j + 1] == "'":
                        s.append("'")
                        j += 2
                        continue
                    j += 1
                    break
                s.append(text[j])
                j += 1
            strings.append(''.join(s))
            i = j
        else:
            i += 1
    return strings


def blend_operators():
    """The canvas operators the painter knows: the names tyControls.PainterMath's BlendOpOf maps to a code other
    than 0, in its order."""
    with open(PAINTERMATH, encoding='utf-8') as f:
        text = f.read()
    text = text[text.find('implementation'):]
    m = re.search(r'(?is)\bfunction BlendOpOf\b.*?\bbegin\b(.*?)\bend;', text)
    if not m:
        return []
    return [name for name, code in re.findall(r"m = '([^']*)' then Result := (\d+)", m.group(1)) if code != '0']


def paint_sources():
    """The scene sources, as (file name, text): the program and its includes but PAINT_NOT_SCENES."""
    out = []
    for name in sorted(os.listdir(PAINT_DIR)):
        if name != os.path.basename(PAINT_DPR) and not (name.startswith('tyadvchart_paint.') and name.endswith('.inc')):
            continue
        if name in PAINT_NOT_SCENES:
            continue
        with open(os.path.join(PAINT_DIR, name), encoding='utf-8', errors='replace') as f:
            out.append((name, f.read()))
    return out


def paint_coverage():
    """The coverage check: every member of PAINT_MEMBERS named in the code of a scene source (a word, any letter
    case, outside comments and strings), every blend operator a string of one. Prints a line; returns the
    problems."""
    problems = []
    if os.path.isfile(PAINT_CENSUS):
        census = [l.split('\t')[0] for l in read_lines(PAINT_CENSUS)[1:] if l.strip()]
        if census != PAINT_MEMBERS:
            problems.append('PAINT_MEMBERS is not the list of %s (%s)' % (
                os.path.relpath(PAINT_CENSUS, ROOT), ', '.join(sorted(set(census) ^ set(PAINT_MEMBERS))) or 'order'))
    sources = paint_sources()
    code = '\n'.join(pascal_directives_and_code(text)[1] for _, text in sources)
    strings = set()
    for _, text in sources:
        strings.update(s.lower() for s in pascal_strings(text))
    missing = [m for m in PAINT_MEMBERS if not re.search(r'(?i)\b%s\b' % re.escape(m), code)]
    ops = blend_operators()
    if len(ops) != 25:
        problems.append('%s: BlendOpOf names %d operators, expected 25' % (os.path.relpath(PAINTERMATH, ROOT), len(ops)))
    missing_ops = [o for o in ops if o not in strings]
    if missing:
        problems.append('members of the painter no scene names: ' + ', '.join(missing))
    if missing_ops:
        problems.append('blend operators no scene names: ' + ', '.join(missing_ops))
    print('paint coverage: %d members, %d blend operators, %d scene sources: %s' % (
        len(PAINT_MEMBERS), len(ops), len(sources), 'every one named' if not (missing or missing_ops) else
        '%d members and %d operators not named' % (len(missing), len(missing_ops))))
    return problems


def pcp_links(pcp):
    """{lower-case package name: .lpk file} of a private configuration's package links."""
    import xml.etree.ElementTree as ElementTree
    root = ElementTree.parse(os.path.join(pcp, 'packagefiles.xml')).getroot()
    links = {}
    for item in root.findall('UserPkgLinks/*'):
        name, filename = item.find('Name'), item.find('Filename')
        if name is not None and filename is not None:
            links[name.get('Value', '').lower()] = filename.get('Value', '')
    return links


def lazbuild(args, pcp, arguments, cwd, log_path):
    """Every lazbuild call goes through here: a private configuration, never the dependencies, never with the
    repository as the current folder. Returns the exit code (None: out of time)."""
    where = os.path.normcase(os.path.abspath(cwd))
    if where == os.path.normcase(ROOT) or where.startswith(os.path.normcase(ROOT) + os.sep):
        raise SystemExit('lazbuild would run in the repository: ' + cwd)
    cmd = [args.lazbuild, '--pcp=' + pcp, '--skip-dependencies'] + arguments
    with open(log_path, 'wb') as log:
        try:
            return subprocess.run(cmd, cwd=cwd, stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT,
                                  timeout=PAINT_BUILD_TIMEOUT).returncode
        except subprocess.TimeoutExpired:
            return None


def lazbuild_errors(log_path, limit=5):
    """The error lines of a lazbuild log, else its last lines."""
    with open(log_path, 'rb') as f:
        lines = [l.decode('utf-8', 'replace').strip() for l in f]
    return [l[:300] for l in lines if re.search(r'\b(Error|Fatal):', l)][:limit] or lines[-3:]


def paint_build_fpc(args, pcp, tmp, label):
    """Builds the paint program with lazbuild under the private configuration PCP, from a copy of its files in
    TMP; returns (the program, errors)."""
    src = os.path.join(tmp, 'src')
    os.makedirs(src)
    for name in os.listdir(PAINT_DIR):
        if name.startswith('tyadvchart_paint.') and name.endswith(('.dpr', '.lpi', '.inc')):
            shutil.copyfile(os.path.join(PAINT_DIR, name), os.path.join(src, name))
    # the chart's own units (the large batches, tyadvchart_paint.large.inc) come from source/ and
    # source/lazarus/, which the lpi names from delphi/tests/: the copy names them absolutely
    lpi = os.path.join(src, os.path.basename(PAINT_LPI))
    with open(lpi, 'rb') as f:
        text = f.read()
    text = text.replace(b'../../source', os.path.join(ROOT, 'source').replace('\\', '/').encode('utf-8'))
    with open(lpi, 'wb') as f:
        f.write(text)
    log = os.path.join(tmp, 'lazbuild.log')
    code = lazbuild(args, pcp, [os.path.join(src, os.path.basename(PAINT_LPI))], tmp, log)
    if code != 0:
        return None, ['%s: lazbuild %s: %s' % (label, 'ran out of time' if code is None else 'exit code %d' % code,
                                               ' | '.join(lazbuild_errors(log)))]
    prog = os.path.join(src, 'tyadvchart_paint.exe')
    if not os.path.isfile(prog):
        return None, ['%s: lazbuild wrote no %s' % (label, prog)]
    return prog, []


def paint_build_dcc(exe, tmp):
    """Builds the paint program with a dcc compiler and the probe's paths; returns (the program, errors)."""
    try:
        p = subprocess.run([exe] + dcc_args(tmp, None) + ['-B', PAINT_DPR], cwd=PAINT_DIR, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=PAINT_BUILD_TIMEOUT)
    except subprocess.TimeoutExpired:
        return None, ['does not compile: timeout after %d seconds' % PAINT_BUILD_TIMEOUT]
    out = p.stdout.decode('utf-8', 'replace').splitlines()
    if p.returncode != 0:
        errs = [l.strip() for l in out if MSG_RE.search(l) and MSG_RE.search(l).group(1) in 'EF']
        return None, ['does not compile: ' + (errs[0] if errs else ' | '.join(out[-3:]))]
    return os.path.join(tmp, 'tyadvchart_paint.exe'), []


def paint_part(prog, part, outdir):
    """Runs one part of the paint program ('scenes' or 'text') into OUTDIR; returns (its output lines, errors)."""
    os.makedirs(outdir, exist_ok=True)
    rc, lines, err = run_capture([prog, part, outdir], outdir, PAINT_RUN_TIMEOUT)
    if rc is None:
        return None, ['%s: %s' % (part, lines[0])]
    if rc != 0 or not lines or lines[-1] != PAINT_END:
        return None, ['%s: exit code %s, last lines: %s' % (part, rc, ' | '.join((lines + err)[-5:]))]
    return lines, []


def paint_runs(progs, tmp):
    """Runs both parts of every program in PROGS ({compiler: program}) at the same time, each part in a
    process of its own (the program's header says why); returns {compiler: ({scene: (width, height)}, the
    scenes that raised, the text transcript's lines, the scenes' folder, errors)}."""
    jobs = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=2 * len(progs) or 1) as pool:
        for c, prog in progs.items():
            for part in ('scenes', 'text'):
                jobs[(c, part)] = pool.submit(paint_part, prog, part, os.path.join(tmp, 'paint-%s-%s' % (c, part)))
    out = {}
    for c in progs:
        lines, errs = jobs[(c, 'scenes')].result()
        tlines, terrs = jobs[(c, 'text')].result()
        errs = errs + terrs
        scenes = {}
        raised = []
        for line in lines or []:
            m = re.match(r'scene (\S+) (\d+)x(\d+)$', line)
            if m:
                scenes[m.group(1)] = (int(m.group(2)), int(m.group(3)))
                continue
            m = re.match(r'scene (\S+) raises (.*)$', line)
            if m:
                raised.append('%s raises %s' % (m.group(1), m.group(2)))
        text = read_lines(os.path.join(tmp, 'paint-%s-text' % c, 'text.txt')) if tlines else None
        out[c] = (scenes, raised, text, os.path.join(tmp, 'paint-%s-scenes' % c), errs)
    return out


def read_rgba(path):
    """(width, height, the RGBA bytes) of a scene's picture."""
    with open(path, 'rb') as f:
        data = f.read()
    w = int.from_bytes(data[0:4], 'little', signed=True)
    h = int.from_bytes(data[4:8], 'little', signed=True)
    if w < 0 or h < 0 or len(data) != 8 + w * h * 4:
        raise ValueError('%s: not a %d x %d raw RGBA picture' % (path, w, h))
    return w, h, data[8:]


def paint_metric(w, h, a, b):
    """Decision 12 over two RGBA pictures of W x H: (mad, isolated differences in per cent, the largest d)."""
    def near(s, t, x, y):
        i = (y * w + x) * 4
        p0, p1, p2, p3 = s[i], s[i + 1], s[i + 2], s[i + 3]
        for yy in (y - 1, y, y + 1):
            if 0 <= yy < h:
                for xx in (x - 1, x, x + 1):
                    if 0 <= xx < w:
                        k = (yy * w + xx) * 4
                        if (abs(p0 - t[k]) <= PAINT_NEAR and abs(p1 - t[k + 1]) <= PAINT_NEAR
                                and abs(p2 - t[k + 2]) <= PAINT_NEAR and abs(p3 - t[k + 3]) <= PAINT_NEAR):
                            return True
        return False
    n = w * h
    if n == 0:
        return 0.0, 0.0, 0
    total = 0
    isolated = 0
    largest = 0
    stride = w * 4
    for y in range(h):
        row = y * stride
        if a[row:row + stride] == b[row:row + stride]:
            continue
        for x in range(w):
            i = row + x * 4
            d = max(abs(a[i] - b[i]), abs(a[i + 1] - b[i + 1]), abs(a[i + 2] - b[i + 2]), abs(a[i + 3] - b[i + 3]))
            if d == 0:
                continue
            total += d
            if d > largest:
                largest = d
            if d > PAINT_NEAR and (not near(a, b, x, y) or not near(b, a, x, y)):
                isolated += 1
    return total / n, isolated * 100.0 / n, largest


def paint_passes(mad, isolated):
    return mad <= PAINT_MAD and isolated <= PAINT_ISOLATED


def paint_numbers(mad, isolated):
    """The two numbers as a pinned line holds them."""
    return '%.3f' % mad, '%.3f' % isolated


def read_paint_pinned(path):
    """({scene: (mad, isolated, why)}, the scenes in the file's order) from a pinned file; (None, why) when it
    cannot be read."""
    pinned = {}
    order = []
    for n, line in enumerate(read_lines(path), 1):
        parts = line.split('\t')
        if len(parts) != 4:
            return None, '%s, line %d: not four tab-separated fields' % (os.path.relpath(path, ROOT), n)
        pinned[parts[0]] = (parts[1], parts[2], parts[3])
        order.append(parts[0])
    return (pinned, order), ''


def paint_compare(c, scenes, fpc_dir, dcc_dir, pinned, verbose):
    """Every scene of DCC_DIR against FPC's by decision 12; returns ({scene: (mad, isolated, largest d)},
    problems). Prints a line per scene that does not pass (every scene with VERBOSE)."""
    results = {}
    problems = []
    for name in sorted(scenes):
        w, h, a = read_rgba(os.path.join(fpc_dir, name + '.rgba'))
        path = os.path.join(dcc_dir, name + '.rgba')
        if not os.path.isfile(path):
            problems.append('%s: no picture' % name)
            continue
        w2, h2, b = read_rgba(path)
        if (w, h) != (w2, h2):
            problems.append('%s: %d x %d, FPC\'s %d x %d' % (name, w2, h2, w, h))
            continue
        mad, iso, largest = paint_metric(w, h, a, b)
        results[name] = (mad, iso, largest)
        nums = paint_numbers(mad, iso)
        state = 'pass' if paint_passes(mad, iso) else 'FAIL'
        if name in pinned:
            pm, pi, why = pinned[name]
            if state == 'pass':
                problems.append('%s: pinned (mad %s, isolated %s%%), but it passes (%s, %s%%)' % (
                    name, pm, pi, nums[0], nums[1]))
            elif (pm, pi) != nums:
                problems.append('%s: pinned at mad %s, isolated %s%%; now %s, %s%%' % (name, pm, pi, nums[0], nums[1]))
            if why.strip() in ('', 'TODO'):
                problems.append('%s: pinned with no reason (%s)' % (name, why or 'empty'))
            state = 'pinned'
        elif state != 'pass':
            problems.append('%s: mad %s, isolated %s%% (largest d %d): it fails and is not pinned' % (
                name, nums[0], nums[1], largest))
        if verbose or state != 'pass':
            print('    %-6s %-32s mad %7s  isolated %7s%%  largest d %3d  %s' % (c, name, nums[0], nums[1], largest,
                                                                                   state))
    for name in sorted(pinned):
        if name not in scenes:
            problems.append('%s: pinned, but the program draws no such scene' % name)
    return results, problems


def paint_text_compare(got, expected):
    """A text transcript against the expected one, line by line with no tolerance: the differences."""
    diffs = []
    if len(got) != len(expected):
        diffs.append('%d lines, expected %d' % (len(got), len(expected)))
    for i in range(min(len(got), len(expected))):
        if got[i] != expected[i]:
            diffs.append('line %d: expected [%s], got [%s]' % (i + 1, expected[i][:300], got[i][:300]))
    return diffs


def paint_pcp(args):
    """The private configuration --paint builds FPC's side with, and the TyControls package it links; (None,
    None) after saying why there is none."""
    if not args.pcp:
        print('--paint needs a private Lazarus configuration that links TyControls, BGRABitmap and this tree\'s '
              'packages: give --pcp (or set TY_PCP)')
        return None, None
    pcp = os.path.abspath(args.pcp)
    if not os.path.isfile(os.path.join(pcp, 'packagefiles.xml')):
        print('--pcp %s: no packagefiles.xml there' % pcp)
        return None, None
    links = pcp_links(pcp)
    for name in ('tycontrols', 'bgrabitmappack'):
        if name not in links:
            print('--pcp %s links no %s package' % (pcp, name))
            return None, None
    return pcp, links


def main_paint(args, exes, tmp):
    """--paint; returns the number of errors."""
    errors = 0
    for p in paint_coverage():
        errors += 1
        print('    ' + p)
    pcp, links = paint_pcp(args)
    if pcp is None:
        return errors + 1
    print('%-9s %-6s against TyControls\' painter: %s (the private configuration %s)' % (
        'paint', 'fpc', links['tycontrols'], pcp))
    expected = None
    pinned = {}
    old = {}
    if not args.write_expected:
        for path in [PAINT_TEXT] + [PAINT_PINNED % c for c in COMPILERS]:
            if not os.path.isfile(path):
                print('no expected file: %s (write it with --paint --write-expected)' % path)
                return errors + 1
        expected = read_lines(PAINT_TEXT)
    for c in COMPILERS:
        if os.path.isfile(PAINT_PINNED % c):
            p, why = read_paint_pinned(PAINT_PINNED % c)
            if p is None:
                print(why)
                return errors + 1
            if args.write_expected:
                old[c] = p[0]
            else:
                pinned[c] = p[0]
                if p[1] != sorted(p[1]):
                    errors += 1
                    print('%s: the scenes are not in sorted order' % os.path.relpath(PAINT_PINNED % c, ROOT))
    progs = {}
    for c in ['fpc'] + COMPILERS:
        d = os.path.join(tmp, 'paint-build-' + c)
        os.mkdir(d)
        prog, errs = paint_build_fpc(args, pcp, d, 'fpc') if c == 'fpc' else paint_build_dcc(exes[c], d)
        if errs:
            errors += 1
            print('%-9s %-6s %s' % ('paint', c, errs[0]))
            continue
        progs[c] = prog
    runs = {}
    ran = paint_runs(progs, tmp)
    for c in ['fpc'] + COMPILERS:
        if c not in ran:
            continue
        scenes, raised, text, out, errs = ran[c]
        if errs:
            errors += 1
            print('%-9s %-6s %s' % ('paint', c, errs[0]))
            continue
        runs[c] = (scenes, text, out)
        print('%-9s %-6s %d scenes drawn, text transcript %d lines' % ('paint', c, len(scenes), len(text)))
        for r in raised:
            errors += 1
            print('    ' + r)
    if 'fpc' not in runs:
        print('nothing compared: FPC gave no scenes')
        return errors + 1
    fpc_scenes, fpc_text, fpc_out = runs['fpc']
    if args.write_expected:
        expected = fpc_text
    else:
        diffs = paint_text_compare(fpc_text, expected)
        if diffs:
            errors += 1
            print('%-9s %-6s TEXT DIFFERS from %s (%d differences)' % (
                'paint', 'fpc', os.path.relpath(PAINT_TEXT, ROOT), len(diffs)))
            show_capped(diffs, 10)
        else:
            print('%-9s %-6s TEXT OK (%d lines, as %s)' % ('paint', 'fpc', len(fpc_text),
                                                          os.path.relpath(PAINT_TEXT, ROOT)))
    failing = {}
    for c in COMPILERS:
        if c not in runs:
            continue
        scenes, text, out = runs[c]
        diffs = paint_text_compare(text, expected)
        if diffs:
            errors += 1
            print('%-9s %-6s TEXT DIFFERS from %s (%d differences)' % (
                'paint', c, 'FPC\'s' if args.write_expected else os.path.relpath(PAINT_TEXT, ROOT), len(diffs)))
            show_capped(diffs, 10)
        else:
            print('%-9s %-6s TEXT OK (%d lines)' % ('paint', c, len(text)))
        if set(scenes) != set(fpc_scenes):
            errors += 1
            print('%-9s %-6s draws other scenes than FPC: %s' % (
                'paint', c, ', '.join(sorted(set(scenes) ^ set(fpc_scenes)))))
        results, problems = paint_compare(c, fpc_scenes, fpc_out, out,
                                          {} if args.write_expected else pinned.get(c, {}), args.verbose)
        failing[c] = {n: v for n, v in results.items() if not paint_passes(v[0], v[1])}
        if results:
            worst_mad = max(results.items(), key=lambda kv: kv[1][0])
            worst_iso = max(results.items(), key=lambda kv: kv[1][1])
            print('%-9s %-6s %d scenes compared: %d pass, %d do not; the largest mad %.3f (%s), the most isolated '
                  'differences %.3f%% (%s)' % ('paint', c, len(results), len(results) - len(failing[c]),
                                              len(failing[c]), worst_mad[1][0], worst_mad[0], worst_iso[1][1],
                                              worst_iso[0]))
        if args.write_expected:
            problems = [p for p in problems if 'it fails and is not pinned' not in p]
        if problems:
            errors += 1
            print('%-9s %-6s SCENES DIFFER FROM %s (%d problems)' % (
                'paint', c, os.path.relpath(PAINT_PINNED % c, ROOT), len(problems)))
            show_capped(problems, 40)
        elif not args.write_expected:
            print('%-9s %-6s SCENES AS PINNED (%d pinned)' % ('paint', c, len(pinned.get(c, {}))))
    if args.write_expected:
        if errors or any(c not in runs for c in COMPILERS):
            print('nothing written')
            return errors or 1
        write_lines(PAINT_TEXT, expected)
        print('%-9s %-6s wrote %s (%d lines)' % ('paint', 'fpc', os.path.relpath(PAINT_TEXT, ROOT), len(expected)))
        todo = 0
        for c in COMPILERS:
            lines = []
            for name in sorted(failing[c]):
                mad, iso, _ = failing[c][name]
                prev = old.get(c, {}).get(name)
                why = prev[2] if prev and prev[2].strip() not in ('', 'TODO') else 'TODO'
                todo += why == 'TODO'
                lines.append('%s\t%s\t%s\t%s' % ((name,) + paint_numbers(mad, iso) + (why,)))
            write_lines(PAINT_PINNED % c, lines)
            print('%-9s %-6s wrote %s (%d scenes, %d of them TODO)' % (
                'paint', c, os.path.relpath(PAINT_PINNED % c, ROOT), len(lines),
                sum(1 for l in lines if l.endswith('\tTODO'))))
        if todo:
            errors += 1
            print('%d pinned scenes have no reason (TODO): write each one\'s in before --paint can pass' % todo)
    return errors


def bench_run(prog, label):
    """Runs a paint program's workloads; returns ({workload: median ms}, errors)."""
    rc, lines, err = run_capture([prog, '--bench'], os.path.dirname(prog), PAINT_RUN_TIMEOUT)
    if rc != 0 or not lines or lines[-1] != BENCH_END:
        return None, ['%s: exit code %s, last lines: %s' % (label, rc, ' | '.join((lines + err)[-5:]))]
    out = {}
    for line in lines:
        m = re.match(r'bench (\S+) ([0-9.]+)$', line)
        if m:
            out[m.group(1)] = float(m.group(2))
    if list(out) != BENCH_WORKLOADS:
        return None, ['%s: workloads %s, expected %s' % (label, ', '.join(out), ', '.join(BENCH_WORKLOADS))]
    return out, []


def bench_carved_build(args, pcp, links, tmp):
    """FPC against the carved painter: the TyControls tree the private configuration links (its lib/ left out),
    carved by scripts/core-copy-check.py carve, linked in a private configuration of its own (PCP's environment
    options and BGRABitmap link), its package built, then the paint program. Returns (the program, errors)."""
    src = os.path.join(tmp, 'tycontrols-export')
    shutil.copytree(os.path.dirname(links['tycontrols']), src,
                    ignore=shutil.ignore_patterns('lib', 'backup', '*.exe', '*.ppu', '*.o', '*.compiled'))
    carved = os.path.join(tmp, 'tycontrols-carved')
    p = subprocess.run([sys.executable, '-B', CORE_COPY_CHECK, 'carve', '--out', carved, '--ty-src', src],
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    out = p.stdout.decode('utf-8', 'replace').splitlines()
    shutil.rmtree(src, ignore_errors=True)
    if p.returncode != 0 or not out or out[-1] != 'CORE CARVE OK':
        return None, ['carve: exit code %d: %s' % (p.returncode, ' | '.join(out[-3:]))]
    cpcp = os.path.join(tmp, 'pcp-carved')
    os.makedirs(cpcp)
    shutil.copyfile(os.path.join(pcp, 'environmentoptions.xml'), os.path.join(cpcp, 'environmentoptions.xml'))
    lpk = os.path.join(carved, 'tycontrols.lpk')
    for i, package in enumerate([links['bgrabitmappack'], lpk]):
        log = os.path.join(tmp, 'link%d.log' % i)
        if lazbuild(args, cpcp, ['--add-package-link', package], tmp, log) != 0:
            return None, ['carved: --add-package-link %s: %s' % (package, ' | '.join(lazbuild_errors(log)))]
    if os.path.normcase(os.path.abspath(pcp_links(cpcp).get('tycontrols', ''))) != os.path.normcase(lpk):
        return None, ['carved: the private configuration does not link %s' % lpk]
    log = os.path.join(tmp, 'tycontrols.log')
    if lazbuild(args, cpcp, ['-B', lpk], tmp, log) != 0:
        return None, ['carved: lazbuild -B tycontrols.lpk: %s' % ' | '.join(lazbuild_errors(log))]
    if not os.path.isfile(os.path.join(carved, 'source', 'tyControls.PainterMath.pas')):
        return None, ['carved: the tree holds no tyControls.PainterMath']
    d = os.path.join(tmp, 'program')
    os.mkdir(d)
    return paint_build_fpc(args, cpcp, d, 'fpc carved')


def main_bench(args, exes, tmp):
    """--paint --bench; returns the number of errors."""
    errors = 0
    pcp, links = paint_pcp(args)
    if pcp is None:
        return 1
    labels = ['fpc', 'dcc64', 'dcc32', 'carved']
    progs = {}
    for c in labels:
        d = os.path.join(tmp, 'bench-build-' + c)
        os.mkdir(d)
        if c == 'fpc':
            prog, errs = paint_build_fpc(args, pcp, d, 'fpc')
        elif c == 'carved':
            prog, errs = bench_carved_build(args, pcp, links, d)
        else:
            prog, errs = paint_build_dcc(exes[c], d)
        if errs:
            errors += 1
            print('%-9s %-6s %s' % ('bench', c, errs[0]))
            continue
        progs[c] = prog
    runs = dict((c, []) for c in progs)
    # the two FPC programs the 1.05 rule compares run back to back, so that the machine's drift falls on
    # both alike, and which of them goes first changes from round to round
    for r in range(BENCH_ROUNDS):
        for c in (['fpc', 'carved'] if r % 2 == 0 else ['carved', 'fpc']) + ['dcc64', 'dcc32']:
            if c in runs:
                t, errs = bench_run(progs[c], c)
                if errs:
                    errors += 1
                    print('%-9s %-6s %s' % ('bench', c, errs[0]))
                    del runs[c]
                else:
                    runs[c].append(t)
    times = dict((c, dict((w, min(t[w] for t in runs[c])) for w in BENCH_WORKLOADS)) for c in runs)
    print('bench, ms (the least of %d medians of 15 runs after 3): %-10s %10s %10s %10s %10s %8s' % (
        BENCH_ROUNDS, 'workload', 'FPC/BGRA', 'dcc64', 'dcc32', 'FPC carved', 'carved/FPC'))
    for w in BENCH_WORKLOADS:
        cells = ['%10.3f' % times[c][w] if c in times else '%10s' % '-' for c in labels]
        ratio = times['carved'][w] / times['fpc'][w] if 'carved' in times and 'fpc' in times and times['fpc'][w] else None
        print('bench %-37s %s %8s' % (w, ' '.join(cells), '%.3f' % ratio if ratio is not None else '-'))
        if 'fpc' in times and 'dcc64' in times and times['dcc64'][w] > times['fpc'][w]:
            errors += 1
            print('    %s: dcc64 (%.3f ms) is slower than FPC (%.3f ms)' % (w, times['dcc64'][w], times['fpc'][w]))
        if ratio is not None and ratio > BENCH_CARVED:
            errors += 1
            print('    %s: FPC against the carved painter (%.3f ms) is more than %.2f times FPC against the original '
                  '(%.3f ms)' % (w, times['carved'][w], BENCH_CARVED, times['fpc'][w]))
    if any(c not in times for c in ['fpc', 'dcc64', 'carved']):
        errors += 1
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
    ap.add_argument('--paint', action='store_true',
                    help="build delphi/tests/tyadvchart_paint with FPC (lazbuild, against TyControls' painter) and "
                         "with dcc32 and dcc64 (delphi/painter); compare every scene with decision 12's metric and "
                         "the text transcript line by line")
    ap.add_argument('--bench', action='store_true',
                    help="with --paint: the seven workloads instead (FPC, dcc64, dcc32, FPC against the carved "
                         "painter)")
    ap.add_argument('--pcp', default=os.environ.get('TY_PCP'),
                    help='with --paint: the private Lazarus configuration that links TyControls, BGRABitmap and '
                         "this tree's packages (default: the environment variable TY_PCP)")
    ap.add_argument('--lazbuild', default=DEFAULT_LAZBUILD, help='with --paint: lazbuild (default: %(default)s)')
    args = ap.parse_args()
    modes = [m for m in ('fcl', 'num', 'core', 'tests', 'paint') if getattr(args, m)]
    if args.write_expected and not modes:
        ap.error('--write-expected needs --fcl, --num, --core, --tests or --paint')
    if args.bench and not args.paint:
        ap.error('--bench goes with --paint')
    if args.bench and args.write_expected:
        ap.error('--bench writes nothing: it does not go with --write-expected')
    if args.jobs < 1 or args.suite_timeout < 1:
        ap.error('--jobs and --suite-timeout must be at least 1')
    if len(modes) > 1:
        ap.error('--%s does not go with %s' % (modes[0], ' or '.join('--' + m for m in modes[1:])))
    if modes and (args.all or args.values or args.standins):
        ap.error('--fcl, --num, --core, --tests and --paint do not go with --all, --values or --standins')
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
    if args.paint and not os.path.isfile(args.lazbuild):
        print('lazbuild not found: ' + args.lazbuild)
        print('Give it with --lazbuild.')
        return 2
    if modes:
        exes['fpc'] = args.fpc
        tmp = tempfile.mkdtemp(prefix='delphi-probe-')
        try:
            if args.core:
                errors = main_core(args, exes, tmp)
            elif args.tests:
                errors = main_tests(args, exes, tmp)
            elif args.paint and args.bench:
                errors = main_bench(args, exes, tmp)
            elif args.paint:
                errors = main_paint(args, exes, tmp)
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
