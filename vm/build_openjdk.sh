#!/usr/bin/env bash
# Builds the OpenJDK Mobile "Zero" VM (interpreter only, no JIT) for tvOS devices or
# the tvOS simulator on Apple Silicon:
#
#   build_openjdk.sh tvos|tvsim
#
# Adapted from SkyStream's packages/cs3_engine/tool/ios/build_openjdk.sh (GPL-3.0,
# https://github.com/akashdh11/skystream). Everything stays pinned to what that build
# pins, the device runtime published by Mangatan (release embedded-openjdk-ios13-v16):
# the same openjdk/mobile commit, the same three patches and the same ios-tools symbol
# keeper. That lets the VM reuse that release's java.base class image (lib/modules),
# which must come from the exact commit the VM was built from.
#
# What differs for tvOS:
#   - the SDK (appletvos / appletvsimulator) and the target triple;
#   - libffi, built for tvOS by build_libffi.sh;
#   - __TVOS__, for patches/cs3-tvos.patch: tvOS forbids fork, exec, posix_spawn and
#     task_set_exception_ports outright (iOS only fails the first ones at run time).
# The JDK itself still builds as "ios": tvOS is the same operating system to it.
#
# Make keeps going past errors (-k), so one run reports every file tvOS rejects.
#
# Needs: macOS, Xcode, a boot JDK 25-27 (BOOT_JDK), brew's autoconf and make, ccache
# optional. Output: $WORK/out-<platform>/{lib/*.a, include/}  (read by package_openjdk.sh)
set -euo pipefail

PLATFORM="${1:?usage: build_openjdk.sh tvos|tvsim}"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$HERE/../.build/openjdk-tvos}"
BOOT_JDK="${BOOT_JDK:?set BOOT_JDK to a JDK 25-27}"
MIN_TVOS="${MIN_TVOS:-18.0}"

case "$PLATFORM" in
  tvos) CONF=tvos-aarch64-zero-release SDK=appletvos TARGET="arm64-apple-tvos${MIN_TVOS}" ;;
  tvsim) CONF=tvsim-aarch64-zero-release SDK=appletvsimulator TARGET="arm64-apple-tvos${MIN_TVOS}-simulator" ;;
  *) echo "usage: $0 tvos|tvsim" >&2; exit 2 ;;
esac
SUPPORT="$WORK/support-$PLATFORM"
OUT="$WORK/out-$PLATFORM"

MOBILE_COMMIT=fc10224720ee1c109b1207daeba8878822bb5363
IOS_TOOLS_COMMIT=f8524c91c012040e40e7f8af34e7a0f11af0da83
MANGATAN_COMMIT=8b516608909295b9f9fddc667a88a96c2ebf146c
PATCHES=(
  "8378080-zero-jni-env-lifetime.patch 34872a39326a5a56c019c8d2b5e6872eea09fe2a9f5e2a15fbea148c21930d59"
  "ios-libjava-global-symbols.patch 26859965c59907f36ac7b9102761fd7fd2f15a832e2c8ed7121842686fa6af1a"
  "ios-zero-runtime.patch 79000ed01a65f6a13457ad3162e1873428f900af65fa42ed493475f3b518415a"
)

[ -f "$SUPPORT/libffi.a" ] || { echo "no libffi for $PLATFORM: run build_libffi.sh $PLATFORM first" >&2; exit 1; }

export PATH="$(brew --prefix make)/libexec/gnubin:$PATH"
mkdir -p "$WORK"
cd "$WORK"

if [ ! -d mobile/.git ]; then
  git init -q mobile
  git -C mobile remote add origin https://github.com/openjdk/mobile.git
  git -C mobile fetch -q --depth 1 origin "$MOBILE_COMMIT"
  git -C mobile -c advice.detachedHead=false checkout -q --detach FETCH_HEAD
  mkdir -p patches
  for entry in "${PATCHES[@]}"; do
    read -r name sha <<<"$entry"
    curl -sfL -o "patches/$name" \
      "https://raw.githubusercontent.com/1Selxo/Mangatan/$MANGATAN_COMMIT/tool/openjdk/$name"
    echo "$sha  patches/$name" | shasum -a 256 -c -
    git -C mobile apply "../patches/$name"
  done
  # SkyStream's: commit the code cache read-write. Apple Silicon rejects writable+executable
  # pages outside MAP_JIT, and Zero never executes generated code.
  git -C mobile apply "$HERE/patches/cs3-ios-zero-rw-code-cache.patch"
  # Ours: what tvOS forbids (child processes, the task's exception ports).
  git -C mobile apply "$HERE/patches/cs3-tvos.patch"
  # Ours: CS3_JAVA_HOME, a Java home outside the app bundle (an app that downloads the
  # class library when it is needed, as Nuvio does).
  git -C mobile apply "$HERE/patches/cs3-java-home.patch"
  curl -sfL -o mobile/src/hotspot/os/bsd/symbol_keeper.cpp \
    "https://raw.githubusercontent.com/openjdk-mobile/ios-tools/$IOS_TOOLS_COMMIT/openjdk-ext/src/hotspot/symbol_keeper.cpp"
fi

cd mobile
if [ ! -f "build/$CONF/spec.gmk" ]; then
  target_flags="-target $TARGET -D__TVOS__"
  ccache_flag=()
  command -v ccache >/dev/null && ccache_flag=(--enable-ccache)
  bash configure \
    --with-conf-name="$CONF" \
    --disable-warnings-as-errors \
    --openjdk-target=aarch64-macos-ios \
    --with-boot-jdk="$BOOT_JDK" \
    --with-sysroot="$(xcrun --sdk "$SDK" --show-sdk-path)" \
    --with-libffi-include="$SUPPORT/include" \
    --with-libffi-lib="$SUPPORT" \
    --with-cups-include="$(xcrun --sdk macosx --show-sdk-path)/usr/include" \
    --with-extra-cflags="$target_flags" \
    --with-extra-cxxflags="$target_flags" \
    --with-extra-ldflags="-target $TARGET" \
    ${ccache_flag[@]+"${ccache_flag[@]}"}
fi
# jdk.unsupported (sun.misc.Unsafe, which Gson needs) has no native code, so the static
# image leaves it out; package_openjdk.sh puts its classes on the boot class path.
make -k LOG=warn CONF="$CONF" static-libs-image jdk.unsupported-java

rm -rf "$OUT" && mkdir -p "$OUT/lib"
build="build/$CONF"
cp "$build/images/static-libs/lib/zero/libjvm.a" "$OUT/lib/"
cp "$build/images/static-libs/lib/"lib{java,jimage,net,nio,verify,zip}.a "$OUT/lib/"
cp "$SUPPORT/libffi.a" "$OUT/lib/"
cp -R "$build/jdk/include" "$OUT/include"
echo "OpenJDK $PLATFORM static libs ready in $OUT"
