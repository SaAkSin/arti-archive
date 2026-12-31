# The sources that go into the library. Read by build-libarchive.sh and publish-libarchive.sh.
# The commits are what is checked: git makes sure that the files belong to them.
LIBARCHIVE_VERSION=3.8.12

# <directory> <address> <tag> <commit>
sources() {
  cat << 'LIST'
source https://github.com/libarchive/libarchive v3.8.12 68acf70c1fb6e490e45bbd0c29590945c29a069d
zlib https://github.com/madler/zlib v1.4 99623ef7097352da7993ba614161fd6a311e046e
bzip2 https://github.com/libarchive/bzip2 bzip2-1.0.8 6a8690fc8d26c815e798c588f796eabe9d684cf0
xz https://github.com/tukaani-project/xz v5.8.5 4ff438ec456af147cd881dc2e168c7d555ef5b51
zstd https://github.com/facebook/zstd v1.6.0 916e8e70b33317d469a41ee837e47317807815c8
lz4 https://github.com/lz4/lz4 v1.12.0 36f36d0f3e59668936da3d2b3a48e85cd1613062
mbedtls https://github.com/Mbed-TLS/mbedtls v3.6.8 82e69999f91126589a28b70dd75b69fbcabe2711
LIST
}

# get_sources <directory>
get_sources() {
  sources | while read -r NAME ADDRESS TAG COMMIT; do
    if [ ! -d "$1/$NAME" ]; then
      git -c advice.detachedHead=false clone -q --depth 1 --branch "$TAG" "$ADDRESS" "$1/$NAME"
    fi
    if [ "$(git -C "$1/$NAME" rev-parse HEAD)" != "$COMMIT" ] || [ -n "$(git -C "$1/$NAME" status --porcelain)" ]; then
      echo "$1/$NAME is not what was expected. Delete it and try again." >&2
      exit 1
    fi
  done
}
