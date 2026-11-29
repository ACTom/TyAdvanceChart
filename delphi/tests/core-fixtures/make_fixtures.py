#!/usr/bin/env python
"""Writes the files the core transcript (delphi/tests/tyadvchart_core.dpr) reads:

    python -B delphi/tests/core-fixtures/make_fixtures.py

files/    single theme files: line ends, byte order marks, invalid UTF-8, @import
bundles/  theme folders (theme.json, entry stylesheet, a text file in a subfolder)
zips/     theme archives, whole and damaged

The result is committed, byte for byte (.gitattributes here switches line-end conversion off). Running this
again gives the same bytes with zlib 1.3.1 behind Python (checked with Python 3.13.13 for Windows, which has
it: every committed file came out the same). The deflated entries are what the zlib behind Python makes of level 9, so another version or
build of zlib may give other bytes there; nothing else depends on it. The archives are put together here
field by field, because many of them are wrong on purpose. Nothing outside this folder is touched. The source is ASCII: every non-ASCII
character is written as an escape.
"""
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))

BOM_UTF8 = b"\xef\xbb\xbf"
BOM_LE = b"\xff\xfe"
BOM_BE = b"\xfe\xff"

ZH_FONT = "\u5fae\u8f6f\u96c5\u9ed1"
ZH_LABEL = "\u4e2d\u6587\u6807\u7b7e\U0001f600"
ZH_NAME = "\u6d4b\u8bd5\u4e3b\u9898"
ZH_AUTHOR = "\u4f5c\u8005\u7532"
ZH_BASE = "\u57fa\u7840"
ZH_DIR = "\u5b50\u76ee\u5f55"
ZH_FILE = "\u8d44\u6e90"

THEME = [
    "/* \u4e3b\u9898\u6587\u4ef6 */",
    ":root {",
    "  --accent: #336699;",
    "  --gap: 6px;",
    "  --ratio: 0.25;",
    '  --label: "%s";' % ZH_LABEL,
    "}",
    "TyButton {",
    "  background: var(--accent);",
    "  color: #ffffff;",
    "  padding: var(--gap);",
    '  font-family: "%s";' % ZH_FONT,
    "  font-size: 13px;",
    "  opacity: 0.5;",
    "}",
]
NOTES = ["\u7b2c\u4e00\u884c", "second line", "\u7b2c\u4e09\u884c"]


def text(lines, end="\n", last=True):
    """The lines joined by END, with one more END after the last when LAST."""
    return (end.join(lines) + (end if last else "")).encode("utf-8")


def manifest(entry="main.tycss", name=ZH_NAME):
    return ('{"name": "%s", "author": "%s", "version": "1.2", "extends": "%s", "entry": "%s", "dualMode": true}'
            % (name, ZH_AUTHOR, ZH_BASE, entry)).encode("utf-8")


def write(rel, data):
    path = os.path.join(HERE, *rel.split("/"))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


# ------------------------------------------------------------------------------------------------
# files/
# ------------------------------------------------------------------------------------------------

def mixed_ends(lines):
    """The lines with LF, CRLF, CR and LF CR in turn."""
    ends = ("\n", "\r\n", "\r", "\n\r")
    return "".join(line + ends[i % len(ends)] for i, line in enumerate(lines)).encode("utf-8")


