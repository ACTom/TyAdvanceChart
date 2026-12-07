#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""Checks the copy of the TyControls core units under delphi/core.

    python scripts/core-copy-check.py verify [--core DIR]
    python scripts/core-copy-check.py diff [--core DIR] [--ty-repo DIR] [--patch FILE]
    python scripts/core-copy-check.py carve --out DIR [--ty-src DIR] [--core DIR] [--ty-repo DIR]
    python scripts/core-copy-check.py run [--core DIR] [--ty-repo DIR] [--work DIR] [--lazbuild PATH]
                                          [--bgrabitmap LPK] [--jobs N] [--no-cache] [--write]

delphi/core holds:

    BASELINE      one line: the TyControls commit the units were copied from (40 hex digits)
    CHECKSUMS     one line per copied file and PAINTER-MOVES, sorted by path: <16 lowercase hex digits> <path>
                  (the path relative to delphi/core, written with /)
    CONDITIONALS  one line: how many conditional directives the copied files may hold
    PAINTER-MOVES what of TyControls' tyControls.Painter.pas lives in the copy's own unit, and how to carve it
    units/        the 20 copied units, and the unit PAINTER-MOVES names (tyControls.PainterMath), which the
                  baseline does not have
    lazarus/      what only the Lazarus side of the copy needs

A checksum is FNV-1a 64 of the file's bytes after every CRLF became LF, so a checkout with either
line ending gives the same value. It covers every file under units/ and lazarus/ except .gitkeep, and
PAINTER-MOVES.

PAINTER-MOVES and the carve: the copy holds no edited tyControls.Painter.pas. Its own unit holds routines
moved out of it, and PAINTER-MOVES lists them; wherever the copy is laid over TyControls (run, carve, diff),
the baseline's Painter.pas is carved by the list: a move entry is deleted, a forward entry keeps its
declaration and header and gets a body of one call of the unit, the unit is added to Painter.pas's
implementation uses clause and to tycontrols.lpk. Every entry's text must have the hash the list gives, be
found exactly once, balance its {$push}/{$pop} and {$IF}/{$ENDIF} and not lie inside an enclosing one, and
name nothing that stays in Painter.pas (the closure); the unit must hold every entry and nothing else. Any
of these errors stops the command. delphi/core/README.md, "PainterMath and PAINTER-MOVES", has the rules.

