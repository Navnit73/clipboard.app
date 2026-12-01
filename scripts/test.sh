#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT/build/test"
mkdir -p "$BUILD_DIR"

# Prefer the matching SDK symlink (MacOSX.sdk) over newer beta SDKs that may mismatch CLT swiftc.
if [ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk" ]; then
    SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk"
else
    SDK_PATH="$(xcrun --show-sdk-path)"
fi

ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macosx14.0"
COMMON_FLAGS=(-sdk "$SDK_PATH" -target "$TARGET" -swift-version 6 -Onone -g)

CORE_FILES=()
while IFS= read -r f; do CORE_FILES+=("$f"); done < <(find "$ROOT/Core" -name '*.swift' | sort)

UI_FILES=()
while IFS= read -r f; do UI_FILES+=("$f"); done < <(find "$ROOT/UI" -name '*.swift' | sort)

TEST_FILES=()
while IFS= read -r f; do TEST_FILES+=("$f"); done < <(find "$ROOT/Tests" -name '*.swift' | sort)

# 1. Build ClipDockCore library + module
swiftc "${COMMON_FLAGS[@]}" \
    -module-name ClipDockCore \
    -emit-module -emit-module-path "$BUILD_DIR/ClipDockCore.swiftmodule" \
    -emit-library -o "$BUILD_DIR/libClipDockCore.dylib" \
    -Xlinker -install_name -Xlinker "@rpath/libClipDockCore.dylib" \
    -lsqlite3 \
    "${CORE_FILES[@]}"

# 2. Build ClipDockUI library + module
swiftc "${COMMON_FLAGS[@]}" \
    -module-name ClipDockUI \
    -I "$BUILD_DIR" -L "$BUILD_DIR" -lClipDockCore \
    -emit-module -emit-module-path "$BUILD_DIR/ClipDockUI.swiftmodule" \
    -emit-library -o "$BUILD_DIR/libClipDockUI.dylib" \
    -Xlinker -install_name -Xlinker "@rpath/libClipDockUI.dylib" \
    "${UI_FILES[@]}"

# 3. Build and run standalone test runner
swiftc "${COMMON_FLAGS[@]}" \
    -DCLIPDOCK_STANDALONE_TESTS \
    -I "$BUILD_DIR" -L "$BUILD_DIR" -lClipDockCore -lClipDockUI \
    -Xlinker -rpath -Xlinker "$BUILD_DIR" \
    -parse-as-library \
    -o "$BUILD_DIR/ClipDockTestRunner" \
    "${TEST_FILES[@]}"

"$BUILD_DIR/ClipDockTestRunner"