def make_files():
    plain = text(THEME)
    write("files/lf.tycss", plain)
    write("files/crlf.tycss", text(THEME, "\r\n"))
    write("files/cr.tycss", text(THEME, "\r"))
    write("files/mixed.tycss", mixed_ends(THEME))
    write("files/no-final-newline.tycss", text(THEME, last=False))
    write("files/final-cr.tycss", text(THEME, last=False) + b"\r")
    write("files/blank-lines.tycss", b"\n\n" + text(THEME, "\n\n") + b"\n\n")
    write("files/empty.tycss", b"")
    write("files/only-newline.tycss", b"\n")
    write("files/bom.tycss", BOM_UTF8 + plain)
    write("files/bom-crlf.tycss", BOM_UTF8 + text(THEME, "\r\n"))
    write("files/bom-only.tycss", BOM_UTF8)
    write("files/bom-twice.tycss", BOM_UTF8 + BOM_UTF8 + plain)
    utf16 = "\r\n".join(THEME) + "\r\n"
    write("files/utf16le.tycss", BOM_LE + utf16.encode("utf-16-le"))
    write("files/utf16be.tycss", BOM_BE + utf16.encode("utf-16-be"))
    write("files/utf16le-only-bom.tycss", BOM_LE)
    write("files/utf16le-odd.tycss", BOM_LE + utf16.encode("utf-16-le") + b"\x41")
    write("files/nul-byte.tycss", b"/* a\x00b */\n" + plain)
    write("files/invalid-utf8.tycss",
          b':root { --bad: "a\xffb\xe5\x9bc\xc0\xafd"; --accent: #336699; }\n'
          b'TyButton { font-family: "x\xfey"; color: #010203; }\n/* \xf5 */\n')
    write("files/unquoted-font.tycss",
          (":root { --raw: %s bold; }\nTyButton { font-family: %s; color: #010203; }\n"
           % (ZH_FONT, ZH_FONT)).encode("utf-8"))
    write("files/non-ascii-selector.tycss", ("%s { color: #010203; }\n" % ZH_FONT).encode("utf-8"))
    write("files/import-plain.tycss", b'@import "lf.tycss";\nTyButton { color: #010203; }\n')
    write("files/import-bom.tycss", b'@import "bom.tycss";\nTyButton { color: #010203; }\n')
    write("files/import-cr.tycss", b'@import "cr.tycss";\rTyButton { color: #010203; }\r')
    write("files/import-utf16.tycss", b'@import "utf16le.tycss";\n')
    write("files/import-empty.tycss", b'@import "empty.tycss";\nTyButton { color: #010203; }\n')
    write("files/import-sub.tycss", b'@import "sub/inner.tycss";\n')
    write("files/sub/inner.tycss", b'@import "../lf.tycss";\r\nTyButton { font-size: 20px; }\r\n')
    write("files/import-missing.tycss", b'@import "no-such-file.tycss";\n')
    write("files/import-cycle-a.tycss", b'@import "import-cycle-b.tycss";\n')
    write("files/import-cycle-b.tycss", b'@import "import-cycle-a.tycss";\n')
    write("files/import-invalid.tycss", b'@import "invalid-utf8.tycss";\n')
    write("files/import-unquoted.tycss", b'@import "unquoted-font.tycss";\n')


# ------------------------------------------------------------------------------------------------
# bundles/
# ------------------------------------------------------------------------------------------------

def make_bundles():
    css = text(THEME, "\r\n")
    notes = text(NOTES, "\r\n", last=False)
    write("bundles/zh/theme.json", manifest())
    write("bundles/zh/main.tycss", css)
    write("bundles/zh/sub/notes.txt", notes)

    write("bundles/bom/theme.json", BOM_UTF8 + manifest())
    write("bundles/bom/main.tycss", BOM_UTF8 + text(THEME))
    write("bundles/bom/sub/notes.txt", BOM_UTF8 + notes)

    write("bundles/utf16/theme.json", BOM_LE + manifest().decode("utf-8").encode("utf-16-le"))
    write("bundles/utf16/main.tycss", BOM_BE + "\n".join(THEME).encode("utf-16-be"))

    write("bundles/lines/theme.json", manifest().replace(b", ", b",\r"))
    write("bundles/lines/main.tycss", mixed_ends(THEME))
    write("bundles/lines/sub/notes.txt", text(NOTES, "\r"))

    write("bundles/no-manifest/theme.tycss", text(THEME))
    write("bundles/bad-json/theme.json", b'{ "name": ')
    write("bundles/bad-json/theme.tycss", text(THEME))
    write("bundles/empty-json/theme.json", b"")
    write("bundles/empty-json/theme.tycss", text(THEME))
    write("bundles/array-json/theme.json", b"[1, 2]")
    write("bundles/array-json/theme.tycss", text(THEME))
    write("bundles/missing-entry/theme.json", manifest("nope.tycss"))
    write("bundles/invalid-json/theme.json", manifest(name="a\u00e9b").replace("\u00e9".encode("utf-8"), b"\xff"))
    write("bundles/invalid-json/main.tycss", css)