verify needs no compiler. It checks the format of BASELINE; that units/ holds exactly the 20 units and the
unit of PAINTER-MOVES;
that every unit has exactly one line {$I tyControls.Compiler.inc}, includes that file in no other
spelling ({$INCLUDE ...}, {$i ...}), and has no {$mode, {$modeswitch, {$LONGSTRINGS, {$H+ or {$H- of its
own, also not in a list of switches such as {$R+,H-} (those belong to the include, whose Lazarus side
is lazarus/tyControls.Compiler.inc); that no line of a file under units/ or lazarus/ is longer than
LINE_LIMIT bytes, its line end not counted (dcc's F2069, see the last paragraph); that
CHECKSUMS and the files agree one by one, with nothing extra on either side; that the number of
conditional directives equals CONDITIONALS; the format of PAINTER-MOVES, and the copy's own unit against
it (every entry there once, declared in its interface with the header its body has, nothing else declared;
the hashes need TyControls' text, so verify does not check them and says so); and that no Lazarus package
or project of this repository
names delphi/ or delphi\\ in any letter case: every .lpk and .lpi outside the top-level delphi/ folder,
found by walking the repository (a file or folder whose name starts with a dot, .git or a tool's
folder, is not looked at), and the walk must find tyadvancechart.lpk. It prints every conditional
directive it counts as file:line, then the projects it checked, then every problem, and ends with
CORE COPY OK (exit code 0) or CORE COPY FAILED (exit code 1).

diff compares the copy with the baseline file by file, with every CRLF read as LF, and prints the
lines added and removed per changed file and in total. Files under lazarus/ and the unit of PAINTER-MOVES
count as new, and each .pas among them is one more entry in tycontrols.lpk; tyControls.Painter.pas is
compared carved. Then it prints what the carve did and, per entry of PAINTER-MOVES, the difference
between its text in the baseline and in the copy's unit: the neutral rewrites. --patch FILE writes the
files' differences as a unified diff against TyControls' tree: what would be committed back to TyControls.

carve writes into --out (a new or empty folder) what run's overlay tree is before it is built: a TyControls
tree at the baseline (--ty-src, or an export from --ty-repo) with the copy laid over it, Painter.pas carved
and the engine test widened. It ends with CORE CARVE OK or CORE CARVE FAILED.

run proves that the copy changes nothing on Lazarus. It first takes a snapshot of the copy into the
work folder; the checks, the overlay, the diff and the new checksums all use that snapshot, so what
it certifies is what it built. Under the work folder it builds two trees, each a TyControls export
of the baseline next to an export of this repository's HEAD (the chart as committed):

    pristine/   the baseline as it is
    overlay/    the baseline with the snapshot's units/ copied over its source/, lazarus/ added to it, and
                its tyControls.Painter.pas carved by the snapshot's PAINTER-MOVES

One TyControls test is widened on the overlay tree, and only there. TyControls' tests/test.engine.nolcl.pas
(#227) reads the uses clauses of the theme engine's units in source/ and allows a fixed list of units
outside the engine (AllowedOutside); the copy's units also name units of lazarus/ (tyControls.RtlCompat,
which exists on both sides because the copy holds no conditional compilation), which that list does not
hold. So run adds to AllowedOutside every unit of lazarus/ that a unit of the copy names, and raises the
array's bound to match, before it builds the overlay tree. Before that it checks that each of those
lazarus/ units names only units the test allows already, the engine's or the list's: the test then still
proves that the copy's engine takes nothing from the LCL. The list must be found exactly once in the form
the test writes it, or run stops; a baseline without that test is left as it is. run prints a line
saying which units it allowed. The uses clauses are read as the test reads them (ENGINE_TEST).

Each tree gets its own Lazarus configuration, builds tycontrols.lpk, tests/tytests.lpi,
tyadvancechart.lpk and tests/tyadvchart_tests.lpi, and runs both test programs one process per suite.
Each suite gives four counts: tests run, errors, failures, and ignored tests (an ignored test counts
as run, so without the fourth a test that stopped running would not show). A suite that fails or
errors runs once more alone and that second result counts. So does an overlay suite whose ignored
count differs from the pristine tree's, and a pristine suite that ignores anything: some tests ignore
themselves after probing their surroundings (does WSL answer, did a window get the keyboard focus),
and a probe can come out differently from one run to the next. A suite settled that way is printed
as "flaky: <tree> <program> <suite>".

On each tree, after its tests, run also builds delphi/tests/tyadvchart_core (the program, its project and
the folder core-fixtures are snapshotted like the copy, once, and built in a folder of the tree) and runs
it on the fixtures: FPC's transcript of what the core units do, with TyControls' own units on the
pristine tree and with the copy on the overlay tree. Under FPC the program uses nothing that only the copy
has, but in the sections TRANSCRIPT_COPY_SECTIONS, which run the copy's own unit: it prints them when
TRANSCRIPT_COPY_DEFINE is defined, and run defines it (lazbuild --opt) on the overlay tree only. The
overlay's transcript must hold those sections and the pristine one must not; without them, the overlay's
transcript must equal the pristine one line by line, the '~ ' lines too, with
or without --write: a line that differs is a change of behaviour on Lazarus, whether or not a test
counts it. Without --write the overlay's transcript must also equal delphi/tests/expected/core.txt;
with --write run only says how many lines differ from that file, and writes it after CORE CHECK OK.

The pristine tree does not contain the copy, so a failure there says nothing about it. A pristine
suite that still fails gets two more runs alone and passes if one of them passes. If it fails those
too, run stops before the overlay tree, caches and writes nothing, and ends with
CORE CHECK FAILED (pristine tree only: N suites, run again).

Both trees must have the same suites with the same four counts, no errors or failures, and as many
tests run as the program lists. The copy must still equal the snapshot at the end. run ends with
CORE CHECK OK (exit code 0), followed by "(N flaky on overlay only)" when N is not 0, or with
CORE CHECK FAILED (exit code 1). --write then rewrites CHECKSUMS and CONDITIONALS from the snapshot and
delphi/tests/expected/core.txt from the transcript,
only after CORE CHECK OK. It may keep or lower the recorded number of conditional directives, never
raise it: more directives than CONDITIONALS records stop run at the start, and raising the number is
a deliberate edit of that file by hand. A unit that breaks verify's rule about tyControls.Compiler.inc,
or a file with a line longer than LINE_LIMIT bytes, stops run at the start too.

The pristine results and the pristine transcript are kept in <work>/cache/<baseline>-<digest>.json,
the digest taken from the ids in HEAD of everything the chart's test runner is built from or reads
(CHART_TEST_INPUTS). The entry also records a digest of the transcript's snapshot (the program, its
project, the fixtures); an entry without a pristine transcript, or with one built from another
snapshot, is not used, and the pristine tree runs again. So a commit that only touches delphi/ outside
delphi/tests keeps them.
--no-cache runs the pristine tree again in any case. The overlay tree always runs. Nothing in the key
covers this script, Lazarus, FPC or BGRABitmap: after changing one of them, run with --no-cache.

--ty-repo defaults to ty-controls or TyControls next to this repository, --work to a folder in the
system's temporary directory. The work folder must lie outside both repositories and hold neither of
them nor the copy. It must be new, empty, or marked with .core-copy-check-work by an earlier run;
nothing is deleted from a folder without that marker. .core-copy-check.lock keeps a second run out;
one left behind by a run that died is reported, and only deleting it by hand clears it.

--core DIR works on another copy of delphi/core (an experiment in a scratch folder); the Lazarus
projects checked are always those of this repository.

What counts as a conditional directive: {$IF, {$IFDEF, {$IFNDEF, {$IFOPT and {$ELSEIF, and the same
with (*$, in any letter case ({$ELSE}, {$ENDIF} and {$IFEND} do not count). A directive whose symbols
are all operating-system names (OS_SYMBOLS) does not count either; one with no symbol, or any other
symbol, counts once. Text inside a comment or a string is no directive. FPC nests comments in objfpc
mode and Delphi does not, so a file is read both ways and a directive counts if either reading finds
it: what is a comment to both compilers is not counted, what one compiler would obey is.

Why LINE_LIMIT is 1020 bytes: dcc32 and dcc64 (Delphi 13) read a source file in blocks of 4 KB, and a
line that runs over the end of a block must fit into a line buffer. From 1021 bytes on (CRLF line ends,
the line end not counted; bytes, so a non-ASCII character counts as its UTF-8 bytes) such a line stops
the compiler with F2069 "Line too long (more than 1023 characters)". A line inside one block compiles at
any length, so whether a long line compiles depends on everything before it in the file; a line of at
most 1020 bytes compiles wherever it falls. Measured on tyControls.BuiltinThemeData: one line of 1023
bytes compiled in the copy of TyControls 126d20a2 and stopped dcc once the merge with 591575de had moved
it over the end of a block.
"""
import argparse
import bisect
import collections
import concurrent.futures
import contextlib
import difflib
import hashlib
import io
import json
import locale
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time
import xml.etree.ElementTree as ElementTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_CORE = os.path.join(ROOT, "delphi", "core")

UNITS = (
    "Types", "FontUnits", "SubPixel", "StrConsts", "Css.Tokens", "Css.Lexer", "Css.Parser",
    "Css.Values", "Css.Catalog", "Css.AddOns", "StyleModel", "DefaultTheme", "ThemeBundle",
    "ThemeRegistry", "DensityPack", "Component", "SystemTheme", "Controller", "BuiltinThemes",
    "BuiltinThemeData",
)
COPIED_DIRS = ("units", "lazarus")
KEEP_FILE = ".gitkeep"

# The Lazarus packages and projects: every file with one of these extensions, outside DELPHI_FOLDER.
LAZARUS_PROJECT_EXTENSIONS = (".lpk", ".lpi")
DELPHI_FOLDER = "delphi"

FNV_OFFSET = 0xCBF29CE484222325
FNV_PRIME = 0x100000001B3
FNV_MASK = 0xFFFFFFFFFFFFFFFF

CONDITIONAL_DIRECTIVES = frozenset(("IF", "IFDEF", "IFNDEF", "IFOPT", "ELSEIF"))
OS_SYMBOLS = frozenset((
    "MSWINDOWS", "WINDOWS", "UNIX", "LINUX", "DARWIN", "MACOS", "POSIX", "BSD", "FREEBSD", "ANDROID",
))
# The words of a {$IF} expression that are not symbols.
EXPRESSION_WORDS = frozenset((
    "DEFINED", "DECLARED", "NOT", "AND", "OR", "XOR", "DIV", "MOD", "SHL", "SHR",
))

# Every copied unit takes its compiler settings from this include, on a line of its own.
COMPILER_INCLUDE = "{$I tyControls.Compiler.inc}"
COMPILER_INCLUDE_FILE = "tycontrols.compiler.inc"
# Any directive that includes a file; what follows the name is the file.
INCLUDE_DIRECTIVE = re.compile(r"(?:INCLUDE|I)\s*(.*)$", re.IGNORECASE | re.DOTALL)
# Includes that stand for {$push} and {$pop} in the copy: the Lazarus side (lazarus/) of the first pushes the
# switches and asks FPC for register variables on x86-64, as tyControls.Painter's HairSegment does in
# TyControls, and the second pops them; the Delphi side of both holds nothing (dcc knows no push and pop). An
# extent reads them as the push and the pop they are on Lazarus.
PUSH_POP_INCLUDES = {"tycontrols.regvars.inc": "PUSH", "tycontrols.regvarsend.inc": "POP"}
# Directives that would set in a unit what only the include may set: the mode, its switches and long
# strings, which is the switch H, alone or anywhere in a list of switches, or LONGSTRINGS by name.
INCLUDE_ONLY_DIRECTIVE = re.compile(r"(?:MODE|MODESWITCH|LONGSTRINGS)\b|(?:[A-Z]\s*[+-]\s*,\s*)*H\s*[+-]",
                                    re.IGNORECASE)

# The longest line, in bytes without its line end, that dcc compiles wherever it falls in a file (the
# docstring's last paragraph). A lone CR ends a line too, as in line_number.
LINE_LIMIT = 1020
LINE_BREAK = re.compile(rb"\r\n|\r|\n")

SOURCE_TOKEN = re.compile(r"'|//|\{|\(\*")
STRING_END = re.compile(r"['\r\n]")
LINE_END = re.compile(r"[\r\n]")
WORD = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")

# TyControls' test that the theme engine names nothing of the LCL, and the two lists it reads in its own source:
# the engine's units and the units allowed outside it. run widens the second on the overlay tree.
ENGINE_TEST = "tests/test.engine.nolcl.pas"
ENGINE_TEST_ENGINE = re.compile(r"EngineUnits: array\[0\.\.(\d+)\] of string = \((.*?)\);", re.DOTALL)
ENGINE_TEST_ALLOWED = re.compile(r"(AllowedOutside: array\[0\.\.)(\d+)(\] of string = \()(.*?)(\);)", re.DOTALL)
QUOTED_NAME = re.compile(r"'([^']*)'")
# The characters of a unit name as the test reads one: a dotted name is one word.
USES_WORD = re.compile(r"[A-Za-z0-9_.]+|;")

TY_PACKAGE = "tycontrols.lpk"
CHART_PACKAGE = "tyadvancechart.lpk"
# (the folder of a tree, the project built there), in build order.
BUILD_STEPS = (
    ("tycore", TY_PACKAGE),
    ("tycore", "tests/tytests.lpi"),
    ("chart", CHART_PACKAGE),
    ("chart", "tests/tyadvchart_tests.lpi"),
)
# (name, the folder of a tree, the test program there).
PROGRAMS = (
    ("tycontrols", "tycore", "tests/tytests.exe"),
    ("chart", "chart", "tests/tyadvchart_tests.exe"),
)
# What the pristine results depend on, as paths in a commit. delphi/core is read by one suite too, and
# is left out on purpose: that suite checks the copy against its own CHECKSUMS, whatever the copy says.
CHART_TEST_INPUTS = (
    # Compiled: the package, the test project and its search path, and the icons a test includes.
    "source",
    "tests",
    CHART_PACKAGE,
    "examples/advchart",
    "designtime",
    # Read by the tests while they run.
    "tools/advchart",
    "languages",
    "themes",
    "tyadvancechart_dt.lpk",
    "THIRD-PARTY-NOTICES.md",
)
WORK_MARKER = ".core-copy-check-work"
WORK_LOCK = ".core-copy-check.lock"
SNAPSHOT_FOLDER = "snapshot"
TESTS_DIR = os.path.join(ROOT, "delphi", "tests")
# The transcript of the copied units: its program, the folder it reads, and FPC's answer.
TRANSCRIPT_PROGRAM = "tyadvchart_core"
TRANSCRIPT_SOURCES = (TRANSCRIPT_PROGRAM + ".dpr", TRANSCRIPT_PROGRAM + ".lpi")
TRANSCRIPT_FIXTURES = "core-fixtures"
TRANSCRIPT_EXPECTED = os.path.join(TESTS_DIR, "expected", "core.txt")
TRANSCRIPT_END = "CORE TRANSCRIPT END"
TRANSCRIPT_SNAPSHOT_FOLDER = "snapshot-transcript"
TRANSCRIPT_FOLDER = "transcript"
TRANSCRIPT_TIMEOUT = 5 * 60
MAX_TRANSCRIPT_DIFFS = 10
# The transcript's sections that only the copy gives: they run routines of its own unit (PAINTER-MOVES), which the
# pristine tree does not have. The program prints them when TRANSCRIPT_COPY_DEFINE is defined; run defines it on
# the overlay tree only (lazbuild --opt), and dcc's side always defines it.
TRANSCRIPT_COPY_SECTIONS = ("blur", "blend", "hairline")
TRANSCRIPT_COPY_DEFINE = "TY_PAINTERMATH"
DEFAULT_LAZBUILD = r"C:\lazarus\lazbuild.exe"
DEFAULT_JOBS = 10
# Runs alone a pristine suite gets after its first run alone has failed too.
PRISTINE_EXTRA_RUNS = 2
SUITE_TIMEOUT = 15 * 60
LIST_TIMEOUT = 5 * 60
BUILD_TIMEOUT = 60 * 60
PATCH_CONTEXT = 3
# No console window for each of the thousands of child processes.
NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)

SUITE_NAME = re.compile(r'<Suite Name="([^"]*)"')
TEST_NAME = re.compile(r"<Test name=", re.IGNORECASE)
COUNT_LINES = (
    ("run", re.compile(rb"^Number of run tests:\s*(\d+)", re.MULTILINE)),
    ("errors", re.compile(rb"^Number of errors:\s*(\d+)", re.MULTILINE)),
    ("failures", re.compile(rb"^Number of failures:\s*(\d+)", re.MULTILINE)),
)
# The plain report's first line, for everything the process ran; only it gives the ignored tests.
SUITE_TOTALS = re.compile(rb"^\S+ Time:\S+ N:\d+ E:\d+ F:\d+ I:(\d+)", re.MULTILINE)
COUNT_KEYS = ("run", "errors", "failures", "ignored")
BUILD_ERROR = re.compile(rb"(?:Error|Fatal):")
MAX_BUILD_ERRORS = 20

Change = collections.namedtuple("Change", "path is_new old_lines new_lines operations")

# PAINTER-MOVES: the routines, types and variables of TyControls' tyControls.Painter.pas that live in the copy's
# own unit (the list's unit line), and how run carves Painter.pas by it (delphi/core/README.md).
MOVES_FILE = "PAINTER-MOVES"
PAINTER_FILE = "tyControls.Painter.pas"
MOVE_MODES = {"routine": ("move", "forward"), "type": ("move",), "var": ("move",)}
IDENTIFIER = r"[A-Za-z_][A-Za-z0-9_]*"
DOTTED_NAME = re.compile(r"%s(?:\.%s)*" % (IDENTIFIER, IDENTIFIER))
FNV_TEXT = re.compile(r"[0-9a-f]{16}")
LEAD_TEXT = re.compile(r"auto|none|[1-9][0-9]*")
Move = collections.namedtuple("Move", "number kind name mode lead fnv")
Moves = collections.namedtuple("Moves", "unit entries")
# A routine's header at column 0 of code (comments and strings blanked); a dotted name is a method.
ROUTINE_HEADER = re.compile(r"(?:class\s+)?(?:function|procedure|constructor|destructor|operator)\s+(%s(?:\s*\.\s*%s)*)"
                            % (IDENTIFIER, IDENTIFIER), re.IGNORECASE)
# What may follow a header's ';' and belong to it, each word with its own ';'.
HEADER_DIRECTIVES = frozenset((
    "inline", "overload", "stdcall", "cdecl", "register", "pascal", "safecall", "forward", "external",
    "assembler", "deprecated", "platform", "experimental", "nostackframe", "noreturn", "varargs", "static",
))
NEXT_WORD = re.compile(r"\s*(%s)" % IDENTIFIER)
PARAMETER_MODIFIERS = frozenset(("const", "var", "out", "constref"))
OPENING_DIRECTIVES = frozenset(("IF", "IFDEF", "IFNDEF", "IFOPT"))
CLOSING_DIRECTIVES = frozenset(("ENDIF", "IFEND"))
DECLARATION_SECTIONS = frozenset(("type", "var", "const", "threadvar", "resourcestring"))
# A top-level declaration: two blanks, the names, then ':' (not ':=') or '='.
TOP_DECLARATION = re.compile(r"  (%s(?:\s*,\s*%s)*)\s*(?::(?!=)|=)" % (IDENTIFIER, IDENTIFIER))
PASCAL_TOKEN = re.compile(r"[A-Za-z_][A-Za-z0-9_]*|[0-9][0-9A-Za-z_.]*|\$[0-9A-Fa-f]+|#\$?[0-9A-Fa-f]*|:=|\.\.|\S")
# name, whether it is a function, the lines of its header, the last line of its body (None for a declaration).
Routine = collections.namedtuple("Routine", "name function header_start header_end body_end prototype")
# The lines an entry takes, its lead comment and directives included (0-based, inclusive); a routine's Routine.
Extent = collections.namedtuple("Extent", "start end routine")


class CheckFailed(Exception):
    """A step cannot go on; the message says which tree and which step."""


class PristineFailed(CheckFailed):
    """The tree without the copy did not pass, so nothing can be said about the copy."""

    def __init__(self, message, suites):
        super().__init__(message)
        self.suites = suites


def normalized(path):
    """The bytes of a file with every CRLF turned into LF."""
    with open(path, "rb") as f:
        return f.read().replace(b"\r\n", b"\n")


def fnv1a64(data):
    value = FNV_OFFSET
    for byte in data:
        value = ((value ^ byte) * FNV_PRIME) & FNV_MASK
    return value


def checksum(path):
    return "%016x" % fnv1a64(normalized(path))


def copied_files(core):
    """Every file under units/ and lazarus/ except .gitkeep: sorted paths relative to core, with /."""
    found = []
    for top in COPIED_DIRS:
        for folder, _dirs, names in os.walk(os.path.join(core, top)):
            rel = os.path.relpath(folder, core).replace(os.sep, "/")
            found.extend(rel + "/" + name for name in names if name != KEEP_FILE)
    return sorted(found)


def checksummed_files(core):
    """What CHECKSUMS covers: the copied files and PAINTER-MOVES, which says how run carves the painter."""
    extra = [MOVES_FILE] if os.path.isfile(os.path.join(core, MOVES_FILE)) else []
    return sorted(copied_files(core) + extra)


def list_lines(path):
    """The lines of one of the small list files, or None when it does not exist."""
    if not os.path.isfile(path):
        return None
    lines = normalized(path).decode("latin-1").split("\n")
    if lines[-1] == "":
        lines.pop()
    return lines


def skip_comment(text, start, opener, closer, nested):
    """The offset just after the comment that starts at start."""
    depth = 1
    pos = start + len(opener)
    while depth:
        close = text.find(closer, pos)
        if close < 0:
            return len(text)
        inner = text.find(opener, pos, close) if nested else -1
        if inner >= 0:
            depth += 1
            pos = inner + len(opener)
        else:
            depth -= 1
            pos = close + len(closer)
    return pos


def directives(text, nested):
    """(offset, text between the $ and the closing mark) of every directive outside comments and strings."""
    found = []
    pos = 0
    while True:
        match = SOURCE_TOKEN.search(text, pos)
        if match is None:
            return found
        pos = match.start()
        token = match.group()
        if token == "'":
            end = STRING_END.search(text, pos + 1)
            pos = end.end() if end else len(text)
        elif token == "//":
            end = LINE_END.search(text, pos)
            pos = end.start() if end else len(text)
        else:
            closer = "}" if token == "{" else "*)"
            body = pos + len(token) + 1
            if text.startswith("$", body - 1):
                close = text.find(closer, body)
                if close < 0:
                    close = len(text)
                found.append((pos, text[body:close]))
                pos = close + len(closer)
            else:
                pos = skip_comment(text, pos, token, closer, nested)


def is_counted_conditional(body):
    """Whether a directive is a conditional that is not purely about the operating system."""
    match = WORD.match(body)
    name = match.group().upper() if match else ""
    if name not in CONDITIONAL_DIRECTIVES:
        return False
    words = [word.upper() for word in WORD.findall(body[match.end():])]
    if name == "IFOPT":
        symbols = []
    elif name in ("IFDEF", "IFNDEF"):
        symbols = words[:1]
    else:
        symbols = [word for word in words if word not in EXPRESSION_WORDS]
    return not symbols or not OS_SYMBOLS.issuperset(symbols)


def line_number(text, offset):
    """The line of an offset in text whose CRLFs became LF: a lone CR ends a line too."""
    return text.count("\n", 0, offset) + text.count("\r", 0, offset) + 1


def obeyed_directives(text):
    """{offset: text between the $ and the closing mark} of what either compiler would obey."""
    by_offset = dict(directives(text, True))
    by_offset.update(directives(text, False))
    return by_offset


def conditional_sites(core):
    """(path, line, directive) of every conditional directive that counts, in file and line order."""
    sites = []
    for rel in copied_files(core):
        text = normalized(os.path.join(core, rel)).decode("latin-1")
        by_offset = obeyed_directives(text)
        for offset in sorted(by_offset):
            body = by_offset[offset]
            if is_counted_conditional(body):
                sites.append((rel, line_number(text, offset), " ".join(body.split())))
    return sites


def check_baseline(core):
    lines = list_lines(os.path.join(core, "BASELINE"))
    if lines is None:
        return ["BASELINE: missing"]
    if len(lines) != 1 or not re.fullmatch(r"[0-9a-f]{40}", lines[0]):
        return ["BASELINE: must be one line of 40 lowercase hex digits"]
    return []


def check_units(core):
    """units/ holds the 20 units of UNITS and the unit PAINTER-MOVES names, nothing else."""
    expected = {"units/tyControls.%s.pas" % name for name in UNITS}
    moves, _problems = read_moves(core)
    if moves is not None:
        expected.add("units/%s.pas" % moves.unit)
    actual = {rel for rel in copied_files(core) if rel.startswith("units/")}
    return (["%s: missing from units/" % rel for rel in sorted(expected - actual)]
            + ["%s: not one of the %d units (UNITS and the unit %s names)" % (rel, len(expected), MOVES_FILE)
               for rel in sorted(actual - expected)])


def line_at(text, offset):
    """The line of text that holds offset, without its line end."""
    start = max(text.rfind("\n", 0, offset), text.rfind("\r", 0, offset)) + 1
    end = LINE_END.search(text, offset)
    return text[start:end.start() if end else len(text)]


def includes_compiler_settings(body):
    """Whether a directive includes tyControls.Compiler.inc, however it is spelled."""
    match = INCLUDE_DIRECTIVE.match(body)
    if match is None:
        return False
    name = match.group(1).strip().strip("'\"")
    return re.split(r"[\\/]", name)[-1].lower() == COMPILER_INCLUDE_FILE


def check_unit_settings(core):
    """Each unit gets its compiler settings from the include, once, and sets none of them itself."""
    problems = []
    for rel in copied_files(core):
        if not rel.startswith("units/"):
            continue
        text = normalized(os.path.join(core, rel)).decode("latin-1")
        by_offset = obeyed_directives(text)
        plain = [offset for offset in by_offset if line_at(text, offset).strip() == COMPILER_INCLUDE]
        if len(plain) != 1:
            problems.append("%s: %d lines %s, expected exactly 1" % (rel, len(plain), COMPILER_INCLUDE))
        for offset in sorted(by_offset):
            body = " ".join(by_offset[offset].split())
            if INCLUDE_ONLY_DIRECTIVE.match(by_offset[offset]):
                problems.append("%s:%d: {$%s}: this belongs in tyControls.Compiler.inc" % (
                    rel, line_number(text, offset), body))
            elif includes_compiler_settings(by_offset[offset]) and offset not in plain:
                problems.append("%s:%d: {$%s}: the include is written %s, on a line of its own, once" % (
                    rel, line_number(text, offset), body, COMPILER_INCLUDE))
    return problems


def check_line_lengths(core):
    """No line of a copied file is longer than dcc compiles wherever it falls (F2069)."""
    problems = []
    for rel in copied_files(core):
        with open(os.path.join(core, rel), "rb") as f:
            lines = LINE_BREAK.split(f.read())
        for number, line in enumerate(lines, 1):
            if len(line) > LINE_LIMIT:
                problems.append("%s:%d: %d bytes; dcc stops at a line longer than %d bytes (F2069), split it"
                                % (rel, number, len(line), LINE_LIMIT))
    return problems


def check_checksums(core):
    lines = list_lines(os.path.join(core, "CHECKSUMS"))
    if lines is None:
        return ["CHECKSUMS: missing"]
    problems = []
    listed = []
    values = {}
    for number, line in enumerate(lines, 1):
        match = re.fullmatch(r"([0-9a-f]{16}) (\S.*)", line)
        if match is None:
            problems.append("CHECKSUMS:%d: not '<16 lowercase hex digits> <path>'" % number)
            continue
        value, rel = match.groups()
        if rel in values:
            problems.append("CHECKSUMS:%d: %s is listed twice" % (number, rel))
        listed.append(rel)
        values[rel] = value
    if listed != sorted(listed):
        problems.append("CHECKSUMS: the lines are not sorted by path")
    actual = checksummed_files(core)
    for rel in actual:
        if rel not in values:
            problems.append("%s: not listed in CHECKSUMS" % rel)
            continue
        value = checksum(os.path.join(core, rel))
        if value != values[rel]:
            problems.append("%s: checksum is %s, CHECKSUMS says %s" % (rel, value, values[rel]))
    problems.extend("%s: listed in CHECKSUMS, no such file" % rel for rel in sorted(set(values) - set(actual)))
    return problems


def recorded_conditionals(core):
    """(the number in CONDITIONALS, None), or (None, what is wrong with the file)."""
    lines = list_lines(os.path.join(core, "CONDITIONALS"))
    if lines is None:
        return None, "CONDITIONALS: missing"
    if len(lines) != 1 or not re.fullmatch(r"[0-9]+", lines[0]):
        return None, "CONDITIONALS: must be one line holding an integer"
    return int(lines[0]), None


def check_conditionals(core, sites):
    recorded, problem = recorded_conditionals(core)
    if problem:
        return [problem]
    if recorded != len(sites):
        return ["conditional directives: found %d, CONDITIONALS says %d" % (len(sites), recorded)]
    return []


def check_conditional_limit(core, sites):
    """What run accepts: the same number as recorded, or fewer. More is never written by a tool."""
    recorded, problem = recorded_conditionals(core)
    if problem:
        return [problem]
    if len(sites) > recorded:
        return ["conditional directives: found %d, CONDITIONALS allows %d; raising that number is a "
                "deliberate edit of the file" % (len(sites), recorded)]
    return []


def lazarus_projects():
    """Every .lpk and .lpi of this repository outside the top-level delphi/ folder, sorted, as paths relative
    to ROOT with /. A file or folder whose name starts with a dot (.git, a tool's folder) is not looked at."""
    found = []
    for current, dirs, names in os.walk(ROOT):
        rel = os.path.relpath(current, ROOT).replace(os.sep, "/")
        prefix = "" if rel == "." else rel + "/"
        dirs[:] = [name for name in dirs if not name.startswith(".")
                   and not (prefix == "" and name.lower() == DELPHI_FOLDER)]
        found.extend(prefix + name for name in names
                     if not name.startswith(".") and name.lower().endswith(LAZARUS_PROJECT_EXTENSIONS))
    return sorted(found)


def check_projects():
    problems = []
    projects = lazarus_projects()
    if CHART_PACKAGE not in projects:
        problems.append("%s: not found under %s, so the Lazarus projects were looked for in the wrong place"
                        % (CHART_PACKAGE, ROOT))
    for rel in projects:
        path = os.path.join(ROOT, rel)
        for number, line in enumerate(normalized(path).lower().split(b"\n"), 1):
            if b"delphi/" in line or b"delphi\\" in line:
                problems.append("%s:%d: names the delphi folder" % (rel, number))
    return problems


def replace_files(contents):
    """Writes {path: text}: every new file is complete before the first old one is replaced."""
    partials = {}
    try:
        for path, text in contents.items():
            partials[path] = path + ".partial"
            with open(partials[path], "w", encoding="ascii", newline="\n") as f:
                f.write(text)
        for path, partial in partials.items():
            os.replace(partial, path)
    finally:
        for partial in partials.values():
            if os.path.exists(partial):
                os.remove(partial)


def write_list_files(snapshot, core, transcript):
    """Writes core's CHECKSUMS and CONDITIONALS from the snapshot and core.txt from the transcript's lines;
    returns the conditional count."""
    sites = conditional_sites(snapshot)
    problems = check_conditional_limit(snapshot, sites)
    if problems:
        print_sites(sites)
        raise CheckFailed("\n".join(problems))
    lines = ["%s %s\n" % (checksum(os.path.join(snapshot, rel)), rel) for rel in checksummed_files(snapshot)]
    replace_files({os.path.join(core, "CHECKSUMS"): "".join(lines),
                   os.path.join(core, "CONDITIONALS"): "%d\n" % len(sites),
                   TRANSCRIPT_EXPECTED: "".join(line + "\n" for line in transcript)})
    return len(sites)


def print_sites(sites):
    for rel, line, body in sites:
        print("conditional %s:%d: %s" % (rel, line, body))
    print("conditional directives: %d" % len(sites))


# ---------------------------------------------------------------------------------------------
# Running other programs
# ---------------------------------------------------------------------------------------------

def git(repo, *arguments):
    """The standard output of a git command in repo."""
    done = subprocess.run(["git", "-C", repo] + list(arguments), stdin=subprocess.DEVNULL,
                          capture_output=True, creationflags=NO_WINDOW)
    if done.returncode != 0:
        raise CheckFailed("git %s failed in %s: %s" % (
            arguments[0], repo, done.stderr.decode("utf-8", "replace").strip()))
    return done.stdout


def main_checkout():
    """The folder of this repository's main working tree (ROOT itself unless ROOT is a worktree)."""
    common = git(ROOT, "rev-parse", "--git-common-dir").decode("utf-8").strip()
    return os.path.dirname(os.path.abspath(os.path.join(ROOT, common)))


def resolve_ty_repo(ty_repo):
    """The TyControls repository: the one named, or the one next to this repository."""
    if ty_repo is not None:
        return os.path.abspath(ty_repo)
    parent = os.path.dirname(main_checkout())
    for name in ("ty-controls", "TyControls"):
        candidate = os.path.join(parent, name)
        if os.path.exists(os.path.join(candidate, ".git")):
            return candidate
    raise CheckFailed("no TyControls repository next to this one, in %s: pass --ty-repo" % parent)


def read_baseline(core):
    problems = check_baseline(core)
    if problems:
        raise CheckFailed(problems[0])
    return list_lines(os.path.join(core, "BASELINE"))[0]


@contextlib.contextmanager
def stage(timings, label):
    """Prints a step when it starts and ends and records how long it took."""
    print("--- %s" % label)
    start = time.monotonic()
    try:
        yield
    finally:
        seconds = time.monotonic() - start
        timings.append((label, seconds))
        print("    %.0f s" % seconds)


# ---------------------------------------------------------------------------------------------
# The copy against the baseline
# ---------------------------------------------------------------------------------------------

def overlay_parts(core):
    """(the file names under units/, the file names under lazarus/)."""
    units = []
    extras = []
    for rel in copied_files(core):
        top, name = rel.split("/", 1)
        if "/" in name:
            raise CheckFailed("%s: the copy has no subfolders" % rel)
        (units if top == "units" else extras).append(name)
    return units, extras


def added_units(extras):
    return [name[:-len(".pas")] for name in extras if name.endswith(".pas")]


def lpk_with_units(text, units):
    """tycontrols.lpk with one <Item> per new unit after the item of tyControls.Types."""
    newline = "\r\n" if "\r\n" in text else "\n"
    anchor = '        <UnitName Value="tyControls.Types"/>' + newline + "      </Item>" + newline
    if text.count(anchor) != 1:
        raise CheckFailed("%s: expected one item of tyControls.Types, found %d" % (TY_PACKAGE, text.count(anchor)))
    items = "".join("      <Item>" + newline
                    + '        <Filename Value="source/%s.pas"/>' % unit + newline
                    + '        <UnitName Value="%s"/>' % unit + newline
                    + "      </Item>" + newline for unit in units)
    return text.replace(anchor, anchor + items)


def baseline_files(ty_repo, baseline):
    """{path: bytes with CRLF turned into LF} of source/ and tycontrols.lpk at the baseline."""
    data = git(ty_repo, "archive", "--format=tar", baseline, "source", TY_PACKAGE)
    files = {}
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        for member in tar:
            if member.isfile():
                files[member.name] = tar.extractfile(member).read().replace(b"\r\n", b"\n")
    return files


def split_lines(data):
    """The lines of LF text, each with its LF; only the last may lack one. Keeps every byte."""
    pieces = data.decode("latin-1").split("\n")
    lines = [piece + "\n" for piece in pieces[:-1]]
    if pieces[-1]:
        lines.append(pieces[-1])
    return lines


def line_operations(old, new):
    """(i1, i2, j1, j2) of every differing block of two lists of lines."""
    limit = min(len(old), len(new))
    head = 0
    while head < limit and old[head] == new[head]:
        head += 1
    tail = 0
    while tail < limit - head and old[-1 - tail] == new[-1 - tail]:
        tail += 1
    matcher = difflib.SequenceMatcher(None, old[head:len(old) - tail], new[head:len(new) - tail], autojunk=False)
    return [(i1 + head, i2 + head, j1 + head, j2 + head)
            for tag, i1, i2, j1, j2 in matcher.get_opcodes() if tag != "equal"]


def baseline_carve(core, old_files):
    """(tyControls.Painter.pas of baseline_files carved by core's PAINTER-MOVES as LF bytes, the carve's lines,
    {entry: its text in the baseline})."""
    moves = load_moves(core)
    path = "source/" + PAINTER_FILE
    if path not in old_files:
        raise CheckFailed("%s: not in the baseline" % path)
    carved, done, texts, problems = carve_painter(old_files[path].decode("latin-1"), moves, "baseline " + path)
    if problems:
        raise CheckFailed("\n".join(problems))
    return carved.encode("latin-1"), done, texts


def copy_changes(core, ty_repo, old_files=None):
    """What the copy changes in TyControls' tree, as Change records sorted by path: the copied units, the unit of
    PAINTER-MOVES and the files of lazarus/ as new files, tycontrols.lpk, and tyControls.Painter.pas carved.
    old_files: baseline_files of the baseline, when the caller has them already."""
    if old_files is None:
        old_files = baseline_files(ty_repo, read_baseline(core))
    moves = load_moves(core)
    units, extras = overlay_parts(core)
    pairs = []
    for name in units:
        path = "source/" + name
        if name == moves.unit + ".pas":
            if path in old_files:
                raise CheckFailed("units/%s: the baseline's source/ already has it" % name)
            pairs.append((path, None, normalized(os.path.join(core, "units", name))))
            continue
        if path not in old_files:
            raise CheckFailed("units/%s: not in the baseline's source/ (only %s's unit may be new)" % (
                name, MOVES_FILE))
        pairs.append((path, old_files[path], normalized(os.path.join(core, "units", name))))
    for name in extras:
        path = "source/" + name
        if path in old_files:
            raise CheckFailed("lazarus/%s: the baseline's source/ already has it" % name)
        pairs.append((path, None, normalized(os.path.join(core, "lazarus", name))))
    painter = "source/" + PAINTER_FILE
    pairs.append((painter, old_files.get(painter), baseline_carve(core, old_files)[0]))
    lpk = old_files[TY_PACKAGE]
    pairs.append((TY_PACKAGE, lpk, lpk_with_units(lpk.decode("utf-8"), added_units(extras) + [moves.unit])
                  .encode("utf-8")))
    changes = []
    for path, old, new in sorted(pairs, key=lambda pair: pair[0]):
        if old != new:
            old_lines = split_lines(old) if old is not None else []
            new_lines = split_lines(new)
            changes.append(Change(path, old is None, old_lines, new_lines, line_operations(old_lines, new_lines)))
    return changes


def change_counts(change):
    """(lines added, lines removed)."""
    return (sum(j2 - j1 for _i1, _i2, j1, j2 in change.operations),
            sum(i2 - i1 for i1, i2, _j1, _j2 in change.operations))


def diff_total(changes):
    counts = [change_counts(change) for change in changes]
    return "diff total: %d files changed, +%d -%d" % (
        len(changes), sum(added for added, _removed in counts), sum(removed for _added, removed in counts))


def patch_line(mark, line):
    return mark + line if line.endswith("\n") else mark + line + "\n\\ No newline at end of file\n"


def hunk_range(start, length):
    return "%d,%d" % (start + 1 if length else start, length)


def patch_text(change):
    """One file of a unified diff that git apply takes."""
    old, new = change.old_lines, change.new_lines
    out = ["diff --git a/%s b/%s\n" % (change.path, change.path)]
    if change.is_new:
        out.append("new file mode 100644\n--- /dev/null\n")
    else:
        out.append("--- a/%s\n" % change.path)
    out.append("+++ b/%s\n" % change.path)
    groups = []
    for operation in change.operations:
        if groups and operation[0] - groups[-1][-1][1] <= 2 * PATCH_CONTEXT:
            groups[-1].append(operation)
        else:
            groups.append([operation])
    for group in groups:
        before = min(PATCH_CONTEXT, group[0][0])
        after = min(PATCH_CONTEXT, len(old) - group[-1][1])
        old_start, new_start = group[0][0] - before, group[0][2] - before
        old_end, new_end = group[-1][1] + after, group[-1][3] + after
        out.append("@@ -%s +%s @@\n" % (hunk_range(old_start, old_end - old_start),
                                        hunk_range(new_start, new_end - new_start)))
        position = old_start
        for i1, i2, j1, j2 in group:
            out.extend(patch_line(" ", line) for line in old[position:i1])
            out.extend(patch_line("-", line) for line in old[i1:i2])
            out.extend(patch_line("+", line) for line in new[j1:j2])
            position = i2
        out.extend(patch_line(" ", line) for line in old[position:old_end])
    return "".join(out)


# ---------------------------------------------------------------------------------------------
# PAINTER-MOVES: the painter's routines that live in the copy's own unit
# ---------------------------------------------------------------------------------------------

def parse_moves(text):
    """(Moves, problems) from the text of PAINTER-MOVES read as LF; Moves is None when there are problems."""
    problems = []
    unit = None
    entries = []
    seen = set()
    for number, raw in enumerate(text.split("\n"), 1):
        where = "%s:%d" % (MOVES_FILE, number)
        if any(not (32 <= ord(c) <= 126 or c == "\t") for c in raw):
            problems.append("%s: not printable ASCII" % where)
            continue
        fields = raw.split("#", 1)[0].split()
        if not fields:
            continue
        if fields[0] == "unit":
            if len(fields) != 2 or not DOTTED_NAME.fullmatch(fields[1]):
                problems.append("%s: write 'unit <dotted unit name>'" % where)
            elif unit is not None:
                problems.append("%s: a second unit line" % where)
            elif entries:
                problems.append("%s: the unit line comes before the entries" % where)
            else:
                unit = fields[1]
            continue
        if fields[0] not in MOVE_MODES or len(fields) < 4:
            problems.append("%s: write '<routine|type|var> <name> <mode> [lead=auto|none|<lines>] fnv=<16 "
                            "lowercase hex digits>'" % where)
            continue
        kind, name, mode = fields[:3]
        options = {}
        for option in fields[3:]:
            key, equals, value = option.partition("=")
            if not equals or key not in ("lead", "fnv") or key in options:
                problems.append("%s: '%s' is not lead=... or fnv=..., or is given twice" % (where, option))
            options[key] = value
        if not re.fullmatch(IDENTIFIER, name):
            problems.append("%s: '%s' is not an identifier" % (where, name))
        if mode not in MOVE_MODES[kind]:
            problems.append("%s: a %s's mode is %s, not '%s'" % (where, kind, " or ".join(MOVE_MODES[kind]), mode))
        if not FNV_TEXT.fullmatch(options.get("fnv", "")):
            problems.append("%s: fnv=<16 lowercase hex digits> is missing or malformed" % where)
        lead = options.get("lead", "auto")
        if not LEAD_TEXT.fullmatch(lead):
            problems.append("%s: lead is auto, none or a number of lines, not '%s'" % (where, lead))
        if name.lower() in seen:
            problems.append("%s: %s is listed twice" % (where, name))
        seen.add(name.lower())
        entries.append(Move(number, kind, name, mode, lead, options.get("fnv", "")))
    if unit is None:
        problems.append("%s: no unit line" % MOVES_FILE)
    if not entries:
        problems.append("%s: no entries" % MOVES_FILE)
    return (None if problems else Moves(unit, entries)), problems


def read_moves(core):
    """(Moves, problems) of core's PAINTER-MOVES."""
    path = os.path.join(core, MOVES_FILE)
    if not os.path.isfile(path):
        return None, ["%s: missing" % MOVES_FILE]
    return parse_moves(normalized(path).decode("latin-1"))


def load_moves(core):
    """core's Moves; raises CheckFailed when PAINTER-MOVES is wrong."""
    moves, problems = read_moves(core)
    if problems:
        raise CheckFailed("\n".join(problems))
    return moves


class PascalText:
    """A Pascal source read as LF text: its lines, the same text with every comment, directive and string
    blanked (line ends kept), and where its comments and directives are. nested: whether a brace comment nests,
    as FPC reads it in objfpc mode; dcc reads it with nested False."""

    CODE, COMMENT, DIRECTIVE, STRING = 0, 1, 2, 3

    def __init__(self, text, label, nested=True):
        self.text = text
        self.label = label
        self.lines = text.split("\n")
        self.starts = []
        offset = 0
        for line in self.lines:
            self.starts.append(offset)
            offset += len(line) + 1
        kinds = bytearray(len(text))
        chars = list(text)
        self.comment_starts = set()
        self.directives = []  # (offset, end, the directive's name in upper case)
        pos = 0
        size = len(text)
        while True:
            match = SOURCE_TOKEN.search(text, pos)
            if match is None:
                break
            start, token = match.start(), match.group()
            if token == "'":
                line_end = text.find("\n", start)
                line_end = size if line_end < 0 else line_end
                close = text.find("'", start + 1, line_end)
                end, kind = (line_end if close < 0 else close + 1), self.STRING
            elif token == "//":
                end = text.find("\n", start)
                end, kind = (size if end < 0 else end), self.COMMENT
                self.comment_starts.add(start)
            else:
                closer = "}" if token == "{" else "*)"
                if text.startswith("$", start + len(token)):
                    close = text.find(closer, start)
                    end = size if close < 0 else close + len(closer)
                    word = WORD.match(text, start + len(token) + 1)
                    name = word.group().upper() if word else ""
                    include = INCLUDE_DIRECTIVE.match(text, start + len(token) + 1, end - len(closer))
                    if name in ("I", "INCLUDE") and include:
                        target = re.split(r"[\\/]", include.group(1).strip().strip("'\""))[-1].lower()
                        name = PUSH_POP_INCLUDES.get(target, name)
                    self.directives.append((start, end, name))
                    kind = self.DIRECTIVE
                else:
                    end, kind = skip_comment(text, start, token, closer, nested), self.COMMENT
                    self.comment_starts.add(start)
            kinds[start:end] = bytes([kind]) * (end - start)
            chars[start:end] = [c if c == "\n" else " " for c in text[start:end]]
            pos = max(end, start + 1)
        self.kinds = kinds
        self.code = "".join(chars)
        self.code_lines = self.code.split("\n")

    def line_of(self, offset):
        return bisect.bisect_right(self.starts, offset) - 1

    def line_kind(self, i):
        """'blank', 'code' (code or a string on it), 'directive' (directives only) or 'comment' (an empty line inside
        a comment too)."""
        start = self.starts[i]
        seen = {self.kinds[start + k] for k, c in enumerate(self.lines[i]) if not c.isspace()}
        if not seen:
            line_end = start + len(self.lines[i])
            inside = line_end < len(self.kinds) and self.kinds[line_end] == self.COMMENT
            return "comment" if inside else "blank"
        if self.CODE in seen or self.STRING in seen:
            return "code"
        return "directive" if seen == {self.DIRECTIVE} else "comment"

    def opens_comment(self, i):
        """Whether line i starts with the opening of a comment (not the rest of one begun above)."""
        line = self.lines[i]
        return self.starts[i] + len(line) - len(line.lstrip()) in self.comment_starts

    def keyword_line(self, word, start=0):
        """The first line from start whose code is word alone at column 0, or None."""
        for i in range(start, len(self.lines)):
            if self.code_lines[i].rstrip().lower() == word:
                return i
        return None

    def parts(self):
        """(the line of interface, the line of implementation, the line of the final end.)."""
        interface = self.keyword_line("interface")
        implementation = self.keyword_line("implementation", (interface or 0) + 1)
        last = max((i for i, line in enumerate(self.code_lines) if line.rstrip().lower() == "end."), default=None)
        if interface is None or implementation is None or last is None or last < implementation:
            raise CheckFailed("%s: no interface, implementation and final end. at column 0" % self.label)
        return interface, implementation, last

    def header_end(self, offset):
        """(the line where the routine header from offset ends, the calling directives after it, in lower case):
        the first ';' outside parentheses, and every 'inline;', 'overload;', 'forward;'... that follows."""
        depth = 0
        pos = offset
        while pos < len(self.code):
            c = self.code[pos]
            if c in "([":
                depth += 1
            elif c in ")]":
                depth -= 1
            elif c == ";" and depth == 0:
                break
            pos += 1
        words = []
        while True:
            match = NEXT_WORD.match(self.code, pos + 1)
            if match is None or match.group(1).lower() not in HEADER_DIRECTIVES:
                break
            semicolon = self.code.find(";", match.end())
            if semicolon < 0:
                break
            words.append(match.group(1).lower())
            pos = semicolon
        return self.line_of(pos), words

    def routines(self, first, last, bodies):
        """Every routine whose header starts at column 0 in lines first..last-1, as Routine. With bodies, each
        has a body up to the first 'end;' at column 0, unless its header says forward or external."""
        found = []
        i = first
        while i < last:
            match = ROUTINE_HEADER.match(self.code_lines[i])
            if match is None:
                i += 1
                continue
            name = re.sub(r"\s+", "", match.group(1))
            header_end, words = self.header_end(self.starts[i] + match.end())
            prototype = not bodies or "forward" in words or "external" in words
            body_end = None
            if not prototype:
                body_end = next((j for j in range(header_end + 1, last)
                                 if self.code_lines[j].rstrip().lower() == "end;"), None)
                if body_end is None:
                    raise CheckFailed("%s:%d: %s: no 'end;' at column 0 ends its body" % (self.label, i + 1, name))
            found.append(Routine(name, "function" in match.group(0).lower().split()[:2], i, header_end, body_end,
                                 prototype))
            i = (header_end if prototype else body_end) + 1
        return found

    def declarations(self, first, last, routines):
        """The names declared at the top level of lines first..last-1, outside the routines: [(section, names,
        line, the section's line)] for every line of a type, var, const, threadvar or resourcestring section
        that declares at column 2, and [(enum, names, line, None)] for the values of an enumeration."""
        inside = set()
        for routine in routines:
            inside.update(range(routine.header_start, (routine.body_end or routine.header_end) + 1))
        found = []
        section = section_line = None
        for i in range(first, last):
            code = self.code_lines[i]
            if i in inside or not code.strip():
                continue
            if not code[0].isspace():
                word = WORD.match(code)
                section = word.group().lower() if word else None
                section_line = i
                if section in DECLARATION_SECTIONS and code.strip().lower() != section:
                    raise CheckFailed("%s:%d: write a %s section's declarations on lines of their own, indented"
                                      % (self.label, i + 1, section))
                continue
            match = TOP_DECLARATION.match(code)
            if section in DECLARATION_SECTIONS and match:
                names = [name.strip() for name in match.group(1).split(",")]
                found.append((section, names, i, section_line))
                if section == "type":
                    enum = re.compile(r"\s*\(").match(code, match.end())
                    if enum:
                        close = self.code.find(")", self.starts[i] + enum.end())
                        found.append(("enum", re.findall(IDENTIFIER, self.code[self.starts[i] + enum.end():close]),
                                      i, None))
        return found

    def declaration_end(self, line, kind):
        """The last line of the type or variable declared at line."""
        match = TOP_DECLARATION.match(self.code_lines[line])
        after = self.code_lines[line][match.end():].strip().lower()
        if kind == "type" and re.match(r"(?:packed\s+)?(?:record|object|class|interface)\b", after) \
                and not after.endswith(";"):
            for j in range(line + 1, len(self.lines)):
                if self.code_lines[j].rstrip().lower() == "  end;":
                    return j
            raise CheckFailed("%s:%d: no '  end;' ends the declaration" % (self.label, line + 1))
        depth = 0
        for pos in range(self.starts[line] + match.end(), len(self.code)):
            c = self.code[pos]
            if c in "([":
                depth += 1
            elif c in ")]":
                depth -= 1
            elif c == ";" and depth == 0:
                return self.line_of(pos)
        raise CheckFailed("%s:%d: no ';' ends the declaration" % (self.label, line + 1))

    def directive_depth(self, offset):
        """(the {$IF} depth, the {$push} depth) of the text at offset."""
        ifs = pushes = 0
        for start, _end, name in self.directives:
            if start >= offset:
                break
            ifs += (name in OPENING_DIRECTIVES) - (name in CLOSING_DIRECTIVES)
            pushes += (name == "PUSH") - (name == "POP")
        return ifs, pushes

    def directive_problems(self, first, last, what):
        """What is wrong with the directives of lines first..last: a {$pop} or {$ENDIF} without its opening,
        an opening without its close, or a switch outside a {$push}, which would outlive the extent."""
        problems = []
        stack = []
        low, high = self.starts[first], self.starts[last] + len(self.lines[last])
        for start, _end, name in self.directives:
            if not low <= start < high:
                continue
            where = "%s:%d: %s" % (self.label, self.line_of(start) + 1, what)
            if name in OPENING_DIRECTIVES or name == "PUSH":
                stack.append("POP" if name == "PUSH" else "ENDIF")
            elif name in CLOSING_DIRECTIVES or name == "POP":
                closes = "POP" if name == "POP" else "ENDIF"
                if not stack or stack[-1] != closes:
                    problems.append("%s: {$%s} closes nothing opened in its extent" % (where, name))
                else:
                    stack.pop()
            elif name not in ("ELSE", "ELSEIF") and "POP" not in stack:
                problems.append("%s: {$%s} outside a {$push} in its extent would outlive it" % (where, name))
        if stack:
            problems.append("%s:%d: %s: its extent leaves %d {$push} or {$IF} open (unbalanced)" % (
                self.label, last + 1, what, len(stack)))
        return problems

    def lead_start(self, top, lead, what):
        """(the first line of the lead comment above line top, problems)."""
        if lead == "none":
            return top, []
        k = top
        while k > 0 and self.line_kind(k - 1) == "comment":
            k -= 1
        if lead == "auto":
            if k < top and not self.opens_comment(k):
                return top, ["%s:%d: %s: the comment above it begins on a line of code; write lead=none or "
                             "lead=<lines>" % (self.label, k + 1, what)]
            return k, []
        start = top - int(lead)
        if start < k or not self.opens_comment(start):
            return top, ["%s:%d: %s: lead=%s: the %s lines above it are not one comment of their own" % (
                self.label, top + 1, what, lead, lead)]
        return start, []

    def text_of(self, extent):
        return "".join(line + "\n" for line in self.lines[extent.start:extent.end + 1])


def code_identifiers(code):
    """{lower-case identifier} of what code (comments and strings blanked) names, not after a '.'."""
    tokens = [match.group() for match in PASCAL_TOKEN.finditer(code)]
    return {token.lower() for i, token in enumerate(tokens)
            if re.fullmatch(IDENTIFIER, token) and (i == 0 or tokens[i - 1] != ".")}


def parameter_names(code, start):
    """The names of the parameter list that starts at the '(' at code[start:], in order."""
    names = []
    depth = 0
    typed = False
    for match in PASCAL_TOKEN.finditer(code, start):
        token = match.group()
        if token == "(":
            depth += 1
        elif token == ")":
            depth -= 1
            if depth == 0:
                break
        elif depth == 1 and token == ";":
            typed = False
        elif depth == 1 and token in (":", "="):
            typed = True
        elif depth == 1 and not typed and re.fullmatch(IDENTIFIER, token) \
                and token.lower() not in PARAMETER_MODIFIERS:
            names.append(token)
    return names


def local_names(code):
    """{lower-case name} that code (comments and strings blanked) declares itself: the names and parameters of its
    routines, the names of its var, const and type sections, and the fields of the records declared there."""
    tokens = [(match.start(), match.group()) for match in PASCAL_TOKEN.finditer(code)]
    names = set()
    blocks = []  # "begin" for begin, case, try, asm; "record" for record and object
    section = False
    expect = False
    i = 0
    while i < len(tokens):
        token = tokens[i][1]
        word = token.lower()
        if word in ("function", "procedure", "constructor", "destructor") and not blocks:
            if i + 1 < len(tokens) and re.fullmatch(IDENTIFIER, tokens[i + 1][1]):
                names.add(tokens[i + 1][1].lower())
                if i + 2 < len(tokens) and tokens[i + 2][1] == "(":
                    names.update(name.lower() for name in parameter_names(code, tokens[i + 2][0]))
            section = False
        elif word in ("begin", "case", "try", "asm"):
            blocks.append("begin")
            section = False
        elif word in ("record", "object"):
            blocks.append("record")
            expect = True
        elif word == "end":
            if blocks:
                blocks.pop()
        elif not blocks and word in ("var", "const", "type", "threadvar", "label"):
            section = True
            expect = True
        elif (section and not blocks) or (blocks and blocks[-1] == "record"):
            if token == ";":
                expect = True
            elif expect and re.fullmatch(IDENTIFIER, token):
                names.add(word)
                while i + 2 < len(tokens) and tokens[i + 1][1] == "," \
                        and re.fullmatch(IDENTIFIER, tokens[i + 2][1]):
                    names.add(tokens[i + 2][1].lower())
                    i += 2
                expect = False
        i += 1
    return names


def find_moves(src, moves, where):
    """({name: Extent}, problems): every entry of moves in src. where is "painter" for the baseline's
    tyControls.Painter.pas (routines, types and variables in its implementation) or "unit" for the copy's own
    unit (routines in its implementation, types and variables in its interface)."""
    interface, implementation, last = src.parts()
    bodies = src.routines(implementation + 1, last, True)
    prototypes = src.routines(interface + 1, implementation, False)
    if where == "painter":
        declared = src.declarations(implementation + 1, last, bodies)
    else:
        declared = src.declarations(interface + 1, implementation, prototypes)
    extents = {}
    problems = []
    for entry in moves.entries:
        what = "%s %s" % (entry.kind, entry.name)
        if entry.kind == "routine":
            matches = [r for r in bodies if r.name.lower() == entry.name.lower() and not r.prototype]
            if len(matches) != 1:
                problems.append("%s: %s: %s" % (src.label, what, "not found" if not matches else
                                                "found %d times, at lines %s" % (len(matches), ", ".join(
                                                    str(r.header_start + 1) for r in matches))))
                continue
            routine = matches[0]
            top = routine.header_start
            while top > 0 and src.line_kind(top - 1) == "directive":
                top -= 1
            start, lead_problems = src.lead_start(top, entry.lead, what)
            problems.extend(lead_problems)
            end = routine.body_end
            while src.directive_problems(top, end, what) and end + 1 < last \
                    and src.line_kind(end + 1) == "directive" \
                    and all(name in CLOSING_DIRECTIVES or name == "POP" for offset, _e, name in src.directives
                            if src.line_of(offset) == end + 1):
                end += 1
            problems.extend(src.directive_problems(top, end, what))
            if where == "painter":
                twins = [r for r in prototypes + bodies if r.name.lower() == entry.name.lower() and r.prototype]
                in_interface = [r for r in twins if r.header_start < implementation]
                forwarded = [r for r in twins if r.header_start > implementation]
                if forwarded:
                    problems.append("%s:%d: %s has a forward declaration; carving one is not handled" % (
                        src.label, forwarded[0].header_start + 1, what))
                if entry.mode == "forward" and len(in_interface) != 1:
                    problems.append("%s: %s: a forward entry keeps the interface's declaration, and there are %d"
                                    % (src.label, what, len(in_interface)))
                if entry.mode == "move" and in_interface:
                    problems.append("%s:%d: %s is declared in the interface: its mode is forward, not move" % (
                        src.label, in_interface[0].header_start + 1, what))
                if entry.mode == "forward" and top != routine.header_start:
                    problems.append("%s: %s: a forwarded routine with directives around it is not handled" % (
                        src.label, what))
            extents[entry.name] = Extent(start, end, routine)
            continue
        section = "type" if entry.kind == "type" else "var"
        matches = [(names, line, section_line) for kind, names, line, section_line in declared
                   if kind == section and any(name.lower() == entry.name.lower() for name in names)]
        if len(matches) != 1:
            problems.append("%s: %s: %s" % (src.label, what, "not found in a %s section" % section if not matches
                                            else "found %d times" % len(matches)))
            continue
        names, line, section_line = matches[0]
        if len(names) != 1:
            problems.append("%s:%d: %s shares its line with %s: one name per line" % (
                src.label, line + 1, what, ", ".join(name for name in names if name != entry.name)))
            continue
        end = src.declaration_end(line, entry.kind)
        alone = [other for kind, _n, other, other_section in declared
                 if other_section == section_line and other != line and kind != "enum"] == []
        top = section_line if alone else line
        start, lead_problems = src.lead_start(top, entry.lead, what)
        problems.extend(lead_problems)
        problems.extend(src.directive_problems(top, end, what))
        extents[entry.name] = Extent(start, end, None)
    for entry in moves.entries:
        extent = extents.get(entry.name)
        if extent is not None and src.directive_depth(src.starts[extent.start]) != (0, 0):
            problems.append("%s:%d: %s %s lies inside an enclosing {$IF...} or {$push}" % (
                src.label, extent.start + 1, entry.kind, entry.name))
    ordered = sorted(extents.items(), key=lambda item: item[1].start)
    for (name_a, a), (name_b, b) in zip(ordered, ordered[1:]):
        if b.start <= a.end:
            problems.append("%s:%d: the extents of %s and %s overlap" % (src.label, b.start + 1, name_a, name_b))
    return extents, problems


def check_nesting(text, label, extents):
    """An extent must read the same whether brace comments nest (FPC) or not (dcc)."""
    flat = PascalText(text, label, nested=False)
    nested = PascalText(text, label, nested=True)
    return ["%s:%d: %s: a nested comment, which FPC and dcc read differently" % (label, extent.start + 1, name)
            for name, extent in sorted(extents.items(), key=lambda item: item[1].start)
            if flat.code_lines[extent.start:extent.end + 1] != nested.code_lines[extent.start:extent.end + 1]]


def check_moves_unit(core, moves):
    """What is wrong with the copy's own unit against PAINTER-MOVES: every entry there once, nothing else declared
    at its top level, and every routine declared in its interface with the header its body has."""
    rel = "units/%s.pas" % moves.unit
    path = os.path.join(core, "units", moves.unit + ".pas")
    if not os.path.isfile(path):
        return ["%s: missing, and %s names it" % (rel, MOVES_FILE)]
    try:
        text = normalized(path).decode("latin-1")
        src = PascalText(text, rel)
        extents, problems = find_moves(src, moves, "unit")
        problems.extend(check_nesting(text, rel, extents))
        interface, implementation, last = src.parts()
        bodies = src.routines(implementation + 1, last, True)
        prototypes = src.routines(interface + 1, implementation, False)
        declared = (src.declarations(interface + 1, implementation, prototypes)
                    + src.declarations(implementation + 1, last, bodies))
    except CheckFailed as failure:
        return [str(failure)]
    listed = {(entry.kind, entry.name.lower()) for entry in moves.entries}
    for routine in bodies + prototypes:
        if ("routine", routine.name.lower()) not in listed:
            problems.append("%s:%d: %s %s is not in %s" % (rel, routine.header_start + 1, "routine" if routine in
                                                            bodies else "the declaration of",
                                                            routine.name, MOVES_FILE))
    for section, names, line, _section_line in declared:
        kind = {"type": "type", "var": "var"}.get(section)
        for name in names:
            if section != "enum" and (kind is None or (kind, name.lower()) not in listed):
                problems.append("%s:%d: %s %s is not in %s" % (rel, line + 1, section, name, MOVES_FILE))
    for entry in moves.entries:
        if entry.kind != "routine" or entry.name not in extents:
            continue
        routine = extents[entry.name].routine
        mine = [r for r in prototypes if r.name.lower() == entry.name.lower()]
        if len(mine) != 1:
            problems.append("%s: routine %s: declared %d times in the interface, expected once" % (
                rel, entry.name, len(mine)))
        elif header_code(src, mine[0]) != header_code(src, routine):
            problems.append("%s:%d: routine %s: the interface declares it '%s', its body's header is '%s'" % (
                rel, mine[0].header_start + 1, entry.name, header_code(src, mine[0]), header_code(src, routine)))
    return problems


def header_code(src, routine):
    """A routine's header as code, every run of white space one blank."""
    return " ".join("".join(src.code_lines[routine.header_start:routine.header_end + 1]).split())


def check_moves(core):
    """verify's check of PAINTER-MOVES: its format, and the copy's own unit against it."""
    moves, problems = read_moves(core)
    if moves is None:
        return problems
    return check_moves_unit(core, moves)


def forwarder(src, routine, unit):
    """The body of a forwarded routine: one call of the copy's unit, qualified, so that it does not call itself."""
    start = src.starts[routine.header_start]
    end = src.starts[routine.header_end] + len(src.lines[routine.header_end])
    header = src.code[start:end]
    after_name = ROUTINE_HEADER.match(header).end()
    opening = re.compile(r"\s*\(").match(header, after_name)
    names = parameter_names(header, opening.end() - 1) if opening else []
    call = "%s.%s%s" % (unit, routine.name, "(%s)" % ", ".join(names) if names else "")
    return ["begin", "  %s%s;" % ("Result := " if routine.function else "", call), "end;"]


def carve_painter(text, moves, label):
    """(the carved text, the lines saying what was done, {name: the extent's text}, problems): tyControls.Painter.pas
    (LF text) with every entry of moves taken out, or forwarded, and moves.unit appended to its implementation's
    uses clause, by the rules of delphi/core/README.md ("PainterMath and PAINTER-MOVES")."""
    src = PascalText(text, label)
    extents, problems = find_moves(src, moves, "painter")
    problems.extend(check_nesting(text, label, extents))
    texts = {}
    changed = []  # entries whose text is not the one hashed: reported, but the carve and closure still run
    for entry in moves.entries:
        if entry.name not in extents:
            continue
        texts[entry.name] = src.text_of(extents[entry.name])
        value = "%016x" % fnv1a64(texts[entry.name].encode("latin-1"))
        if value != entry.fnv:
            changed.append("%s:%d: %s %s: its text has fnv=%s, %s says %s: it changed in the baseline; review the "
                           "change, bring it into %s.pas, then write the new hash" % (
                               label, extents[entry.name].start + 1, entry.kind, entry.name, value, MOVES_FILE,
                               entry.fnv, moves.unit))
    _interface, implementation, _last = src.parts()
    uses = NEXT_WORD.match(src.code, src.starts[implementation + 1] - 1)
    if uses is None or uses.group(1).lower() != "uses":
        problems.append("%s:%d: the implementation has no uses clause first" % (label, implementation + 1))
        return None, [], texts, problems + changed
    semicolon = src.code.find(";", uses.end())
    if moves.unit.lower() in [name.lower() for name in re.findall(r"[\w.]+", src.code[uses.end():semicolon])]:
        problems.append("%s: the implementation's uses clause names %s already" % (label, moves.unit))
    uses_line = src.line_of(semicolon)
    early = [name for name, extent in extents.items() if extent.start <= uses_line]
    if early:
        problems.append("%s: %s lie before the implementation's uses clause" % (label, ", ".join(early)))
    if problems:
        return None, [], texts, problems + changed
    problems = changed
    lines = list(src.lines)
    done = []
    for entry in sorted(moves.entries, key=lambda e: extents[e.name].start, reverse=True):
        extent = extents[entry.name]
        span = "lines %d-%d" % (extent.start + 1, extent.end + 1)
        if entry.mode == "forward":
            routine = extent.routine
            lines[routine.header_end + 1:routine.body_end + 1] = forwarder(src, routine, moves.unit)
            done.append("carve: %s %s: forwarded, %s; its body (lines %d-%d) now calls %s" % (
                entry.kind, entry.name, span, routine.header_end + 2, routine.body_end + 1, moves.unit))
            continue
        first, last = extent.start, extent.end
        if last + 1 < len(lines) and not lines[last + 1].strip():
            last += 1
        elif first > 0 and not lines[first - 1].strip():
            first -= 1
        del lines[first:last + 1]
        done.append("carve: %s %s: moved, %s (%d lines)" % (
            entry.kind, entry.name, span, extent.end - extent.start + 1))
    column = semicolon - src.starts[uses_line]
    lines[uses_line] = lines[uses_line][:column] + ", " + moves.unit + lines[uses_line][column:]
    done.reverse()
    done.append("carve: %s appended to the implementation's uses clause, line %d" % (moves.unit, uses_line + 1))
    carved = "\n".join(lines)
    problems.extend(closure_problems(carved, src, extents, moves, label))
    return (None if problems else carved), done, texts, problems


def closure_problems(carved, src, extents, moves, label):
    """The closure (rule 11): a carved extent names nothing that stays in tyControls.Painter, and no moved name
    stays declared there."""
    rest = PascalText(carved, label)
    interface, implementation, last = rest.parts()
    routines = rest.routines(interface + 1, implementation, False) + rest.routines(implementation + 1, last, True)
    staying = {routine.name.lower() for routine in routines if "." not in routine.name}
    for _section, names, _line, _section_line in (rest.declarations(interface + 1, implementation, routines)
                                                   + rest.declarations(implementation + 1, last, routines)):
        staying.update(name.lower() for name in names)
    moved = {entry.name.lower() for entry in moves.entries}
    problems = ["%s: %s %s is still declared in tyControls.Painter after the carve, and would hide the unit's" % (
        label, entry.kind, entry.name) for entry in moves.entries
        if entry.mode == "move" and entry.name.lower() in staying]
    # a forwarded routine stays in the painter by design, and the unit has it too
    staying -= {entry.name.lower() for entry in moves.entries if entry.mode == "forward"}
    for entry in moves.entries:
        extent = extents[entry.name]
        code = "\n".join(src.code_lines[extent.start:extent.end + 1])
        named = code_identifiers(code) - local_names(code) - moved
        for name in sorted(named & staying):
            problems.append("%s:%d: %s %s names %s, which stays in tyControls.Painter (closure)" % (
                label, extent.start + 1, entry.kind, entry.name, name))
    return problems


def compare_moves(painter_texts, core, moves):
    """[(entry, the baseline's text, the copy's text)] of every entry found on both sides."""
    rel = "units/%s.pas" % moves.unit
    src = PascalText(normalized(os.path.join(core, "units", moves.unit + ".pas")).decode("latin-1"), rel)
    extents, problems = find_moves(src, moves, "unit")
    if problems:
        raise CheckFailed("\n".join(problems))
    return [(entry, painter_texts[entry.name], src.text_of(extents[entry.name]))
            for entry in moves.entries if entry.name in painter_texts]


def print_move_differences(pairs, moves):
    """diff's per-entry part: what the copy's unit changed in each carved text (the neutral rewrites)."""
    changed = 0
    for entry, old, new in pairs:
        if old == new:
            print("moved %s %s (%s): the same text, %d lines" % (entry.kind, entry.name, entry.mode,
                                                                  old.count("\n")))
            continue
        changed += 1
        print("moved %s %s (%s): differs from the baseline's text:" % (entry.kind, entry.name, entry.mode))
        for line in difflib.unified_diff(old.split("\n")[:-1], new.split("\n")[:-1], "baseline %s" % PAINTER_FILE,
                                         "copy units/%s.pas" % moves.unit, n=1, lineterm=""):
            print("    " + line)
    print("moved: %d entries, %d differ from the baseline's text" % (len(pairs), changed))


# ---------------------------------------------------------------------------------------------
# The two trees
# ---------------------------------------------------------------------------------------------

class Tree:
    """One side of the check, a folder directly inside the work folder."""

    def __init__(self, work, side):
        self.side = side
        self.root = os.path.join(work, side)
        self.tycore = os.path.join(self.root, "tycore")
        self.chart = os.path.join(self.root, "chart")
        self.pcp = os.path.join(self.root, "pcp")
        self.logs = os.path.join(self.root, "logs")
        self.results = os.path.join(self.root, "results")


def is_inside(path, folder):
    """Whether path is folder or lies under it."""
    path = os.path.normcase(os.path.realpath(path))
    folder = os.path.normcase(os.path.realpath(folder))
    try:
        return os.path.commonpath((path, folder)) == folder
    except ValueError:  # on different drives
        return False


def check_work_folder(work, ty_repo, core):
    for name, folder in (("this repository", ROOT), ("this repository's main checkout", main_checkout()),
                         ("the TyControls repository", ty_repo), ("the copy", core)):
        if is_inside(work, folder):
            raise CheckFailed("the work folder %s is inside %s (%s)" % (work, name, folder))
        if is_inside(folder, work):
            raise CheckFailed("the work folder %s holds %s (%s)" % (work, name, folder))


def prepare_work_folder(work):
    """Makes the work folder ours: new, empty or already marked. Any other folder is left alone."""
    marker = os.path.join(work, WORK_MARKER)
    if os.path.isfile(marker):
        return
    if os.path.isdir(work) and os.listdir(work):
        raise CheckFailed("the work folder %s is not empty and has no %s: this check did not make it"
                          % (work, WORK_MARKER))
    os.makedirs(work, exist_ok=True)
    with open(marker, "w", encoding="ascii", newline="\n") as f:
        f.write("made by scripts/core-copy-check.py; its subfolders may be deleted by it\n")


@contextlib.contextmanager
def work_lock(work):
    """Keeps a second run out of the work folder, where it would delete this run's trees."""
    path = os.path.join(work, WORK_LOCK)
    try:
        lock = os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
    except FileExistsError:
        with open(path, "r", encoding="ascii", errors="replace") as f:
            holder = f.read().strip()
        raise CheckFailed("the work folder is locked (%s). If no run is going, one died: delete %s"
                          % (holder, path))
    with os.fdopen(lock, "w", encoding="ascii") as f:
        f.write("process %d, started %s\n" % (os.getpid(), time.strftime("%Y-%m-%d %H:%M:%S")))
    try:
        yield
    finally:
        try:
            os.remove(path)
        except OSError as error:
            print("warning: could not delete the lock %s (%s); delete it before the next run" % (path, error))


def remove_work_child(work, child):
    """Deletes a folder the check made: only a direct child of a work folder that carries the marker."""
    if not os.path.isfile(os.path.join(work, WORK_MARKER)):
        raise CheckFailed("refusing to delete %s: %s has no %s" % (child, work, WORK_MARKER))
    real_work = os.path.normcase(os.path.realpath(work))
    real_child = os.path.normcase(os.path.realpath(child))
    if os.path.dirname(real_child) != real_work or real_child == real_work:
        raise CheckFailed("refusing to delete %s: it is not directly inside %s" % (child, work))
    if os.path.exists(child):
        try:
            shutil.rmtree(child)
        except OSError as error:
            raise CheckFailed("cannot delete %s: %s" % (child, error))


def snapshot_copy(args):
    """Copies the copy into the work folder and checks the result; only the snapshot is used from here on.
    The copies get the time of copying, not their sources' (shutil.copy, not copy2): the work folder is often in
    the system's temporary directory, where a cleanup such as Windows' Storage Sense deletes files by their date,
    and it did delete a snapshot's older files in the middle of a run (2026-12-08)."""
    remove_work_child(args.work, args.snapshot)
    shutil.copytree(args.core, args.snapshot, copy_function=shutil.copy)
    remove_work_child(args.work, args.transcript_snapshot)
    os.makedirs(args.transcript_snapshot)
    for name in TRANSCRIPT_SOURCES:
        shutil.copyfile(os.path.join(TESTS_DIR, name), os.path.join(args.transcript_snapshot, name))
    shutil.copytree(os.path.join(TESTS_DIR, TRANSCRIPT_FIXTURES),
                    os.path.join(args.transcript_snapshot, TRANSCRIPT_FIXTURES), copy_function=shutil.copy)
    sites = conditional_sites(args.snapshot)
    problems = (check_baseline(args.snapshot) + check_units(args.snapshot) + check_unit_settings(args.snapshot)
                + check_line_lengths(args.snapshot) + check_conditional_limit(args.snapshot, sites)
                + check_moves(args.snapshot) + check_projects())
    if problems:
        print_sites(sites)
        raise CheckFailed("\n".join(problems))


def files_under(folder):
    """{path relative to folder, with /: full path} of every file."""
    found = {}
    for current, _dirs, names in os.walk(folder):
        for name in names:
            path = os.path.join(current, name)
            found[os.path.relpath(path, folder).replace(os.sep, "/")] = path
    return found


def transcript_inputs(folder):
    """{path relative to folder, with /: full path} of what the transcript is built from and reads."""
    found = {name: os.path.join(folder, name) for name in TRANSCRIPT_SOURCES}
    for rel, path in files_under(os.path.join(folder, TRANSCRIPT_FIXTURES)).items():
        found[TRANSCRIPT_FIXTURES + "/" + rel] = path
    return found


def changed_files(live, kept):
    """The sorted keys of two {name: path} whose files are not the same, byte for byte."""
    changed = []
    for rel in sorted(set(live) | set(kept)):
        if rel not in live or rel not in kept:
            changed.append(rel)
            continue
        with open(live[rel], "rb") as a, open(kept[rel], "rb") as b:
            if a.read() != b.read():
                changed.append(rel)
    return changed


def changed_since_snapshot(core, snapshot):
    """The files, sorted, in which the copy no longer equals the snapshot, byte for byte."""
    return changed_files(files_under(core), files_under(snapshot))


def export_commit(repo, commit, folder):
    """Extracts git archive of commit into folder, which is created. The files get the time of extracting, not the
    commit's (see snapshot_copy: a cleanup of the temporary directory goes by the files' dates)."""
    os.makedirs(folder)
    archive = folder + ".tar"
    git(repo, "archive", "--format=tar", "--output=" + archive, commit)
    now = time.time()
    with tarfile.open(archive) as tar:
        tar.extractall(folder, filter=lambda member, path: tarfile.data_filter(member, path).replace(mtime=now))
    os.remove(archive)


def overlay_copy(core, tycore):
    """Puts the copy into a TyControls export and carves its tyControls.Painter.pas by PAINTER-MOVES; returns lines
    saying what was done."""
    source = os.path.join(tycore, "source")
    moves = load_moves(core)
    units, extras = overlay_parts(core)
    for name in units:
        target = os.path.join(source, name)
        if name == moves.unit + ".pas":
            if os.path.exists(target):
                raise CheckFailed("overlay: units/%s would overwrite the baseline's file" % name)
        elif not os.path.isfile(target):
            raise CheckFailed("overlay: units/%s is not in the baseline's source/" % name)
        shutil.copyfile(os.path.join(core, "units", name), target)
    for name in extras:
        target = os.path.join(source, name)
        if os.path.exists(target):
            raise CheckFailed("overlay: lazarus/%s would overwrite the baseline's file" % name)
        shutil.copyfile(os.path.join(core, "lazarus", name), target)
    painter = os.path.join(source, PAINTER_FILE)
    if not os.path.isfile(painter):
        raise CheckFailed("overlay: the baseline has no source/%s to carve" % PAINTER_FILE)
    with open(painter, "rb") as f:
        data = f.read()
    carved, done, _texts, problems = carve_painter(data.replace(b"\r\n", b"\n").decode("latin-1"), moves,
                                                   "overlay source/" + PAINTER_FILE)
    if problems:
        raise CheckFailed("\n".join(problems))
    carved = carved.encode("latin-1")
    with open(painter, "wb") as f:
        f.write(carved.replace(b"\n", b"\r\n") if b"\r\n" in data else carved)
    new_units = added_units(extras) + [moves.unit]
    path = os.path.join(tycore, TY_PACKAGE)
    with open(path, "rb") as f:
        text = f.read().decode("utf-8")
    with open(path, "wb") as f:
        f.write(lpk_with_units(text, new_units).encode("utf-8"))
    summary = "overlay: %d units replaced, 1 added (%s), %d files added from lazarus/, %d items added to %s, %s " \
              "carved by %s:" % (len(units) - 1, moves.unit, len(extras), len(new_units), TY_PACKAGE, PAINTER_FILE,
                                 MOVES_FILE)
    return [summary] + ["  " + line for line in done]


def engine_test_code(text):
    """text with its comments and string literals blanked, line ends kept, as TyControls' test.engine.nolcl
    blanks them (its CodeOnly): brace comments nest, and a directive is one of them, so that both branches of
    a conditional stay; a string ends at the next quote."""
    out = list(text)
    n = len(text)

    def blank(start, end):
        for k in range(start, min(end, n)):
            if out[k] not in "\r\n":
                out[k] = " "
    i = 0
    while i < n:
        c = text[i]
        if c == "'":
            end = text.find("'", i + 1)
            end = n if end < 0 else end + 1
            blank(i, end)
            i = end
        elif c == "{":
            depth = 0
            start = i
            while i < n:
                if text[i] == "{":
                    depth += 1
                elif text[i] == "}":
                    depth -= 1
                i += 1
                if depth == 0:
                    break
            blank(start, i)
        elif text.startswith("(*", i):
            end = text.find("*)", i + 1)    # as the test: "(*)" is a whole comment
            end = n if end < 0 else end + 2
            blank(i, end)
            i = end
        elif text.startswith("//", i):
            end = LINE_END.search(text, i)
            end = end.start() if end else n
            blank(i, end)
            i = end
        else:
            i += 1
    return "".join(out)


def engine_test_uses(text):
    """The units text names in its uses clauses, as TyControls' test.engine.nolcl reads them (its TyUsedUnits):
    after the word uses, every word up to the next ';' but 'in', each once."""
    found = []
    in_uses = False
    for match in USES_WORD.finditer(engine_test_code(text)):
        word = match.group()
        if word == ";":
            in_uses = False
        elif not in_uses:
            in_uses = word.lower() == "uses"
        elif word.lower() != "in" and word.lower() not in [name.lower() for name in found]:
            found.append(word)
    return found


def widen_engine_test(core, tycore):
    """On the overlay tree: lets TyControls' engine test allow the units of lazarus/ that the copy's units name,
    once each of them is found to name only units the test allows. Returns a line saying what was done."""
    path = os.path.join(tycore, *ENGINE_TEST.split("/"))
    if not os.path.isfile(path):
        return "overlay: the baseline has no %s, no test widened" % ENGINE_TEST
    units, extras = overlay_parts(core)
    own = {name.lower(): name for name in added_units(extras)}
    named = {}  # the lazarus/ units the copy names, in the order met: how many of its units name each
    for unit in units:
        for used in engine_test_uses(normalized(os.path.join(core, "units", unit)).decode("latin-1")):
            name = own.get(used.lower())
            if name:
                named[name] = named.get(name, 0) + 1
    if not named:
        return "overlay: no unit of the copy names a unit of lazarus/, %s left as it is" % ENGINE_TEST
    with open(path, "rb") as f:
        text = f.read().decode("latin-1")
    engine = list(ENGINE_TEST_ENGINE.finditer(text))
    allowed = list(ENGINE_TEST_ALLOWED.finditer(text))
    if len(engine) != 1 or len(allowed) != 1:
        raise CheckFailed("overlay: %s: expected one list EngineUnits and one list AllowedOutside written "
                          "'<name>: array[0..<n>] of string = (...);', found %d and %d: the test changed, and run "
                          "must learn its new form" % (ENGINE_TEST, len(engine), len(allowed)))
    match = allowed[0]
    accepted = set()
    for label, bound, body in (("EngineUnits", int(engine[0].group(1)), engine[0].group(2)),
                               ("AllowedOutside", int(match.group(2)), match.group(4))):
        names = QUOTED_NAME.findall(body)
        if len(names) != bound + 1:
            raise CheckFailed("overlay: %s: %s is declared with %d names and lists %d" % (
                ENGINE_TEST, label, bound + 1, len(names)))
        accepted.update(name.lower() for name in names)
    for name in named:
        outside = [used for used in engine_test_uses(normalized(os.path.join(core, "lazarus", name + ".pas"))
                                                      .decode("latin-1"))
                   if used.lower() not in accepted]
        if outside:
            raise CheckFailed("overlay: lazarus/%s.pas names %s, which %s does not allow; the copy's units name "
                              "%s, so its test would fail on the overlay tree, and rightly" % (
                                  name, ", ".join(outside), ENGINE_TEST, name))
    # once TyControls' own test allows a unit (its own fix), it is not added a second time
    fresh = {name: count for name, count in named.items() if name.lower() not in accepted}
    if not fresh:
        return "overlay: %s already allows %s (lazarus/, named by units of the copy), left as it is" % (
            ENGINE_TEST, ", ".join(named))
    named = fresh
    widened = (match.group(1) + str(int(match.group(2)) + len(named)) + match.group(3) + match.group(4)
               + "".join(", '%s'" % name for name in named) + match.group(5))
    with open(path, "wb") as f:
        f.write((text[:match.start()] + widened + text[match.end():]).encode("latin-1"))
    return "overlay: widened TyControls' %s: AllowedOutside also allows %s (lazarus/, named by units of " \
           "the copy; each names only units the test allows)" % (
               ENGINE_TEST, ", ".join("%s (%d units)" % (name, count) for name, count in named.items()))


def lazbuild(args, tree, arguments, log_path):
    """Every lazbuild call goes through here: always the tree's own config, never its dependencies.

    Returns the exit code, or None when it ran out of time."""
    command = [args.lazbuild, "--pcp=" + tree.pcp, "--skip-dependencies"] + arguments
    with open(log_path, "wb") as log:
        try:
            return subprocess.run(command, cwd=tree.root, stdin=subprocess.DEVNULL, stdout=log,
                                  stderr=subprocess.STDOUT, timeout=BUILD_TIMEOUT,
                                  creationflags=NO_WINDOW).returncode
        except subprocess.TimeoutExpired:
            return None


def build_failure(tree, step, code, log_path):
    """The error for a lazbuild step that failed: which tree, which step, what the compiler said."""
    with open(log_path, "rb") as f:
        errors = [line.strip().decode("utf-8", "replace") for line in f if BUILD_ERROR.search(line)]
    outcome = "ran out of time" if code is None else "exit code %d" % code
    lines = ["BUILD FAILED: %s tree, step \"%s\": %s" % (tree.side, step, outcome)]
    lines.extend("  " + error[:300] for error in errors[:MAX_BUILD_ERRORS])
    lines.append("  log: %s" % log_path)
    return CheckFailed("\n".join(lines))


def same_file(a, b):
    return os.path.normcase(os.path.abspath(a)) == os.path.normcase(os.path.abspath(b))


def package_links(pcp):
    """{lowercase package name: file} of the user's package links in a private config."""
    root = ElementTree.parse(os.path.join(pcp, "packagefiles.xml")).getroot()
    links = {}
    for item in root.findall("UserPkgLinks/*"):
        name, filename = item.find("Name"), item.find("Filename")
        if name is not None and filename is not None:
            links[name.get("Value", "").lower()] = filename.get("Value", "")
    return links


def check_links(args, tree):
    """The private config must lead to this tree's packages, not to any other copy of them."""
    links = package_links(tree.pcp)
    expected = (("bgrabitmappack", args.bgrabitmap),
                ("tycontrols", os.path.join(tree.tycore, TY_PACKAGE)),
                ("tyadvancechart", os.path.join(tree.chart, CHART_PACKAGE)))
    for name, path in expected:
        if name not in links:
            raise CheckFailed("%s tree: no link for %s in %s" % (tree.side, name, tree.pcp))
        if not same_file(links[name], path):
            raise CheckFailed("%s tree: %s is linked to %s, expected %s" % (tree.side, name, links[name], path))


def write_private_config(args, tree):
    os.makedirs(tree.pcp)
    os.makedirs(tree.logs)
    shutil.copyfile(args.environment_options, os.path.join(tree.pcp, "environmentoptions.xml"))
    packages = (args.bgrabitmap, os.path.join(tree.tycore, TY_PACKAGE), os.path.join(tree.chart, CHART_PACKAGE))
    for number, package in enumerate(packages, 1):
        log_path = os.path.join(tree.logs, "link%d.log" % number)
        code = lazbuild(args, tree, ["--add-package-link", package], log_path)
        if code != 0:
            raise build_failure(tree, "--add-package-link " + os.path.basename(package), code, log_path)
    check_links(args, tree)


def check_built_against_tree(tree, step, log_path):
    """A chart build must have compiled against this tree's TyControls, not another copy of it."""
    wanted = os.path.join(tree.tycore, "lib").lower()
    with open(log_path, "rb") as f:
        log = f.read().lower()
    if not any(wanted.encode(encoding, "replace") in log for encoding in ("utf-8", locale.getpreferredencoding(False))):
        raise CheckFailed("%s tree, step \"%s\": the log does not show %s\n  log: %s" % (
            tree.side, step, os.path.join(tree.tycore, "lib"), log_path))


def build_tree(args, tree, timings):
    for number, (folder, project) in enumerate(BUILD_STEPS, 1):
        step = "lazbuild -B %s/%s" % (folder, project)
        log_path = os.path.join(tree.logs, "build%d.log" % number)
        with stage(timings, "%s: %s" % (tree.side, step)):
            path = os.path.join(getattr(tree, folder), *project.split("/"))
            code = lazbuild(args, tree, ["-B", path], log_path)
            if code != 0:
                raise build_failure(tree, step, code, log_path)
            if folder == "chart":
                check_built_against_tree(tree, step, log_path)


# ---------------------------------------------------------------------------------------------
# The test programs
# ---------------------------------------------------------------------------------------------

def suite_result(run=0, errors=0, failures=0, ignored=0, problem=None):
    result = {"run": run, "errors": errors, "failures": failures, "ignored": ignored}
    if problem:
        result["problem"] = problem
    return result


def suite_counts(result):
    return tuple(result[key] for key in COUNT_KEYS)


def suite_failed(result):
    return bool(result["errors"] or result["failures"] or result.get("problem"))


def describe_result(result):
    text = "run %d, errors %d, failures %d, ignored %d" % suite_counts(result)
    return text + " (%s)" % result["problem"] if result.get("problem") else text


def parse_suite_output(data, exit_code):
    """The result of one suite from what its process printed."""
    counts = {}
    for key, pattern in COUNT_LINES:
        found = pattern.findall(data)
        if not found:
            return suite_result(problem="no result lines, exit code %d" % exit_code)
        counts[key] = int(found[-1])
    totals = SUITE_TOTALS.findall(data)
    if not totals:
        return suite_result(problem="no totals line, exit code %d" % exit_code)
    result = suite_result(ignored=int(totals[0]), **counts)
    if exit_code != 0 and not suite_failed(result):
        result["problem"] = "exit code %d after reporting no failure" % exit_code
    return result


def run_suite(exe, env, suite, out_path):
    """Runs one suite in its own process, its output going to out_path."""
    try:
        with open(out_path, "wb") as out:
            done = subprocess.run([exe, "--suite=" + suite, "--format=plain"], cwd=os.path.dirname(exe), env=env,
                                  stdin=subprocess.DEVNULL, stdout=out, stderr=subprocess.STDOUT,
                                  timeout=SUITE_TIMEOUT, creationflags=NO_WINDOW)
    except subprocess.TimeoutExpired:
        return suite_result(problem="timed out after %d s" % SUITE_TIMEOUT)
    with open(out_path, "rb") as f:
        return parse_suite_output(f.read(), done.returncode)


def needs_second_run(suite, result, reference):
    """Whether a suite's first result, from among the others, may not be what it gives alone.

    reference is the pristine tree's {suite: result}, or None while running the pristine tree. There
    every suite that ignores something runs alone, so that the overlay is compared with a calm value."""
    if suite_failed(result):
        return True
    if reference is None:
        return result["ignored"] > 0
    return suite in reference and result["ignored"] != reference[suite]["ignored"]


def settle(first, rerun, reference=None, extra_runs=0):
    """Runs the suites that need it once more; the last result counts.

    first is {suite: result}, rerun(suite) gives a new result. A suite still failing is run up to
    extra_runs more times, until it passes. Returns (the results, the sorted suites that were wrong
    the first time and right in the end)."""
    final = dict(first)
    flaky = []
    for suite in sorted(name for name, result in first.items() if needs_second_run(name, result, reference)):
        again = rerun(suite)
        for _attempt in range(extra_runs):
            if not suite_failed(again):
                break
            again = rerun(suite)
        final[suite] = again
        wanted = reference[suite]["ignored"] if reference and suite in reference else again["ignored"]
        if (not suite_failed(again) and again["ignored"] == wanted
                and (suite_failed(first[suite]) or first[suite]["ignored"] != wanted)):
            flaky.append(suite)
    return final, flaky


def list_suites(exe, env, out_folder):
    """(the sorted suite names, the number of tests) a test program lists."""
    if not os.path.isfile(exe):
        raise CheckFailed("%s: was not built" % exe)
    list_path = os.path.join(out_folder, "list.xml")
    try:
        with open(list_path, "wb") as out:
            code = subprocess.run([exe, "--list"], cwd=os.path.dirname(exe), env=env, stdin=subprocess.DEVNULL,
                                  stdout=out, stderr=subprocess.DEVNULL, timeout=LIST_TIMEOUT,
                                  creationflags=NO_WINDOW).returncode
    except subprocess.TimeoutExpired:
        raise CheckFailed("%s --list: timed out after %d s" % (exe, LIST_TIMEOUT))
    with open(list_path, "r", encoding="utf-8", errors="replace") as f:
        text = f.read()
    names = [name for name in SUITE_NAME.findall(text) if name]
    suites = sorted(set(names))
    if code != 0 or not suites:
        raise CheckFailed("%s --list: exit code %d, %d suites" % (exe, code, len(suites)))
    if len(names) != len(suites):
        twice = sorted({name for name in names if names.count(name) > 1})
        raise CheckFailed("%s --list: suites listed more than once: %s" % (exe, ", ".join(twice)))
    return suites, len(TEST_NAME.findall(text))


def test_environment(tree, program):
    """The TY_* variables only rewrite fixtures or switch sweeps on; a test run takes none from outside."""
    env = {key: value for key, value in os.environ.items() if not key.upper().startswith("TY_")}
    if program == "chart":
        env["TY_CORE_DIR"] = tree.tycore
    return env


def test_program(args, tree, program, folder, exe_path, timings, reference=None):
    """{"suites": {suite: result}, "flaky": [suite], "listed": tests} of one program in one tree.

    reference is the pristine tree's {suite: result} when this is the overlay tree."""
    exe = os.path.join(getattr(tree, folder), *exe_path.split("/"))
    env = test_environment(tree, program)
    out_folder = os.path.join(tree.results, program)
    os.makedirs(out_folder)

    def run_one(suite, suffix=".txt"):
        return run_suite(exe, env, suite, os.path.join(out_folder, suite + suffix))

    with stage(timings, "%s: %s tests, %d at a time" % (tree.side, program, args.jobs)):
        suites, tests = list_suites(exe, env, out_folder)
        print("    listed: %d suites, %d tests" % (len(suites), tests))
        with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
            first = dict(zip(suites, pool.map(run_one, suites)))
    again = sum(1 for suite, result in first.items() if needs_second_run(suite, result, reference))
    if not again:
        return {"suites": first, "flaky": [], "listed": tests}
    runs_alone = collections.Counter()

    def run_alone(suite):
        runs_alone[suite] += 1
        number = runs_alone[suite]
        return run_one(suite, ".rerun.txt" if number == 1 else ".rerun%d.txt" % number)

    extra_runs = PRISTINE_EXTRA_RUNS if reference is None else 0
    with stage(timings, "%s: %s, %d suites again, one by one" % (tree.side, program, again)):
        final, flaky = settle(first, run_alone, reference, extra_runs)
    return {"suites": final, "flaky": flaky, "listed": tests}


def listing_problems(side, outcome):
    """A program must have run exactly the tests it lists."""
    problems = []
    for program, _folder, _exe in PROGRAMS:
        ran = sum(result["run"] for result in outcome[program]["suites"].values())
        if ran != outcome[program]["listed"]:
            problems.append("%s %s: the suites ran %d tests, the program lists %d" % (
                side, program, ran, outcome[program]["listed"]))
    return problems


def outcome_failed(outcome):
    return bool(listing_problems("", outcome)) or any(
        suite_failed(result) for program in outcome.values() for result in program["suites"].values())


def print_outcome(side, outcome, note=""):
    for program, _folder, _exe in PROGRAMS:
        results = outcome[program]["suites"].values()
        print("%s %s: %d suites, %d tests, %d errors, %d failures, %d ignored%s" % (
            (side, program, len(results)) + tuple(sum(result[key] for result in results) for key in COUNT_KEYS)
            + (note,)))
        for suite in outcome[program]["flaky"]:
            print("flaky: %s %s %s" % (side, program, suite))


def stop_on_pristine_failure(pristine):
    """A pristine suite that fails every run ends the check: the overlay could not pass any more."""
    failed = [(program, suite, result) for program, _folder, _exe in PROGRAMS
              for suite, result in sorted(pristine[program]["suites"].items()) if suite_failed(result)]
    if not failed:
        return
    print_outcome("pristine", pristine)
    lines = ["%s %s: still failing on the pristine tree after %d runs: %s" % (
        program, suite, 2 + PRISTINE_EXTRA_RUNS, describe_result(result)) for program, suite, result in failed]
    lines.append("The tree WITHOUT the copy failed, so the copy did not cause this, and nothing could be "
                 "certified. The overlay tree was not built.")
    raise PristineFailed("\n".join(lines), len(failed))


def flaky_on_overlay_only(pristine, overlay):
    return sum(len(set(overlay[program]["flaky"]) - set(pristine[program]["flaky"]))
               for program, _folder, _exe in PROGRAMS)


def compare_suites(program, pristine, overlay):
    """What differs between two {suite: result} of one program, and every suite that did not pass."""
    problems = []
    for suite in sorted(set(pristine) | set(overlay)):
        label = "%s %s" % (program, suite)
        if suite not in overlay:
            problems.append("%s: only in the pristine tree" % label)
        elif suite not in pristine:
            problems.append("%s: only in the overlay tree" % label)
        elif suite_counts(pristine[suite]) != suite_counts(overlay[suite]):
            problems.append("%s: differs: pristine %s; overlay %s" % (
                label, describe_result(pristine[suite]), describe_result(overlay[suite])))
        for side, results in (("pristine", pristine), ("overlay", overlay)):
            if suite in results and suite_failed(results[suite]):
                problems.append("%s: failed in the %s tree: %s" % (label, side, describe_result(results[suite])))
    return problems


def compare_outcomes(pristine, overlay):
    problems = listing_problems("pristine", pristine) + listing_problems("overlay", overlay)
    for program, _folder, _exe in PROGRAMS:
        problems.extend(compare_suites(program, pristine[program]["suites"], overlay[program]["suites"]))
    return problems


# ---------------------------------------------------------------------------------------------
# The transcript
# ---------------------------------------------------------------------------------------------

def run_transcript(args, tree, timings):
    """Builds the transcript program from its snapshot against a tree that is built; returns its lines."""
    folder = os.path.join(tree.root, TRANSCRIPT_FOLDER)
    step = "lazbuild -B %s/%s.lpi" % (TRANSCRIPT_FOLDER, TRANSCRIPT_PROGRAM)
    log_path = os.path.join(tree.logs, "transcript.log")
    with stage(timings, "%s: core transcript" % tree.side):
        os.makedirs(folder)
        for name in TRANSCRIPT_SOURCES:
            shutil.copyfile(os.path.join(args.transcript_snapshot, name), os.path.join(folder, name))
        # only the overlay tree has the copy's own unit, so only there does the program print its sections
        define = ["--opt=-d" + TRANSCRIPT_COPY_DEFINE] if tree.side == "overlay" else []
        code = lazbuild(args, tree, ["-B"] + define + [os.path.join(folder, TRANSCRIPT_PROGRAM + ".lpi")], log_path)
        if code != 0:
            raise build_failure(tree, step, code, log_path)
        check_built_against_tree(tree, step, log_path)
        exe = os.path.join(folder, TRANSCRIPT_PROGRAM + ".exe")
        fixtures = os.path.join(args.transcript_snapshot, TRANSCRIPT_FIXTURES)
        try:
            done = subprocess.run([exe, fixtures], cwd=folder, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                  stderr=subprocess.STDOUT, timeout=TRANSCRIPT_TIMEOUT, creationflags=NO_WINDOW)
        except subprocess.TimeoutExpired:
            raise CheckFailed("%s: timed out after %d s" % (exe, TRANSCRIPT_TIMEOUT))
    lines = done.stdout.decode("latin-1").replace("\r\n", "\n").split("\n")
    if lines[-1] == "":
        lines.pop()
    if done.returncode != 0 or not lines or lines[-1] != TRANSCRIPT_END:
        raise CheckFailed("%s: exit code %d, last lines: %s" % (exe, done.returncode, " | ".join(lines[-5:])))
    return lines


def transcript_differences(lines, expected, source):
    """(how many of the overlay's lines differ from expected, what to print about the first of them).

    source says where expected comes from, with its verb: "core.txt has" or "the pristine tree gave"."""
    differing = [number for number, (got, want) in enumerate(zip(lines, expected), 1) if got != want]
    count = len(differing) + abs(len(lines) - len(expected))
    notes = ["core transcript line %d: %s [%s], the overlay tree gave [%s]" % (
        number, source, expected[number - 1][:200], lines[number - 1][:200])
        for number in differing[:MAX_TRANSCRIPT_DIFFS]]
    if len(lines) != len(expected):
        notes.append("core transcript: the overlay tree gave %d lines, %s %d" % (len(lines), source, len(expected)))
    return count, notes


def copy_sections(lines):
    """(lines without the sections only the copy gives, {section: how many cases of it there were})."""
    kept = []
    found = collections.Counter()
    skipping = False
    for line in lines:
        if line.startswith("== "):
            section = line[3:].rsplit(" ", 1)[0]
            skipping = section in TRANSCRIPT_COPY_SECTIONS
            if skipping:
                found[section] += 1
        elif line == TRANSCRIPT_END:
            skipping = False
        if not skipping:
            kept.append(line)
    return kept, found


def compare_transcripts(args, transcript, pristine_transcript, cached):
    """The problems of the overlay's transcript: every line that differs from the pristine tree's (but for the
    sections only the copy gives, which must be there on the overlay tree and not on the pristine one), and
    without --write every line that differs from core.txt. Prints both counts."""
    shared, found = copy_sections(transcript)
    _shared, pristine_found = copy_sections(pristine_transcript)
    differing, problems = transcript_differences(shared, pristine_transcript, "the pristine tree gave")
    print("core transcript: %d lines, %d of them in the copy's own sections (%s), %d of the others differ from the "
          "pristine tree's (%d lines%s)" % (
              len(transcript), len(transcript) - len(shared), ", ".join("%s %d" % (section, found[section])
                                                                      for section in TRANSCRIPT_COPY_SECTIONS),
              differing, len(pristine_transcript), ", cached" if cached else ""))
    problems.extend("core transcript: the overlay tree gave no section %s (is %s defined there?)" % (
        section, TRANSCRIPT_COPY_DEFINE) for section in TRANSCRIPT_COPY_SECTIONS if not found[section])
    problems.extend("core transcript: the pristine tree gave a section %s, which only the copy can give" % section
                    for section in TRANSCRIPT_COPY_SECTIONS if pristine_found[section])
    expected = list_lines(TRANSCRIPT_EXPECTED)
    if expected is None:
        differing, notes = 1, ["delphi/tests/expected/core.txt: missing (write it with run --write)"]
    else:
        differing, notes = transcript_differences(transcript, expected, "core.txt has")
    print("core transcript: %d lines, %d differ from delphi/tests/expected/core.txt" % (len(transcript), differing))
    if not args.write:
        problems.extend(notes)
    elif not problems:
        for note in notes:
            print("(--write replaces this) " + note)
    return problems


# ---------------------------------------------------------------------------------------------
# The pristine results' cache
# ---------------------------------------------------------------------------------------------

def cache_digest(commit="HEAD"):
    """Changes exactly when something in CHART_TEST_INPUTS changes."""
    ids = git(ROOT, "rev-parse", *("%s:%s" % (commit, path) for path in CHART_TEST_INPUTS))
    return hashlib.sha256(b" ".join(ids.split())).hexdigest()[:16]


def cache_path(work, baseline):
    return os.path.join(work, "cache", "%s-%s.json" % (baseline, cache_digest()))


def check_cached_outcome(outcome):
    """Raises ValueError, KeyError or TypeError unless outcome is complete and passed."""
    for program, _folder, _exe in PROGRAMS:
        entry = outcome[program]
        if not isinstance(entry["suites"], dict) or not entry["suites"]:
            raise ValueError("%s: no suites" % program)
        if not isinstance(entry["flaky"], list) or not all(isinstance(suite, str) for suite in entry["flaky"]):
            raise ValueError("%s: flaky is not a list of names" % program)
        if type(entry["listed"]) is not int:
            raise ValueError("%s: listed is not a number" % program)
        for suite, result in entry["suites"].items():
            if any(type(result[key]) is not int or result[key] < 0 for key in COUNT_KEYS):
                raise ValueError("%s %s: bad counts" % (program, suite))
    if outcome_failed(outcome):
        raise ValueError("the results did not pass")


def transcript_snapshot_digest(folder):
    """Changes exactly when a file the transcript is built from or reads changes: its name or its bytes."""
    digest = hashlib.sha256()
    for rel, path in sorted(transcript_inputs(folder).items()):
        with open(path, "rb") as f:
            data = f.read()
        name = rel.encode("utf-8")
        digest.update(b"%d:%s %d:" % (len(name), name, len(data)))
        digest.update(data)
    return digest.hexdigest()[:16]


def check_cached_transcript(entry, snapshot_digest):
    """Raises ValueError, KeyError or TypeError unless entry holds a whole pristine transcript built from
    the snapshot whose digest is snapshot_digest."""
    if "transcript" not in entry or "transcript_snapshot" not in entry:
        raise ValueError("it holds no pristine transcript")
    if entry["transcript_snapshot"] != snapshot_digest:
        raise ValueError("its transcript was built from another snapshot of delphi/tests (%s, now %s)"
                         % (entry["transcript_snapshot"], snapshot_digest))
    lines = entry["transcript"]
    if not isinstance(lines, list) or not all(isinstance(line, str) for line in lines):
        raise ValueError("the transcript is not a list of lines")
    if not lines or lines[-1] != TRANSCRIPT_END:
        raise ValueError("the transcript does not end with %s" % TRANSCRIPT_END)


def load_cache(path, snapshot_digest):
    """(the cached pristine outcome, the pristine transcript), or None, saying why, when there is none to use."""
    if not os.path.isfile(path):
        print("no cached pristine results at %s" % path)
        return None
    try:
        with open(path, "r", encoding="utf-8") as f:
            entry = json.load(f)
        outcome = entry["outcome"]
        check_cached_outcome(outcome)
        check_cached_transcript(entry, snapshot_digest)
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as error:
        print("no usable cached pristine results in %s: %s: %s" % (path, type(error).__name__, error))
        return None
    return outcome, entry["transcript"]


def save_cache(path, head, outcome, transcript, snapshot_digest):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    partial = path + ".partial"
    with open(partial, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"chart_commit": head, "outcome": outcome, "transcript": transcript,
                   "transcript_snapshot": snapshot_digest}, f, indent=0, sort_keys=True)
    os.replace(partial, path)


# ---------------------------------------------------------------------------------------------
# The commands
# ---------------------------------------------------------------------------------------------

def run_tree(args, side, baseline, head, timings, reference=None):
    """Exports, overlays (on the overlay side only), configures, builds and tests one tree.

    reference is the pristine outcome when this is the overlay tree."""
    tree = Tree(args.work, side)
    with stage(timings, "%s: export" % side):
        remove_work_child(args.work, tree.root)
        export_commit(args.ty_repo, baseline, tree.tycore)
        export_commit(ROOT, head, tree.chart)
    if side == "overlay":
        with stage(timings, "overlay: copy delphi/core over the export"):
            for line in overlay_copy(args.snapshot, tree.tycore):
                print("    " + line)
            print("    " + widen_engine_test(args.snapshot, tree.tycore))
    with stage(timings, "%s: private Lazarus config" % side):
        write_private_config(args, tree)
    build_tree(args, tree, timings)
    return {program: test_program(args, tree, program, folder, exe, timings,
                                  reference[program]["suites"] if reference else None)
            for program, folder, exe in PROGRAMS}


def prepare_run(args):
    """Checks the tools and the folders and fills in the defaults."""
    args.ty_repo = resolve_ty_repo(args.ty_repo)
    args.work = os.path.abspath(args.work or os.path.join(tempfile.gettempdir(), "tyadvancechart-core-check"))
    print("TyControls repository: %s" % args.ty_repo)
    print("work folder: %s" % args.work)
    args.snapshot = os.path.join(args.work, SNAPSHOT_FOLDER)
    args.transcript_snapshot = os.path.join(args.work, TRANSCRIPT_SNAPSHOT_FOLDER)
    check_work_folder(args.work, args.ty_repo, args.core)
    if args.jobs < 1:
        raise CheckFailed("--jobs must be at least 1")
    local = os.environ.get("LOCALAPPDATA")
    if not local:
        raise CheckFailed("LOCALAPPDATA is not set: the Lazarus configuration to start from is not found")
    args.environment_options = os.path.join(local, "lazarus", "environmentoptions.xml")
    if args.bgrabitmap is None:
        args.bgrabitmap = os.path.join(local, "lazarus", "onlinepackagemanager", "packages", "BGRABitmap",
                                       "bgrabitmap", "bgrabitmappack.lpk")
    args.bgrabitmap = os.path.abspath(args.bgrabitmap)
    for path in (args.lazbuild, args.environment_options, args.bgrabitmap):
        if not os.path.isfile(path):
            raise CheckFailed("not found: %s" % path)
    prepare_work_folder(args.work)


def run_check(args, timings):
    """Steps 1 to 7 of run, on a snapshot of the copy.

    Returns (the problems, how many suites were flaky on the overlay tree only, the transcript's lines)."""
    snapshot_copy(args)
    baseline = read_baseline(args.snapshot)
    # the carve's errors (hashes, closure...) stop run here, before the pristine tree is built
    _carved, done, _texts = baseline_carve(args.snapshot, baseline_files(args.ty_repo, baseline))
    print("%s: the baseline's %s carves (%d steps)" % (MOVES_FILE, PAINTER_FILE, len(done)))
    head = git(ROOT, "rev-parse", "HEAD").decode("ascii").strip()
    cache = cache_path(args.work, baseline)
    snapshot_digest = transcript_snapshot_digest(args.transcript_snapshot)
    cached = None if args.no_cache else load_cache(cache, snapshot_digest)
    if cached is not None:
        print("pristine results and transcript from %s" % cache)
        pristine, pristine_transcript = cached
    else:
        pristine = run_tree(args, "pristine", baseline, head, timings)
        stop_on_pristine_failure(pristine)
        pristine_transcript = run_transcript(args, Tree(args.work, "pristine"), timings)
        if not outcome_failed(pristine):
            save_cache(cache, head, pristine, pristine_transcript, snapshot_digest)
    overlay = run_tree(args, "overlay", baseline, head, timings, pristine)
    transcript = run_transcript(args, Tree(args.work, "overlay"), timings)
    print_outcome("pristine", pristine, " (cached)" if cached is not None else "")
    print_outcome("overlay", overlay)
    problems = compare_outcomes(pristine, overlay)
    if problems:
        print("the output of every suite is under %s" % os.path.join(args.work, "<tree>", "results"))
    problems.extend(compare_transcripts(args, transcript, pristine_transcript, cached is not None))
    problems.extend("%s: changed during the run, so it is not what was built and tested" % rel
                    for rel in changed_since_snapshot(args.core, args.snapshot))
    problems.extend("delphi/tests/%s: changed during the run, so it is not what was built and run" % rel
                    for rel in changed_files(transcript_inputs(TESTS_DIR), transcript_inputs(args.transcript_snapshot)))
    for problem in problems:
        print(problem)
    print(diff_total(copy_changes(args.snapshot, args.ty_repo)))
    return problems, flaky_on_overlay_only(pristine, overlay), transcript


def command_verify(args):
    core = args.core
    sites = conditional_sites(core)
    print_sites(sites)
    print("Lazarus projects checked: %s" % ", ".join(lazarus_projects()))
    moves_problems = check_moves(core)
    moves, _problems = read_moves(core)
    if moves is not None:
        print("%s: %d entries, units/%s.pas checked against them; their hashes are not checked here, as they are of "
              "TyControls' text at the baseline (diff, carve and run check them)" % (
                  MOVES_FILE, len(moves.entries), moves.unit))
    problems = (check_baseline(core) + check_units(core) + check_unit_settings(core) + check_line_lengths(core)
                + check_checksums(core) + check_conditionals(core, sites) + moves_problems + check_projects())
    for problem in problems:
        print(problem)
    print("CORE COPY FAILED" if problems else "CORE COPY OK")
    return 1 if problems else 0


def command_diff(args):
    try:
        ty_repo = resolve_ty_repo(args.ty_repo)
        old_files = baseline_files(ty_repo, read_baseline(args.core))
        changes = copy_changes(args.core, ty_repo, old_files)
        _carved, done, texts = baseline_carve(args.core, old_files)
        moves = load_moves(args.core)
        pairs = compare_moves(texts, args.core, moves)
    except CheckFailed as failure:
        print(failure)
        print("CORE DIFF FAILED")
        return 1
    for change in changes:
        print("%s: +%d -%d%s" % ((change.path,) + change_counts(change) + (" (new)" if change.is_new else "",)))
    print(diff_total(changes))
    for line in done:
        print(line)
    print_move_differences(pairs, moves)
    if args.patch:
        with open(args.patch, "wb") as f:
            f.write("".join(patch_text(change) for change in changes).encode("latin-1"))
        print("wrote %s" % args.patch)
    return 0


def command_carve(args):
    """carve: the overlay tree run builds, without building it."""
    try:
        out = os.path.abspath(args.out)
        if os.path.exists(out) and (not os.path.isdir(out) or os.listdir(out)):
            raise CheckFailed("%s: exists and is not an empty folder" % out)
        for name, folder in (("this repository", ROOT), ("the copy", args.core)):
            if is_inside(out, folder) or is_inside(folder, out):
                raise CheckFailed("%s: inside %s or holding it (%s)" % (out, name, folder))
        if args.ty_src:
            source = os.path.abspath(args.ty_src)
            if not os.path.isfile(os.path.join(source, TY_PACKAGE)):
                raise CheckFailed("%s: no %s, so it is not a TyControls tree" % (source, TY_PACKAGE))
            if os.path.exists(out):
                os.rmdir(out)
            shutil.copytree(source, out)
            print("copied %s to %s; it is taken to be TyControls at %s (only the hashes of %s check that)" % (
                source, out, read_baseline(args.core), MOVES_FILE))
        else:
            ty_repo = resolve_ty_repo(args.ty_repo)
            baseline = read_baseline(args.core)
            if os.path.exists(out):
                os.rmdir(out)
            export_commit(ty_repo, baseline, out)
            print("exported TyControls %s from %s to %s" % (baseline, ty_repo, out))
        problems = check_units(args.core) + check_unit_settings(args.core) + check_moves(args.core)
        if problems:
            raise CheckFailed("\n".join(problems))
        for line in overlay_copy(args.core, out):
            print(line)
        print(widen_engine_test(args.core, out))
    except (CheckFailed, OSError, tarfile.TarError) as failure:
        print(failure)
        print("CORE CARVE FAILED")
        return 1
    print("CORE CARVE OK")
    return 0


def command_run(args):
    timings = []
    start = time.monotonic()
    flaky_only = 0
    failed_verdict = "CORE CHECK FAILED"
    try:
        prepare_run(args)
        with work_lock(args.work):
            problems, flaky_only, transcript = run_check(args, timings)
            if args.write and not problems:
                count = write_list_files(args.snapshot, args.core, transcript)
                print("wrote CHECKSUMS and CONDITIONALS (%d conditional directives) and "
                      "delphi/tests/expected/core.txt (%d lines)" % (count, len(transcript)))
    except PristineFailed as failure:
        print(failure)
        problems = [str(failure)]
        failed_verdict = "CORE CHECK FAILED (pristine tree only: %d suites, run again)" % failure.suites
    except (CheckFailed, OSError, tarfile.TarError, ElementTree.ParseError) as failure:
        print(failure)
        problems = [str(failure)]
    if args.write and problems:
        print("--write: nothing written, the check did not pass")
    print("stages:")
    for label, seconds in timings:
        print("%7.0f s  %s" % (seconds, label))
    print("%7.0f s  in all" % (time.monotonic() - start))
    if problems:
        print(failed_verdict)
    elif flaky_only:
        print("CORE CHECK OK (%d flaky on overlay only)" % flaky_only)
    else:
        print("CORE CHECK OK")
    return 1 if problems else 0


def main():
    sys.stdout.reconfigure(errors="backslashreplace", line_buffering=True)
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--core", default=DEFAULT_CORE, type=os.path.abspath,
                        help="the copy to work on (default: delphi/core)")
    ty_repo = argparse.ArgumentParser(add_help=False)
    ty_repo.add_argument("--ty-repo", help="the TyControls repository (default: the one next to this repository)")
    parser = argparse.ArgumentParser(description="Checks the copy of the TyControls core units under delphi/core.")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("verify", parents=[common], help="check the copy; needs no compiler").set_defaults(
        handler=command_verify)
    diff = commands.add_parser("diff", parents=[common, ty_repo], help="compare the copy with the baseline")
    diff.add_argument("--patch", help="write the differences to this file as a unified diff")
    diff.set_defaults(handler=command_diff)
    carve = commands.add_parser("carve", parents=[common, ty_repo],
                                help="write the overlay tree run builds (the copy over TyControls, the painter "
                                     "carved) into a new folder, without building it")
    carve.add_argument("--out", required=True, help="a new or empty folder for the tree")
    carve.add_argument("--ty-src", help="a TyControls tree at the baseline to start from (default: export the "
                                        "baseline from --ty-repo)")
    carve.set_defaults(handler=command_carve)
    run = commands.add_parser("run", parents=[common, ty_repo],
                              help="overlay the copy on the baseline, build, test, compare with the pristine tree")
    run.add_argument("--work", help="the folder for the trees and the cache (default: in the temporary directory)")
    run.add_argument("--lazbuild", default=DEFAULT_LAZBUILD, help="default: %(default)s")
    run.add_argument("--bgrabitmap", help="bgrabitmappack.lpk (default: the online package manager's)")
    run.add_argument("--jobs", type=int, default=DEFAULT_JOBS, help="test processes at a time (default: %(default)s)")
    run.add_argument("--no-cache", action="store_true", help="run the pristine tree even if its results are cached")
    run.add_argument("--write", action="store_true",
                     help="after CORE CHECK OK rewrite CHECKSUMS, CONDITIONALS and delphi/tests/expected/core.txt")
    run.set_defaults(handler=command_run)
    args = parser.parse_args()
    return args.handler(args)


if __name__ == "__main__":
    sys.exit(main())
