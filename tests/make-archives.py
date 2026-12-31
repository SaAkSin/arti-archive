"""Makes those archives of tests/archives that no usual program makes. Usage: make-archives.py <directory>"""
import io
import pathlib
import struct
import sys
import tarfile
import zipfile

out = pathlib.Path(sys.argv[1])
DATE = (2026, 1, 2, 3, 4, 6)


def old_zip(name, entries):
    """A ZIP file with names in the encoding of Windows in Korea, and without the mark for UTF-8"""
    data, directory = b"", b""
    for title, text in entries:
        crc = zipfile.crc32(text)
        # version, flags, method, time, date
        fields = struct.pack("<HHHHHIIIHH", 20, 0, 0, (3 << 11) | (4 << 5) | 3, (46 << 9) | (1 << 5) | 2, crc,
                             len(text), len(text), len(title), 0)
        directory += b"PK\1\2" + struct.pack("<H", 20) + fields + struct.pack("<HHHII", 0, 0, 0, 0, len(data)) + title
        data += b"PK\3\4" + fields + title + text
    end = struct.pack("<HHHHIIH", 0, 0, len(entries), len(entries), len(directory), len(data), 0)
    (out / name).write_bytes(data + directory + b"PK\5\6" + end)


def tar(name, entries):
    with tarfile.open(out / name, "w", format=tarfile.PAX_FORMAT) as archive:
        for title, kind, value in entries:
            info = tarfile.TarInfo(title)
            info.type, info.mtime = kind, 1767323046
            if kind == tarfile.REGTYPE:
                info.size = len(value)
                archive.addfile(info, io.BytesIO(value))
            else:
                info.linkname = value
                archive.addfile(info)


FILE, LINK, HARD, FIFO = tarfile.REGTYPE, tarfile.SYMTYPE, tarfile.LNKTYPE, tarfile.FIFOTYPE
old_zip("cp949.zip", [("한글 폴더/보고서.txt".encode("cp949"), "안녕".encode()), ("뷁.txt".encode("cp949"), b"2")])
# As the Finder writes it: UTF-8 without the mark, and the letters taken apart
old_zip("mac.zip", [("\u1112\u1161\u11ab\u1100\u1173\u11af.txt".encode(), b"mac")])
old_zip("dotdot.zip", [(b"../outside.txt", b"bad")])
old_zip("root.zip", [(b"/etc/inside.txt", b"good")])
tar("links.tar", [("dir/a.txt", FILE, b"first"), ("dir/good", LINK, "a.txt"), ("dir/up", LINK, "../dir/a.txt"),
                  ("dir/hard.txt", HARD, "dir/a.txt"), ("dir/bad", LINK, "../../outside"), ("abs", LINK, "/etc/passwd"),
                  ("dir/hidden", LINK, "good/../../.."), ("pipe", FIFO, "")])
# Writes through a link that it made before
tar("through.tar", [("way", LINK, "/tmp"), ("way/arti-outside.txt", FILE, b"bad")])
