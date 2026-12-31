#!/bin/sh
# Builds libarchive for one platform, with the libraries for compression that it needs in the same file:
# build/libarchive/<platform>.tar.gz, next to a directory with the same files.
# Usage: scripts/build-libarchive.sh macos-arm64|macos-x64|linux64|win64
#   macos-*  on a Mac with Xcode's command line tools and cmake
#   linux64  on Linux x86-64 with gcc, make, cmake
#   win64    on Linux with mingw-w64, make, cmake
# It deletes nothing. Delete build/libarchive/<platform> before building that platform again.
# NEVER add LZO, which is under the GPL. The packages that use this could then not be used in closed programs.
set -eu
cd "$(dirname "$0")/.."
ROOT=$PWD
OUT=$ROOT/build/libarchive
PLATFORM=${1:-}
JOBS=$(getconf _NPROCESSORS_ONLN)

case $PLATFORM in
  macos-arm64 | macos-x64 | linux64 | win64) ;;
  *) echo "Usage: $0 macos-arm64|macos-x64|linux64|win64" >&2; exit 2 ;;
esac

sum() {
  if command -v sha256sum > /dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d ' ' -f 1
}

mkdir -p "$OUT"
if [ -e "$OUT/$PLATFORM" ]; then
  echo "$OUT/$PLATFORM is there already. Delete it to build again." >&2
  exit 1
fi
. scripts/sources.sh
get_sources "$OUT"
WORK=$(mktemp -d "$OUT/work-$PLATFORM.XXXXXX")
DEPS=$WORK/deps
mkdir -p "$DEPS/include" "$DEPS/lib" "$WORK/result" "$WORK/objects"

CC=gcc AR=ar SYSTEM=
FLAGS="-O2 -fPIC -DNDEBUG"
case $PLATFORM in
  macos-*)
    ARCH=arm64
    [ "$PLATFORM" = macos-arm64 ] || ARCH=x86_64
    CC=clang SYSTEM=11.0
    FLAGS="$FLAGS -arch $ARCH -mmacosx-version-min=$SYSTEM"
    set -- "-DCMAKE_OSX_ARCHITECTURES=$ARCH" "-DCMAKE_OSX_DEPLOYMENT_TARGET=$SYSTEM"
    ;;
  linux64) set -- ;;
  win64)
    CC=x86_64-w64-mingw32-gcc AR=x86_64-w64-mingw32-ar
    FLAGS="-O2 -DNDEBUG -D_WIN32_WINNT=0x0A00"
    set -- -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_SYSTEM_PROCESSOR=AMD64 -DCMAKE_RC_COMPILER=x86_64-w64-mingw32-windres
    ;;
esac
set -- "$@" "-DCMAKE_C_COMPILER=$CC" -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
  -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DBUILD_SHARED_LIBS=OFF -DCMAKE_INSTALL_LIBDIR=lib

