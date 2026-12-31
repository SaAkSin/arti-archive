#!/bin/sh
# Compiles and runs the tests that need only Free Pascal and the library. Set FPC to the compiler.
# The library comes from scripts/build-libarchive.sh, or ARTI_ARCHIVE names its directory. On Windows this needs Git Bash.
set -e
cd "$(dirname "$0")/.."
case "$(uname -sm)" in
  "Darwin arm64") PLATFORM=macos-arm64 ;;
  Darwin*) PLATFORM=macos-x64 ;;
  MINGW* | MSYS*) PLATFORM=win64 ;;
  *) PLATFORM=linux64 ;;
esac
# The unit asks for the same functions that the library shows.
sed -n "s/^    Get(\([a-z0-9_]*\), '\1');/\1/p" src/ArtiArchive.Lib.pas | tr -d '\r' | diff - native/exports.txt

OUT=build/tests/archive
rm -rf "$OUT"
mkdir -p "$OUT/work"
ARTI_ARCHIVE=${ARTI_ARCHIVE:-$PWD/build/libarchive/$PLATFORM}
export ARTI_ARCHIVE
# shellcheck disable=SC2086
"${FPC:-fpc}" $FPCFLAGS -Mdelphi -Sh -vew -gl -gh -Cr -Co -Fusrc "-FU$OUT" "-FE$OUT" tests/ArchiveTests.dpr
HEAPTRC="log=$OUT/heap.log" "$OUT/ArchiveTests" tests/archives "$OUT/work" > "$OUT/log.txt" || {
  grep -v '^ok' "$OUT/log.txt"
  exit 1
}
grep -c '^ok' "$OUT/log.txt"
grep '^0 unfreed memory blocks' "$OUT/heap.log"

# Other programs have to understand what was written.
cd "$OUT/work"
# 7-Zip takes the password in the encoding of the locale.
case $PLATFORM in
  macos-*) export LC_ALL=en_US.UTF-8 ;;
  linux64) export LC_ALL=C.UTF-8 ;;
esac
# seven <file> <password>
seven() {
  7z t "-p$2" "$1" > 7z.log 2>&1 || { cat 7z.log; echo "7-Zip cannot read $1."; exit 1; }
}
if command -v 7z > /dev/null; then
  for FILE in plain.zip stored.zip best.7z; do seven "$FILE" ''; done
  # Other programs and systems have other encodings for a password in Korean. README.md warns about it.
  [ "$PLATFORM" != linux64 ] || seven aes.zip 비밀
  seven aes128.zip secret
  seven old.zip secret
  # The old 7-Zip of Homebrew shows the letters taken apart.
  case $PLATFORM in
    macos-*) ;;
    *) 7z l -sccUTF-8 best.7z > 7z.log; grep -q '한글.txt' 7z.log || { cat 7z.log; echo "The name is wrong."; exit 1; } ;;
  esac
  echo "7-Zip reads the ZIP and 7z files."
else
  echo "Left out: 7-Zip is not here."
fi
PYTHON=$(command -v python3 || command -v python || true)
if [ -n "$PYTHON" ]; then
  # Python takes a name for UTF-8 only when the file says that it is.
  "$PYTHON" -I -c 'import zipfile
names = zipfile.ZipFile("plain.zip").namelist()
assert "source/\ud3f4\ub354/\ud55c\uae00.txt" in names, ascii(names)'
  echo "Python reads the Korean names in the ZIP file."
fi
if [ "$PLATFORM" != win64 ]; then
  for FILE in all.tar all.tar.gz all.tar.bz2 all.tar.xz; do tar tf "$FILE" > /dev/null; done
  echo "tar reads the TAR files."
fi
