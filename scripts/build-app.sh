#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_BUNDLE="$ROOT/build/ClipDock.app"
CONTENTS="$APP_BUNDLE/Contents"
UNIVERSAL=false

if [ "${1:-}" = "--universal" ]; then
    UNIVERSAL=true
fi

rm -rf "$APP_BUNDLE"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Frameworks" "$CONTENTS/Resources"

if [ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk" ]; then
    SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk"
else
    SDK_PATH="$(xcrun --show-sdk-path)"
fi

CORE_FILES=()
while IFS= read -r f; do CORE_FILES+=("$f"); done < <(find "$ROOT/Core" -name '*.swift' | sort)
UI_FILES=()
while IFS= read -r f; do UI_FILES+=("$f"); done < <(find "$ROOT/UI" -name '*.swift' | sort)
APP_FILES=()
while IFS= read -r f; do APP_FILES+=("$f"); done < <(find "$ROOT/App" -name '*.swift' | sort)

build_arch() {
    local arch="$1"
    local out="$ROOT/build/arch-$arch"
    mkdir -p "$out"
    local flags=(-sdk "$SDK_PATH" -target "${arch}-apple-macosx14.0" -swift-version 6 -O)

    swiftc "${flags[@]}" \
        -module-name ClipDockCore \
        -emit-module -emit-module-path "$out/ClipDockCore.swiftmodule" \
        -emit-library -o "$out/libClipDockCore.dylib" \
        -Xlinker -install_name -Xlinker "@rpath/libClipDockCore.dylib" \
        -lsqlite3 \
        "${CORE_FILES[@]}"

    swiftc "${flags[@]}" \
        -module-name ClipDockUI \
        -I "$out" -L "$out" -lClipDockCore \
        -emit-module -emit-module-path "$out/ClipDockUI.swiftmodule" \
        -emit-library -o "$out/libClipDockUI.dylib" \
        -Xlinker -install_name -Xlinker "@rpath/libClipDockUI.dylib" \
        "${UI_FILES[@]}"

    swiftc "${flags[@]}" \
        -I "$out" -L "$out" -lClipDockCore -lClipDockUI \
        -Xlinker -rpath -Xlinker "@executable_path/../Frameworks" \
        -parse-as-library \
        -o "$out/ClipDock" \
        "${APP_FILES[@]}"
}

if [ "$UNIVERSAL" = true ]; then
    build_arch arm64
    build_arch x86_64
    lipo -create "$ROOT/build/arch-arm64/libClipDockCore.dylib" "$ROOT/build/arch-x86_64/libClipDockCore.dylib" -output "$CONTENTS/Frameworks/libClipDockCore.dylib"
    lipo -create "$ROOT/build/arch-arm64/libClipDockUI.dylib" "$ROOT/build/arch-x86_64/libClipDockUI.dylib" -output "$CONTENTS/Frameworks/libClipDockUI.dylib"
    lipo -create "$ROOT/build/arch-arm64/ClipDock" "$ROOT/build/arch-x86_64/ClipDock" -output "$CONTENTS/MacOS/ClipDock"
else
    HOST_ARCH="$(uname -m)"
    build_arch "$HOST_ARCH"
    cp "$ROOT/build/arch-$HOST_ARCH/libClipDockCore.dylib" "$CONTENTS/Frameworks/"
    cp "$ROOT/build/arch-$HOST_ARCH/libClipDockUI.dylib" "$CONTENTS/Frameworks/"
    cp "$ROOT/build/arch-$HOST_ARCH/ClipDock" "$CONTENTS/MacOS/"
fi

# Generate AppIcon.icns if not yet generated
if [ ! -f "$ROOT/Resources/AppIcon.icns" ]; then
    ICONSET="$ROOT/build/AppIcon.iconset"
    SDKROOT="$SDK_PATH" swift "$ROOT/scripts/generate-icon.swift" "$ICONSET"
    iconutil -c icns "$ICONSET" -o "$ROOT/Resources/AppIcon.icns"
fi

cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$CONTENTS/Resources/AppIcon.icns"
cp -R "$ROOT/Resources/en.lproj" "$CONTENTS/Resources/en.lproj"

SIGN_IDENTITY="${CLIPDOCK_SIGN_IDENTITY:--}"
SIGN_ARGS=(--force --sign "$SIGN_IDENTITY")
if [ "$SIGN_IDENTITY" != "-" ]; then
    SIGN_ARGS+=(--options runtime --timestamp)
fi

codesign "${SIGN_ARGS[@]}" "$CONTENTS/Frameworks/libClipDockCore.dylib"
codesign "${SIGN_ARGS[@]}" "$CONTENTS/Frameworks/libClipDockUI.dylib"
codesign "${SIGN_ARGS[@]}" --entitlements "$ROOT/Resources/ClipDock.entitlements" "$APP_BUNDLE"

echo "Built $APP_BUNDLE (universal=$UNIVERSAL, signed with: $SIGN_IDENTITY)"
