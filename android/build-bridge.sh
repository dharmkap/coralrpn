#!/usr/bin/env bash
# Builds the Swift bridge for Android and copies it into the app's jniLibs.
# Needs: swiftly with Swift 6.4.3, its Android SDK bundle, and NDK r30 (see the Android plan).
set -euo pipefail
cd "$(dirname "$0")"
SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export ANDROID_NDK_HOME="${ANDROID_NDK_HOME:-$SDK/ndk/30.0.16248370}"
NDK_BIN=$(echo "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin)
SYSROOT_LIB=$(echo "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/sysroot/usr/lib)
SCRATCH="${CORAL_BRIDGE_SCRATCH:-$PWD/bridge/.build}"
# Tells CoralCore's Package.swift to leave out key-help.json: SwiftPM's resource accessor would
# link full Foundation and ICU's 34 MB of data (Android reads the file from the app's assets).
export CORAL_ANDROID=1

for pair in aarch64:arm64-v8a:aarch64-linux-android x86_64:x86_64:x86_64-linux-android; do
  IFS=: read -r arch abi ndk_triple <<<"$pair"
  out="app/src/main/jniLibs/$abi"
  mkdir -p "$out"
  (cd bridge && swiftly run swift build +6.4.3 -c release --static-swift-stdlib --product CoralBridge \
     --swift-sdk "$arch-unknown-linux-android26" --scratch-path "$SCRATCH/$arch")
  "$NDK_BIN/llvm-strip" --strip-unneeded -o "$out/libCoralBridge.so" "$SCRATCH/$arch/release/libCoralBridge.so"
  "$NDK_BIN/llvm-strip" --strip-unneeded -o "$out/libc++_shared.so" "$SYSROOT_LIB/$ndk_triple/libc++_shared.so"
  # Anything left unresolved from Swift or libdispatch makes System.loadLibrary fail on the device.
  if "$NDK_BIN/llvm-nm" -D --undefined-only "$out/libCoralBridge.so" | grep -qiE ' (_?dispatch_|swift_|\$s)'; then
    echo "error: $out/libCoralBridge.so has unresolved Swift/dispatch symbols" >&2
    "$NDK_BIN/llvm-nm" -D --undefined-only "$out/libCoralBridge.so" | grep -iE ' (_?dispatch_|swift_|\$s)' | head >&2
    exit 1
  fi
  # Google Play rejects native code that isn't 16 KB page aligned.
  for so in "$out"/*.so; do
    if "$NDK_BIN/llvm-readelf" -lW "$so" | awk '/LOAD/ {print $NF}' | grep -qv '0x4000'; then
      echo "error: $so is not 16 KB aligned" >&2; exit 1
    fi
  done
done
echo "Bridge copied into app/src/main/jniLibs"
