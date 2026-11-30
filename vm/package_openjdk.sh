#!/usr/bin/env bash
# Packages the VM built by build_openjdk.sh as OpenJDKRuntime.framework for one platform:
#
#   package_openjdk.sh tvos|tvsim
#
# Adapted from SkyStream's packages/cs3_engine/tool/ios/package_openjdk.sh (GPL-3.0).
# The workflow joins the two frameworks into OpenJDKRuntime.xcframework.
#
# The framework is a dynamic library linked with -all_load, so every JNI entry point in
# the static class libraries stays exported and the VM can find it at run time. The VM
# derives java.home as <framework>/lib (os_bsd.cpp, static iOS builds), so the Java home
# lives there. It holds the java.base class image from the matching Mangatan release plus,
# for the boot class path, java.logging classes (OkHttp logs through it) and
# jdk.unsupported classes (Gson creates objects through sun.misc.Unsafe).
#
# Output: $WORK/stage/<platform>/OpenJDKRuntime.framework
set -euo pipefail

PLATFORM="${1:?usage: package_openjdk.sh tvos|tvsim}"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$HERE/../.build/openjdk-tvos}"
BOOT_JDK="${BOOT_JDK:?set BOOT_JDK to the JDK the VM was built with}"
MIN_TVOS="${MIN_TVOS:-18.0}"
BUNDLE_URL=https://github.com/1Selxo/Mangatan/releases/download/embedded-openjdk-ios13-v16/java_bundle-device.zip
BUNDLE_SHA=15369b9bb9dfdd400c18c56b30e2f6cf316b81d4e0bae5ddd6b1fe72355c4b0b

case "$PLATFORM" in
  tvos) CONF=tvos-aarch64-zero-release SDK=appletvos TARGET="arm64-apple-tvos${MIN_TVOS}" PLIST_PLATFORM=AppleTVOS ;;
  tvsim) CONF=tvsim-aarch64-zero-release SDK=appletvsimulator TARGET="arm64-apple-tvos${MIN_TVOS}-simulator" PLIST_PLATFORM=AppleTVSimulator ;;
  *) echo "usage: $0 tvos|tvsim" >&2; exit 2 ;;
esac
OUT="$WORK/out-$PLATFORM"
[ -d "$OUT/lib" ] || { echo "nothing to package: run build_openjdk.sh $PLATFORM first" >&2; exit 1; }

stage="$WORK/stage"
mkdir -p "$stage"
if [ ! -f "$WORK/java_bundle-device.zip" ]; then
  curl -sfL -o "$WORK/java_bundle-device.zip" "$BUNDLE_URL"
fi
echo "$BUNDLE_SHA  $WORK/java_bundle-device.zip" | shasum -a 256 -c -
rm -rf "$stage/bundle" && unzip -qo "$WORK/java_bundle-device.zip" -d "$stage/bundle"

cat > "$stage/keep_symbols.cpp" <<'EOF'
// Referencing loadfunctions() (from ios-tools' symbol_keeper.cpp) keeps every
// class-library native function linked into the framework.
extern "C" void loadfunctions(void);
extern "C" __attribute__((visibility("default"))) void cs3_openjdk_keep_symbols(void) { loadfunctions(); }
EOF

fw="$stage/$PLATFORM/OpenJDKRuntime.framework"
rm -rf "$fw" && mkdir -p "$fw/Headers" "$fw/lib/extras"
ditto "$stage/bundle/java_bundle-device" "$fw/lib"

modules="$WORK/mobile/build/$CONF/jdk/modules"
"$BOOT_JDK/bin/jar" --create --file "$fw/lib/extras/java.logging.jar" \
  -C "$modules/java.logging" java -C "$modules/java.logging" sun
"$BOOT_JDK/bin/jar" --create --file "$fw/lib/extras/jdk.unsupported.jar" \
  -C "$modules/jdk.unsupported" sun -C "$modules/jdk.unsupported" com

cp "$OUT/include/jni.h" "$OUT/include/ios/jni_md.h" "$fw/Headers/"

xcrun --sdk "$SDK" clang++ \
  -target "$TARGET" \
  -isysroot "$(xcrun --sdk "$SDK" --show-sdk-path)" \
  -dynamiclib \
  -Wl,-all_load \
  "$OUT/lib/libjvm.a" "$OUT/lib/libjava.a" "$OUT/lib/libjimage.a" "$OUT/lib/libnet.a" \
  "$OUT/lib/libnio.a" "$OUT/lib/libverify.a" "$OUT/lib/libzip.a" "$OUT/lib/libffi.a" \
  "$stage/keep_symbols.cpp" \
  -Wl,-install_name,@rpath/OpenJDKRuntime.framework/OpenJDKRuntime \
  -lz -lc++ \
  -framework Foundation -framework CoreFoundation -framework Security \
  -o "$fw/OpenJDKRuntime"

cat > "$fw/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleExecutable</key><string>OpenJDKRuntime</string>
  <key>CFBundleIdentifier</key><string>dev.david325345.cs3bridge.OpenJDKRuntime</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>OpenJDKRuntime</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
  <key>CFBundleShortVersionString</key><string>27.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleSupportedPlatforms</key><array><string>${PLIST_PLATFORM}</string></array>
  <key>MinimumOSVersion</key><string>${MIN_TVOS}</string>
</dict>
</plist>
EOF

codesign --force --sign - --timestamp=none "$fw"
du -sh "$fw"
echo "Packaged $fw"