# ------------------------------------------------------------------------------------------------
# zips/
# ------------------------------------------------------------------------------------------------

STORED = 0
DEFLATED = 8
FLAG_UTF8 = 0x800
OS_FAT = 0
OS_UNIX = 3
DOS_TIME = 0x6000
DOS_DATE = 0x5A21


class Entry:
    def __init__(self, name, data=b"", method=DEFLATED, flags=None, os_id=OS_FAT, attrs=0):
        self.name = name.encode("utf-8") if isinstance(name, str) else name
        self.data = data
        self.method = method
        self.flags = flags
        if flags is None:
            self.flags = FLAG_UTF8 if any(b >= 0x80 for b in self.name) else 0
        self.os_id = os_id
        self.attrs = attrs
        self.packed = data
        if method == DEFLATED:
            packer = zlib.compressobj(9, zlib.DEFLATED, -15)
            self.packed = packer.compress(data) + packer.flush()
        self.crc = zlib.crc32(data) & 0xFFFFFFFF


LOCAL = struct.Struct("<IHHHHHIIIHH")
CENTRAL = struct.Struct("<IHHHHHHIIIHHHHHII")
END = struct.Struct("<IHHHHIIH")
SIG_LOCAL = 0x04034B50
SIG_CENTRAL = 0x02014B50
SIG_END = 0x06054B50
SIG_END64 = 0x06064B50
SIG_LOCATOR = 0x07064B50


def local_header(e):
    return LOCAL.pack(SIG_LOCAL, 20, e.flags, e.method, DOS_TIME, DOS_DATE, e.crc, len(e.packed), len(e.data),
                      len(e.name), 0) + e.name


def central_header(e, offset):
    return CENTRAL.pack(SIG_CENTRAL, (e.os_id << 8) | 20, 20, e.flags, e.method, DOS_TIME, DOS_DATE, e.crc,
                        len(e.packed), len(e.data), len(e.name), 0, 0, 0, 0, e.attrs, offset) + e.name


class Archive:
    """The bytes of an archive, and where each entry's parts are."""

    def __init__(self, entries, comment=b""):
        out = bytearray()
        self.local = []
        self.data = []
        for e in entries:
            self.local.append(len(out))
            out += local_header(e)
            self.data.append(len(out))
            out += e.packed
        self.central = []
        start = len(out)
        for e, offset in zip(entries, self.local):
            self.central.append(len(out))
            out += central_header(e, offset)
        size = len(out) - start
        self.end = len(out)
        out += END.pack(SIG_END, 0, 0, len(entries), len(entries), size, start, len(comment)) + comment
        self.bytes = out

    def patched(self, offset, data):
        out = bytearray(self.bytes)
        out[offset:offset + len(data)] = data
        return bytes(out)


LOCAL_FLAGS = 6
LOCAL_METHOD = 8
LOCAL_CRC = 14
LOCAL_STORED_SIZE = 18
LOCAL_NAME_LEN = 26
CENTRAL_FLAGS = 8
CENTRAL_METHOD = 10
CENTRAL_CRC = 16
CENTRAL_OFFSET = 42
END_THIS_DISK = 8


def zip64_archive(name, data, local_stored_size=None):
    """One stored entry whose sizes and offset are in zip64 records (28 bytes of extra field each).
    LOCAL_STORED_SIZE puts another compressed size into the local record."""
    crc = zlib.crc32(data) & 0xFFFFFFFF
    raw = name.encode("ascii")
    extra_head = struct.pack("<HH", 1, 28)
    if local_stored_size is None:
        local_stored_size = len(data)
    local_extra = extra_head + struct.pack("<QQQI", len(data), local_stored_size, 0, 0)
    out = bytearray()
    out += LOCAL.pack(SIG_LOCAL, 45, 0, STORED, DOS_TIME, DOS_DATE, crc, 0xFFFFFFFF, 0xFFFFFFFF, len(raw),
                      len(local_extra)) + raw + local_extra
    out += data
    start = len(out)
    central_extra = extra_head + struct.pack("<QQQI", len(data), len(data), 0, 0)
    # A relative offset of 0 in the record would mean "not given": the entry is at 0, which is what the
    # 32-bit field then says too, so that field is left at 0 and only the sizes come from the record.
    out += CENTRAL.pack(SIG_CENTRAL, 45, 45, 0, STORED, DOS_TIME, DOS_DATE, crc, 0xFFFFFFFF, 0xFFFFFFFF, len(raw),
                        len(central_extra), 0, 0, 0, 0, 0) + raw + central_extra
    size = len(out) - start
    end64 = len(out)
    out += struct.pack("<IQHHIIQQQQ", SIG_END64, 44, 45, 45, 0, 0, 1, 1, size, start)
    out += struct.pack("<IIQI", SIG_LOCATOR, 0, end64, 1)
    out += END.pack(SIG_END, 0, 0, 0xFFFF, 0xFFFF, 0xFFFFFFFF, 0xFFFFFFFF, 0)
    return bytes(out)


