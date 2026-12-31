#!/bin/sh
# Writes the licenses of everything in the library. Usage: scripts/collect-notices.sh <directory of the sources> <platform>
set -eu
FROM=$1 PLATFORM=$2
part() {
  printf '\n\n%s\n%s\n%s\n\n' "$(printf '%0100d' 0 | tr 0 =)" "$1" "$(printf '%0100d' 0 | tr 0 =)"
}
cat << 'TEXT'
This program uses libarchive (https://libarchive.org). The same file also contains zlib, bzip2, liblzma, Zstandard and
LZ4, and on Linux parts of Mbed TLS. libarchive has one file more than the original, native/artiarchive.c of
https://github.com/SaAkSin/arti-archive. Nothing else was changed. LZO, which is under the GPL, is not in it.
Their licenses follow.
TEXT
part "libarchive 3.8.12"
cat "$FROM/source/COPYING"
part "libarchive: archive_read_support_filter_compress.c"
sed -n '/^\/\*-*$/,/^ \*\/$/p' "$FROM/source/libarchive/archive_read_support_filter_compress.c" | head -70
part "zlib 1.4"
sed -n '/^Copyright notice:/,/madler@alumni/p' "$FROM/zlib/README"
part "bzip2 1.0.8"
cat "$FROM/bzip2/LICENSE"
part "liblzma (XZ Utils 5.8.5): BSD Zero Clause License"
cat "$FROM/xz/COPYING.0BSD"
part "Zstandard 1.6.0: BSD License"
cat "$FROM/zstd/LICENSE"
part "LZ4 1.12.0"
cat "$FROM/lz4/lib/LICENSE"
if [ "$PLATFORM" = linux64 ]; then
  part "Mbed TLS 3.6.8: used under the Apache License 2.0"
  echo "Copyright The Mbed TLS Contributors"
  echo
  sed -n '/^ *Apache License$/,/^ *END OF TERMS AND CONDITIONS/p' "$FROM/mbedtls/LICENSE"
fi
