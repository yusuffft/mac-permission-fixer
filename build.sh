#!/bin/bash
set -euo pipefail

PROJ=$(cd "$(dirname "$0")"; pwd)
cd "$PROJ"

# Optional, ignored by Git: set SWIFTC or SDK here if your Mac needs a different compiler.
if [ -f "$PROJ/local.env" ]; then source "$PROJ/local.env"; fi
SWIFTC=${SWIFTC:-$(xcrun --find swiftc)}
SDK=${SDK:-$(xcrun --sdk macosx --show-sdk-path)}
TARGET=$(uname -m)-apple-macosx14.0
BUILD="$PROJ/.build-cache"
APP="$PROJ/MacPermissionFixer.app"

echo "=== Mac Permission Fixer build.sh ==="
echo "Project: $PROJ"
echo "SDK: $SDK"

# --- Step 1: Compile the icon generator ---
echo ""
echo "[1/4] Compiling icon generator..."
mkdir -p "$BUILD"
"$SWIFTC" \
    -sdk "$SDK" \
    -target "$TARGET" \
    -framework Cocoa \
    -framework CoreGraphics \
    -o "$BUILD/make_icon" \
    "$PROJ/Resources/make_icon.swift"
echo "      OK"

# --- Step 2: Generate icon ---
echo ""
echo "[2/4] Generating icon..."
ICONSET="$BUILD/MacPermissionFixer.iconset"
ICNS="$BUILD/MacPermissionFixer.icns"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"

# First: generate PNGs into the iconset (always needed for preview / fallback)
"$BUILD/make_icon" "$ICONSET"

# Try CGImageDestination mode (--icns) which writes ICNS without calling iconutil.
if "$BUILD/make_icon" --icns "$ICNS" 2>/dev/null; then
    echo "      OK — custom ICNS (CGImageDestination)"
elif iconutil --convert icns --output "$ICNS" "$ICONSET" 2>/dev/null; then
    echo "      OK — custom ICNS (iconutil)"
else
    # Both methods failed; copy system placeholder
    echo "      WARNING: icon generation failed; using system placeholder"
    cp /System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericApplicationIcon.icns "$ICNS" 2>/dev/null || touch "$ICNS"
fi

# --- Step 3: Compile the app ---
echo ""
echo "[3/4] Compiling app..."

SOURCES=(
    "$PROJ/Sources/Core/Models.swift"
    "$PROJ/Sources/Core/SignatureChecker.swift"
    "$PROJ/Sources/Core/TCCReader.swift"
    "$PROJ/Sources/Core/DecisionEngine.swift"
    "$PROJ/Sources/Core/RepairRunner.swift"
    "$PROJ/Sources/App/DataProvider.swift"
    "$PROJ/Sources/App/AppState.swift"
    "$PROJ/Sources/App/AppMain.swift"
    "$PROJ/Sources/UI/StatusBadge.swift"
    "$PROJ/Sources/UI/WelcomeView.swift"
    "$PROJ/Sources/UI/ResultsView.swift"
    "$PROJ/Sources/UI/FixView.swift"
)

"$SWIFTC" \
    -sdk "$SDK" \
    -target "$TARGET" \
    -parse-as-library \
    -framework SwiftUI \
    -framework AppKit \
    -framework Security \
    -framework CoreGraphics \
    -lsqlite3 \
    -o "$BUILD/MacPermissionFixer" \
    "${SOURCES[@]}"
echo "      OK"

# --- Step 4: Assemble app bundle ---
echo ""
echo "[4/4] Assembling app bundle..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp "$BUILD/MacPermissionFixer" "$APP/Contents/MacOS/"
cp "$PROJ/Resources/Info.plist" "$APP/Contents/"
cp "$ICNS" "$APP/Contents/Resources/"

# Ad-hoc sign
codesign --force --deep --sign - "$APP"
echo "      Signed (ad-hoc)"

echo ""
echo "=== Build succeeded ==="
echo "Run: open \"$APP\" --args --demo"
