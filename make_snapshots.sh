#!/bin/bash
# Renders every UI screen to PNG files in snapshots/ and docs/.
# Run after build.sh succeeds.
set -euo pipefail

PROJ=$(cd "$(dirname "$0")"; pwd)
cd "$PROJ"

if [ -f "$PROJ/local.env" ]; then source "$PROJ/local.env"; fi
SWIFTC=${SWIFTC:-$(xcrun --find swiftc)}
SDK=${SDK:-$(xcrun --sdk macosx --show-sdk-path)}
TARGET=$(uname -m)-apple-macosx14.0
BUILD="$PROJ/.build-cache"

echo "=== make_snapshots.sh ==="
mkdir -p "$BUILD"
mkdir -p "$PROJ/snapshots"
mkdir -p "$PROJ/docs"

echo "[1/2] Compiling snapshot runner..."

# Note: AppMain.swift is excluded so there is no @main conflict.
SOURCES=(
    "$PROJ/Sources/Core/Models.swift"
    "$PROJ/Sources/Core/SignatureChecker.swift"
    "$PROJ/Sources/Core/TCCReader.swift"
    "$PROJ/Sources/Core/DecisionEngine.swift"
    "$PROJ/Sources/Core/RepairRunner.swift"
    "$PROJ/Sources/App/DataProvider.swift"
    "$PROJ/Sources/App/AppState.swift"
    "$PROJ/Sources/UI/StatusBadge.swift"
    "$PROJ/Sources/UI/WelcomeView.swift"
    "$PROJ/Sources/UI/ResultsView.swift"
    "$PROJ/Sources/UI/FixView.swift"
    "$PROJ/Resources/make_snapshots.swift"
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
    -o "$BUILD/make_snapshots_bin" \
    "${SOURCES[@]}"

echo "      OK"
echo ""
echo "[2/2] Rendering snapshots..."
"$BUILD/make_snapshots_bin"

echo ""
echo "=== Snapshots written to snapshots/ and docs/ ==="
ls -1 "$PROJ/snapshots/"
ls -1 "$PROJ/docs/"
