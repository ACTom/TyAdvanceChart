#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""Checks the copy of the TyControls core units under delphi/core.

    python scripts/core-copy-check.py verify [--core DIR]
    python scripts/core-copy-check.py write-checksums [--core DIR]

delphi/core holds:

    BASELINE      one line: the TyControls commit the units were copied from (40 hex digits)
    CHECKSUMS     one line per copied file, sorted by path: <16 lowercase hex digits> <path>
                  (the path relative to delphi/core, written with /)
    CONDITIONALS  one line: how many conditional directives the copied files may hold
    units/        the 20 copied units
    lazarus/      what only the Lazarus side of the copy needs

A checksum is FNV-1a 64 of the file's bytes after every CRLF became LF, so a checkout with either
line ending gives the same value. It covers every file under units/ and lazarus/ except .gitkeep.

verify needs no compiler. It checks the format of BASELINE; that units/ holds exactly the 20 units;
that CHECKSUMS and the files agree one by one, with nothing extra on either side; that the number of
conditional directives equals CONDITIONALS; and that none of the Lazarus packages and projects in
LAZARUS_PROJECTS names delphi/ or delphi\\ in any letter case. It prints every conditional directive
it counts as file:line, then every problem, and ends with CORE COPY OK (exit code 0) or
CORE COPY FAILED (exit code 1).

write-checksums writes CHECKSUMS and CONDITIONALS from the files as they are.

--core DIR works on another copy of delphi/core (an experiment in a scratch folder); the Lazarus
projects checked are always those of this repository.

What counts as a conditional directive: {$IF, {$IFDEF, {$IFNDEF, {$IFOPT and {$ELSEIF, and the same
with (*$, in any letter case ({$ELSE}, {$ENDIF} and {$IFEND} do not count). A directive whose symbols
are all operating-system names (OS_SYMBOLS) does not count either; one with no symbol, or any other
symbol, counts once. Text inside a comment or a string is no directive. FPC nests comments in objfpc
mode and Delphi does not, so a file is read both ways and a directive counts if either reading finds
it: what is a comment to both compilers is not counted, what one compiler would obey is.
"""
import argparse
import os
import re
import sys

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

LAZARUS_PROJECTS = (
    "tyadvancechart.lpk",
    "tyadvancechart_dt.lpk",
    "tests/tyadvchart_tests.lpi",
    "examples/advchart/advchart_example.lpi",
)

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

SOURCE_TOKEN = re.compile(r"'|//|\{|\(\*")
STRING_END = re.compile(r"['\r\n]")
LINE_END = re.compile(r"[\r\n]")
WORD = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")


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


def conditional_sites(core):
    """(path, line, directive) of every conditional directive that counts, in file and line order."""
    sites = []
    for rel in copied_files(core):
        text = normalized(os.path.join(core, rel)).decode("latin-1")
        by_offset = dict(directives(text, True))
        by_offset.update(directives(text, False))
        for offset in sorted(by_offset):
            body = by_offset[offset]
            if is_counted_conditional(body):
                sites.append((rel, text.count("\n", 0, offset) + 1, " ".join(body.split())))
    return sites


def check_baseline(core):
    lines = list_lines(os.path.join(core, "BASELINE"))
    if lines is None:
        return ["BASELINE: missing"]
    if len(lines) != 1 or not re.fullmatch(r"[0-9a-f]{40}", lines[0]):
        return ["BASELINE: must be one line of 40 lowercase hex digits"]
    return []


def check_units(core):
    expected = {"units/tyControls.%s.pas" % name for name in UNITS}
    actual = {rel for rel in copied_files(core) if rel.startswith("units/")}
    return (["%s: missing from units/" % rel for rel in sorted(expected - actual)]
            + ["%s: not one of the %d units" % (rel, len(UNITS)) for rel in sorted(actual - expected)])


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
    actual = copied_files(core)
    for rel in actual:
        if rel not in values:
            problems.append("%s: not listed in CHECKSUMS" % rel)
            continue
        value = checksum(os.path.join(core, rel))
        if value != values[rel]:
            problems.append("%s: checksum is %s, CHECKSUMS says %s" % (rel, value, values[rel]))
    problems.extend("%s: listed in CHECKSUMS, no such file" % rel for rel in sorted(set(values) - set(actual)))
    return problems


def check_conditionals(core, sites):
    lines = list_lines(os.path.join(core, "CONDITIONALS"))
    if lines is None:
        return ["CONDITIONALS: missing"]
    if len(lines) != 1 or not re.fullmatch(r"[0-9]+", lines[0]):
        return ["CONDITIONALS: must be one line holding an integer"]
    if int(lines[0]) != len(sites):
        return ["conditional directives: found %d, CONDITIONALS says %s" % (len(sites), lines[0])]
    return []


def check_projects():
    problems = []
    for rel in LAZARUS_PROJECTS:
        path = os.path.join(ROOT, rel)
        if not os.path.isfile(path):
            problems.append("%s: missing" % rel)
            continue
        for number, line in enumerate(normalized(path).lower().split(b"\n"), 1):
            if b"delphi/" in line or b"delphi\\" in line:
                problems.append("%s:%d: names the delphi folder" % (rel, number))
    return problems


def write_list_files(core):
    """Writes CHECKSUMS and CONDITIONALS from the files as they are; returns the conditional count."""
    lines = ["%s %s\n" % (checksum(os.path.join(core, rel)), rel) for rel in copied_files(core)]
    count = len(conditional_sites(core))
    with open(os.path.join(core, "CHECKSUMS"), "w", encoding="ascii", newline="\n") as f:
        f.writelines(lines)
    with open(os.path.join(core, "CONDITIONALS"), "w", encoding="ascii", newline="\n") as f:
        f.write("%d\n" % count)
    return count


def command_verify(args):
    core = args.core
    sites = conditional_sites(core)
    for rel, line, body in sites:
        print("conditional %s:%d: %s" % (rel, line, body))
    print("conditional directives: %d" % len(sites))
    problems = (check_baseline(core) + check_units(core) + check_checksums(core)
                + check_conditionals(core, sites) + check_projects())
    for problem in problems:
        print(problem)
    print("CORE COPY FAILED" if problems else "CORE COPY OK")
    return 1 if problems else 0


def command_write_checksums(args):
    count = write_list_files(args.core)
    print("wrote CHECKSUMS and CONDITIONALS (%d conditional directives)" % count)
    return 0


def main():
    sys.stdout.reconfigure(errors="backslashreplace")
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--core", default=DEFAULT_CORE, help="the copy to work on (default: delphi/core)")
    parser = argparse.ArgumentParser(description="Checks the copy of the TyControls core units under delphi/core.")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("verify", parents=[common], help="check the copy; needs no compiler").set_defaults(
        run=command_verify)
    commands.add_parser("write-checksums", parents=[common], help="write CHECKSUMS and CONDITIONALS").set_defaults(
        run=command_write_checksums)
    args = parser.parse_args()
    return args.run(args)


if __name__ == "__main__":
    sys.exit(main())