def normal_entries(method):
    return [Entry("theme.json", manifest(), method),
            Entry("main.tycss", text(THEME, "\r\n"), method),
            Entry("sub/notes.txt", text(NOTES, "\r\n", last=False), method)]


def make_zips():
    css = text(THEME)
    notes = text(NOTES, "\r\n", last=False)

    def put(name, data):
        write("zips/%s.zip" % name, bytes(data))

    put("stored", Archive(normal_entries(STORED)).bytes)
    put("deflated", Archive(normal_entries(DEFLATED)).bytes)
    put("mixed-methods", Archive([Entry("theme.json", manifest(), STORED),
                                  Entry("main.tycss", css, DEFLATED),
                                  Entry("sub/notes.txt", notes, STORED)]).bytes)

    zh_path = "%s/%s.txt" % (ZH_DIR, ZH_FILE)
    zh_entries = [Entry("theme.json", manifest()), Entry("main.tycss", css), Entry(zh_path, notes)]
    put("zh-names", Archive(zh_entries).bytes)
    plain = [Entry("theme.json", manifest()), Entry("main.tycss", css), Entry(zh_path, notes, flags=0)]
    put("zh-names-no-flag", Archive(plain).bytes)

    put("no-manifest", Archive([Entry("theme.tycss", css)]).bytes)
    put("bom", Archive([Entry("theme.json", BOM_UTF8 + manifest()), Entry("theme.tycss", BOM_UTF8 + css),
                        Entry("main.tycss", BOM_UTF8 + css), Entry("sub/notes.txt", BOM_UTF8 + notes)]).bytes)
    put("utf16", Archive([Entry("theme.tycss", BOM_LE + "\n".join(THEME).encode("utf-16-le"))]).bytes)
    put("line-ends", Archive([Entry("theme.tycss", mixed_ends(THEME)),
                              Entry("sub/notes.txt", text(NOTES, "\r"))]).bytes)
    put("invalid-utf8", Archive([Entry("theme.json", manifest("x\xe9.tycss").replace(b"\xc3\xa9", b"\xff")),
                                 Entry("theme.tycss", b'TyButton { font-family: "a\xffb"; }\n')]).bytes)
    put("bad-json", Archive([Entry("theme.json", b"{ nope"), Entry("theme.tycss", css)]).bytes)
    put("zero-length", Archive([Entry("theme.tycss", b"", STORED), Entry("sub/notes.txt", b"", DEFLATED)]).bytes)
    put("comment", Archive(normal_entries(DEFLATED), comment=b"an archive comment").bytes)

    put("directories", Archive([Entry("sub/", method=STORED, attrs=0x10),
                                Entry("sub/notes.txt", notes),
                                Entry("plain-dir/", method=STORED),
                                Entry("unix-dir/", method=STORED, os_id=OS_UNIX, attrs=0o040755 << 16),
                                Entry("theme.tycss", css)]).bytes)
    put("attributes", Archive([Entry("sub/notes.txt", notes, attrs=0x20),
                               Entry("name-says-dir/", b"file data", STORED, attrs=0x20),
                               Entry("attr-says-dir", b"dir data", STORED, attrs=0x10),
                               Entry("unix-file/", b"unix file", STORED, os_id=OS_UNIX, attrs=0o100644 << 16),
                               Entry("unix-link", b"target", STORED, os_id=OS_UNIX, attrs=0o120777 << 16),
                               Entry("fat-link", b"target", STORED, attrs=0x400),
                               Entry("theme.tycss", css)]).bytes)
    put("duplicate", Archive([Entry("sub/notes.txt", b"first"), Entry("sub/notes.txt", b"second"),
                              Entry("SUB/NOTES.TXT", b"third")]).bytes)
    put("case", Archive([Entry("THEME.JSON", manifest("Main.TYCSS")), Entry("Main.TYCSS", css),
                         Entry("Sub/Notes.TXT", notes), Entry("\u00c9.txt", b"e acute")]).bytes)
    put("spaces", Archive([Entry(" a b.txt", b"spaces in the name"), Entry("/sub/notes.txt", notes)]).bytes)
    back = Archive([Entry(b"sub\\notes.txt", notes), Entry(b"theme.tycss", css)])
    put("backslash", back.bytes)
    put("zip64", zip64_archive("theme.tycss", css))

    # not archives, or no entries at all
    put("not-a-zip", b"this is a plain text file, long enough to hold an end record\n")
    put("short", b"PK\x05")
    put("empty-file", b"")
    put("empty-archive", Archive([]).bytes)
    put("empty-archive-comment", Archive([], comment=b"note").bytes)
    put("junk-then-empty-archive", b"x" * 30 + bytes(Archive([]).bytes))
    put("junk-before-archive", b"x" * 30 + bytes(Archive(normal_entries(DEFLATED)).bytes))

    # damaged
    good = Archive(normal_entries(DEFLATED))
    stored = Archive(normal_entries(STORED))
    put("cut-in-directory", good.bytes[:good.central[1] + 10])
    put("cut-in-data", good.bytes[:good.data[1] + 5])
    put("cut-in-end-record", good.bytes[:-4])
    put("bad-central-signature", good.patched(good.central[1], b"XXXX"))
    put("bad-local-signature", good.patched(good.local[0], b"XXXX"))
    put("bad-local-name-length", good.patched(good.local[1] + LOCAL_NAME_LEN, struct.pack("<H", 0xFFF0)))
    put("bad-offset", good.patched(good.central[1] + CENTRAL_OFFSET, struct.pack("<I", 0x00FFFFFF)))
    put("bad-disk-count", good.patched(good.end + END_THIS_DISK, struct.pack("<H", 9)))
    put("bad-crc-local-deflated", good.patched(good.local[1] + LOCAL_CRC, b"\x01\x02\x03\x04"))
    put("bad-crc-central-deflated", good.patched(good.central[1] + CENTRAL_CRC, b"\x01\x02\x03\x04"))
    put("bad-crc-stored", stored.patched(stored.local[1] + LOCAL_CRC, b"\x01\x02\x03\x04"))
    put("bad-data-stored", stored.patched(stored.data[1] + 2, b"\x00"))
    put("bad-block-type", good.patched(good.data[1], b"\x07"))
    middle = good.data[1] + 20
    put("bad-data-deflated", good.patched(middle, bytes(b ^ 0xFF for b in good.bytes[middle:middle + 8])))
    put("bad-method", good.patched(good.local[1] + LOCAL_METHOD, struct.pack("<H", 12)))
    put("bad-method-central", good.patched(good.central[1] + CENTRAL_METHOD, struct.pack("<H", 12)))
    put("flag-encrypted", good.patched(good.local[1] + LOCAL_FLAGS, struct.pack("<H", 1)))
    put("flag-patch", good.patched(good.local[1] + LOCAL_FLAGS, struct.pack("<H", 1 << 5)))

    # a size field that promises far more than the file holds, or (zip64, top bit set) less than nothing
    put("huge-stored-size", stored.patched(stored.local[1] + LOCAL_STORED_SIZE, struct.pack("<I", 0xFFFFFFFF)))
    put("huge-zip64-size", zip64_archive("theme.tycss", css, 8 << 30))
    put("negative-zip64-size", zip64_archive("theme.tycss", css, 0xFFFFFFFFFFFFFFF0))


make_files()
make_bundles()
make_zips()
