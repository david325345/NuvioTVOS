#!/usr/bin/env bash
# Builds libffi (static) for tvOS devices or the tvOS simulator on Apple Silicon:
#
#   build_libffi.sh tvos|tvsim
#
# The Zero interpreter calls native methods through libffi. openjdk-mobile/ios-tools
# publishes libffi for iOS only, so it is built here the way libffi's own
# generate-darwin-source-and-headers.py builds its tvOS targets: configure for the
# target triple with the SDK's clang.
#
# Output: $WORK/support-<platform>/{libffi.a, include/*.h}  (read by build_openjdk.sh)
set -euo pipefail

PLATFORM="${1:?usage: build_libffi.sh tvos|tvsim}"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$HERE/../.build/openjdk-tvos}"
MIN_TVOS="${MIN_TVOS:-18.0}"
LIBFFI_VERSION=3.5.2
LIBFFI_SHA=f3a3082a23b37c293a4fcd1053147b371f2ff91fa7ea1b2a52e335676bac82dc

case "$PLATFORM" in
  tvos) SDK=appletvos HOST=arm64-apple-tvos TARGET="arm64-apple-tvos${MIN_TVOS}" ;;
  tvsim) SDK=appletvsimulator HOST=arm64-apple-tvos-simulator TARGET="arm64-apple-tvos${MIN_TVOS}-simulator" ;;
  *) echo "usage: $0 tvos|tvsim" >&2; exit 2 ;;
esac
SUPPORT="$WORK/support-$PLATFORM"

if [ -f "$SUPPORT/libffi.a" ]; then
  echo "libffi for $PLATFORM already in $SUPPORT"
  exit 0
fi

mkdir -p "$WORK"
cd "$WORK"
archive="libffi-$LIBFFI_VERSION.tar.gz"
[ -f "$archive" ] || curl -sfL -o "$archive" \
  "https://github.com/libffi/libffi/releases/download/v$LIBFFI_VERSION/$archive"
echo "$LIBFFI_SHA  $archive" | shasum -a 256 -c -
rm -rf "libffi-$PLATFORM" && mkdir "libffi-$PLATFORM"
tar xzf "$archive" -C "libffi-$PLATFORM" --strip-components 1

cd "libffi-$PLATFORM"
cc="$(xcrun --sdk "$SDK" -f clang) -target $TARGET -isysroot $(xcrun --sdk "$SDK" --show-sdk-path)"
CC="$cc" CFLAGS="-O2" ./configure \
  --host="$HOST" \
  --build="$(uname -m)-apple-darwin" \
  --enable-static --disable-shared --disable-docs --disable-multi-os-directory
make -j"$(sysctl -n hw.ncpu)"

# libffi builds in a directory named after the configured triple (aarch64-apple-darwin…).
lib=$(find . -path '*/.libs/libffi.a' | head -1)
[ -n "$lib" ] || { echo "libffi.a not found" >&2; exit 1; }
built="$(dirname "$(dirname "$lib")")"
rm -rf "$SUPPORT" && mkdir -p "$SUPPORT/include"
cp "$lib" "$SUPPORT/"
cp "$built/include/ffi.h" "$built/include/ffitarget.h" "$SUPPORT/include/"
# The archive must say tvOS (or the tvOS simulator), or the framework's link refuses it.
xcrun otool -l "$SUPPORT/libffi.a" | grep -m1 -A4 LC_BUILD_VERSION || true
echo "libffi $LIBFFI_VERSION for $PLATFORM ready in $SUPPORT"