# configure <name> <directory of the sources> <options>: configures, and shows the output only when that fails
configure() {
  NAME=$1 FROM=$2
  shift 2
  cmake -S "$FROM" -B "$WORK/$NAME" -G "Unix Makefiles" "$@" > "$WORK/$NAME.log" 2>&1 ||
    { tail -40 "$WORK/$NAME.log" >&2; exit 1; }
}
# build <name> <target>
build() {
  cmake --build "$WORK/$1" --target "$2" -j "$JOBS" >> "$WORK/$1.log" 2>&1 ||
    { grep -i 'error' "$WORK/$1.log" | head -20 >&2; tail -20 "$WORK/$1.log" >&2; exit 1; }
}
# library <name> <options> -- <files>: compiles C files into lib<name>.a
library() {
  NAME=$1 OPTIONS=
  shift
  while [ "$1" != -- ]; do OPTIONS="$OPTIONS $1"; shift; done
  shift
  mkdir "$WORK/objects/$NAME"
  # shellcheck disable=SC2086
  (cd "$WORK/objects/$NAME" && "$CC" $FLAGS $OPTIONS -c "$@" && "$AR" rcs "$DEPS/lib/lib$NAME.a" ./*.o)
}

echo "$PLATFORM: the libraries for compression..."
library bz2 -D_FILE_OFFSET_BITS=64 -- "$OUT/bzip2/blocksort.c" "$OUT/bzip2/huffman.c" "$OUT/bzip2/crctable.c" \
  "$OUT/bzip2/randtable.c" "$OUT/bzip2/compress.c" "$OUT/bzip2/decompress.c" "$OUT/bzip2/bzlib.c"
library lz4 -DXXH_NAMESPACE=LZ4_ -- "$OUT/lz4/lib/lz4.c" "$OUT/lz4/lib/lz4hc.c" "$OUT/lz4/lib/lz4frame.c" \
  "$OUT/lz4/lib/xxhash.c"
cp "$OUT/bzip2/bzlib.h" "$OUT"/lz4/lib/lz4*.h "$DEPS/include"

configure zlib "$OUT/zlib" "$@" "-DCMAKE_INSTALL_PREFIX=$DEPS" -DZLIB_BUILD_TESTING=OFF -DZLIB_BUILD_SHARED=OFF
build zlib install
configure xz "$OUT/xz" "$@" "-DCMAKE_INSTALL_PREFIX=$DEPS" -DXZ_NLS=OFF -DXZ_DOC=OFF -DXZ_TOOL_XZ=OFF \
  -DXZ_TOOL_XZDEC=OFF -DXZ_TOOL_LZMADEC=OFF -DXZ_TOOL_LZMAINFO=OFF -DXZ_TOOL_SCRIPTS=OFF -DBUILD_TESTING=OFF
build xz install
configure zstd "$OUT/zstd/build/cmake" "$@" "-DCMAKE_INSTALL_PREFIX=$DEPS" -DZSTD_BUILD_PROGRAMS=OFF \
  -DZSTD_BUILD_SHARED=OFF -DZSTD_BUILD_TESTS=OFF -DZSTD_LEGACY_SUPPORT=OFF -DZSTD_MULTITHREAD_SUPPORT=OFF
build zstd install
find_lib() {
  FOUND=$(find "$DEPS/lib" -name "$1" | head -1)
  [ -n "$FOUND" ] || { echo "There is no $1." >&2; exit 1; }
  echo "$FOUND"
}
ZLIB=$(find_lib 'libz*.a') && case $ZLIB in *zstd*) ZLIB=$(find "$DEPS/lib" -name 'libz*.a' ! -name '*zstd*') ;; esac
LZMA=$(find_lib 'liblzma.a') ZSTD=$(find_lib 'libzstd*.a')

# The encryption comes from the system on a Mac and on Windows.
CRYPTO=
if [ "$PLATFORM" = linux64 ]; then
  cp -R "$OUT/mbedtls/include/mbedtls" "$OUT/mbedtls/include/psa" "$DEPS/include"
  # The headers have to find it without an option.
  cp native/mbedtls-config.h "$DEPS/include/mbedtls/mbedtls_config.h"
  FROM=$OUT/mbedtls/library
  library mbedcrypto "-I$DEPS/include" "-I$FROM" -- "$FROM/aes.c" "$FROM/aesni.c" "$FROM/md.c" "$FROM/md5.c" \
    "$FROM/ripemd160.c" "$FROM/sha1.c" "$FROM/sha256.c" "$FROM/sha512.c" "$FROM/pkcs5.c" "$FROM/cipher.c" \
    "$FROM/cipher_wrap.c" "$FROM/platform.c" "$FROM/platform_util.c" "$FROM/constant_time.c" "$FROM/version.c"
  CRYPTO=$DEPS/lib/libmbedcrypto.a
  set -- "$@" -DENABLE_MBEDTLS=ON "-DMBEDTLS_INCLUDE_DIRS=$DEPS/include" "-DMBEDTLS_LIBRARY=$CRYPTO" \
    "-DMBEDX509_LIBRARY=$CRYPTO" "-DMBEDCRYPTO_LIBRARY=$CRYPTO"
fi

echo "$PLATFORM: libarchive..."
# Only what is named here goes in. What cmake finds on this computer does not.
configure libarchive "$OUT/source" "$@" \
  "-DZLIB_LIBRARY=$ZLIB" "-DZLIB_INCLUDE_DIR=$DEPS/include" \
  "-DBZIP2_LIBRARIES=$DEPS/lib/libbz2.a" "-DBZIP2_INCLUDE_DIR=$DEPS/include" \
  "-DLIBLZMA_LIBRARY=$LZMA" "-DLIBLZMA_INCLUDE_DIR=$DEPS/include" \
  "-DZSTD_LIBRARY=$ZSTD" "-DZSTD_INCLUDE_DIR=$DEPS/include" \
  "-DLZ4_LIBRARY=$DEPS/lib/liblz4.a" "-DLZ4_INCLUDE_DIR=$DEPS/include" \
  "-DCMAKE_C_FLAGS=-DLZMA_API_STATIC" -DENABLE_WERROR=OFF \
  -DENABLE_OPENSSL=OFF -DENABLE_NETTLE=OFF -DENABLE_LIBB2=OFF -DENABLE_LZO=OFF -DENABLE_LIBXML2=OFF \
  -DENABLE_BSDXML=OFF -DENABLE_EXPAT=OFF -DENABLE_WIN32_XMLLITE=OFF -DENABLE_PCREPOSIX=OFF \
  -DENABLE_PCRE2POSIX=OFF -DPOSIX_REGEX_LIB=LIBC -DENABLE_LIBGCC=OFF -DENABLE_ICONV=OFF -DENABLE_ACL=OFF -DENABLE_XATTR=OFF \
  -DENABLE_TAR=OFF -DENABLE_CPIO=OFF -DENABLE_CAT=OFF -DENABLE_UNZIP=OFF -DENABLE_TEST=OFF -DENABLE_INSTALL=OFF
for NAME in HAVE_LIBZ HAVE_LIBBZ2 HAVE_LIBLZMA HAVE_LIBZSTD HAVE_LIBLZ4; do
  grep -q "^#define $NAME 1" "$WORK/libarchive/config.h" || { echo "$NAME is missing." >&2; exit 1; }
done
case $PLATFORM in
  linux64) NEEDED=HAVE_LIBMBEDCRYPTO ;;
  win64) NEEDED=HAVE_BCRYPT_H ;;
  macos-*) NEEDED=ARCHIVE_CRYPTO_SHA1_LIBSYSTEM ;;
esac
grep -q "^#define $NEEDED 1" "$WORK/libarchive/config.h" || { echo "$NEEDED is missing." >&2; exit 1; }
if grep -E '^#define HAVE_(LIBLZO2|LIBXML2|LIBCRYPTO|LIBNETTLE|LIBB2|LIBICONV) 1' "$WORK/libarchive/config.h"; then
  echo "This should not be in it." >&2
  exit 1
fi
build libarchive archive_static
STATIC=$(find "$WORK/libarchive" -name 'libarchive*.a' | head -1)

# One file, which shows only the functions that the package needs. Those of zlib and the others stay inside, so they
# never get mixed up with those of the program.
# shellcheck disable=SC2086
"$CC" $FLAGS -DHAVE_CONFIG_H "-I$WORK/libarchive" "-I$OUT/source/libarchive" -c native/artiarchive.c \
  -o "$WORK/artiarchive.o"
LIBS="$ZSTD $LZMA $ZLIB $DEPS/lib/libbz2.a $DEPS/lib/liblz4.a $CRYPTO"
cd "$WORK"
case $PLATFORM in
  macos-*)
    sed 's/^/_/' "$ROOT/native/exports.txt" > exports
    # shellcheck disable=SC2086
    clang $FLAGS -dynamiclib -o result/libarchive.13.dylib artiarchive.o "$STATIC" $LIBS \
      -install_name @loader_path/libarchive.13.dylib -Wl,-exported_symbols_list,exports -Wl,-dead_strip
    strip -x result/*
    codesign --force -s - result/*
    ;;
  linux64)
    { echo '{ global:'; sed 's/$/;/' "$ROOT/native/exports.txt"; echo 'local: *; };'; } > exports
    # shellcheck disable=SC2086
    gcc -shared -o result/libarchive.so.13 -Wl,-soname,libarchive.so.13 artiarchive.o \
      $(sed 's/^/-Wl,-u,/' "$ROOT/native/exports.txt") "$STATIC" $LIBS -lpthread \
      -Wl,--version-script,exports -Wl,-Bsymbolic -Wl,--gc-sections -Wl,--no-undefined -Wl,-z,relro,-z,now
    strip --strip-unneeded result/*
    ;;
  win64)
    { echo EXPORTS; cat "$ROOT/native/exports.txt"; } > exports.def
    # shellcheck disable=SC2086
    "$CC" -shared -static -static-libgcc -o result/libarchive-13.dll artiarchive.o exports.def "$STATIC" $LIBS \
      -lbcrypt -Wl,--gc-sections
    x86_64-w64-mingw32-strip --strip-unneeded result/*
    ;;
esac

cp "$ROOT/native/exports.txt" exports.txt
cd result
"$ROOT/scripts/collect-notices.sh" "$OUT" "$PLATFORM" > LICENSES.txt
chmod 644 ./*
export LC_ALL=C
COPYFILE_DISABLE=1 tar --format ustar -czf "$OUT/$PLATFORM.tar.gz" *
# As "arti library pack" counts it
for NAME in *; do
  echo "$(sum "$NAME")  $NAME"
done > "$WORK/files.txt"
echo "$PLATFORM: \"hash\": \"sha256:$(sum "$WORK/files.txt")\"" | tee "$OUT/$PLATFORM.hash"
mv "$WORK/result" "$OUT/$PLATFORM"
ls -l "$OUT/$PLATFORM"
