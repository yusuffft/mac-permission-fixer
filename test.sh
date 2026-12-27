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
ASSETS="$BUILD/test_assets"

echo "=== Mac Permission Fixer test.sh ==="

mkdir -p "$ASSETS"
mkdir -p "$BUILD"

# --- Step 1: Compile fake test binaries ---
echo ""
echo "[1/5] Compiling fake_app_v1..."
"$SWIFTC" \
    -sdk "$SDK" \
    -target "$TARGET" \
    -o "$ASSETS/fake_app_v1" \
    "$PROJ/TestAssets/fake_app_v1.swift"

echo "[1/5] Compiling fake_app_v2..."
"$SWIFTC" \
    -sdk "$SDK" \
    -target "$TARGET" \
    -o "$ASSETS/fake_app_v2" \
    "$PROJ/TestAssets/fake_app_v2.swift"
echo "      OK"

# --- Step 2: Ad-hoc sign fake binaries ---
echo ""
echo "[2/5] Signing fake binaries..."
codesign --force --sign - "$ASSETS/fake_app_v1"
codesign --force --sign - "$ASSETS/fake_app_v2"
echo "      OK"

# --- Step 3: Extract csreq blob from fake_app_v1 ---
# codesign --display -r- prints the designated requirement as text.
# We need to convert that to a binary blob for SecRequirementCreateWithData.
# Strategy: use codesign -d --xml to get the full XML plist which contains
# the designated requirement as a DER blob under key "designated".
# Actually, the simpler approach: use the Security framework directly.
# We write a tiny Swift helper to do this.
echo ""
echo "[3/5] Extracting csreq blob from fake_app_v1..."
cat > "$BUILD/extract_csreq.swift" << 'SWIFT_EOF'
import Foundation
import Security

let args = CommandLine.arguments
guard args.count >= 3 else {
    fputs("Usage: extract_csreq <binary_path> <output_blob_path>\n", stderr)
    exit(1)
}

let binaryPath = args[1]
let outputPath = args[2]

let url = URL(fileURLWithPath: binaryPath) as CFURL
var staticCode: SecStaticCode?
let createStatus = SecStaticCodeCreateWithPath(url, [], &staticCode)
guard createStatus == errSecSuccess, let code = staticCode else {
    fputs("ERROR: SecStaticCodeCreateWithPath failed: \(createStatus)\n", stderr)
    exit(1)
}

var requirement: SecRequirement?
let reqStatus = SecCodeCopyDesignatedRequirement(code, [], &requirement)
guard reqStatus == errSecSuccess, let req = requirement else {
    fputs("ERROR: SecCodeCopyDesignatedRequirement failed: \(reqStatus)\n", stderr)
    exit(1)
}

var data: CFData?
let dataStatus = SecRequirementCopyData(req, [], &data)
guard dataStatus == errSecSuccess, let blob = data else {
    fputs("ERROR: SecRequirementCopyData failed: \(dataStatus)\n", stderr)
    exit(1)
}

do {
    try (blob as Data).write(to: URL(fileURLWithPath: outputPath))
    print("csreq blob written to \(outputPath) (\((blob as Data).count) bytes)")
} catch {
    fputs("ERROR: could not write blob: \(error)\n", stderr)
    exit(1)
}
SWIFT_EOF

"$SWIFTC" \
    -sdk "$SDK" \
    -target "$TARGET" \
    -framework Security \
    -o "$BUILD/extract_csreq_bin" \
    "$BUILD/extract_csreq.swift"

"$BUILD/extract_csreq_bin" "$ASSETS/fake_app_v1" "$ASSETS/v1_csreq.bin"
echo "      OK"

# --- Step 4: Create test databases ---
echo ""
echo "[4/5] Creating test databases..."
SQLITE3=$(which sqlite3)

# Remove any stale databases from previous runs
rm -f "$ASSETS/test.db" "$ASSETS/corrupt.db" "$ASSETS/merge_user.db" "$ASSETS/merge_sys.db"

# Main test DB
"$SQLITE3" "$ASSETS/test.db" < "$PROJ/Tests/fixtures/create_test_db.sql"

# Corrupt DB (not SQLite format)
echo "this is not a sqlite database" > "$ASSETS/corrupt.db"

# Merge test: user DB has com.test.mergeapp with auth_value=2
"$SQLITE3" "$ASSETS/merge_user.db" << 'SQL_EOF'
CREATE TABLE IF NOT EXISTS access (
    service TEXT NOT NULL,
    client TEXT NOT NULL,
    client_type INTEGER NOT NULL,
    auth_value INTEGER NOT NULL,
    csreq BLOB,
    PRIMARY KEY (service, client, client_type)
);
INSERT INTO access VALUES ('kTCCServiceMicrophone', 'com.test.mergeapp', 0, 2, NULL);
SQL_EOF

# System DB has com.test.mergeapp with auth_value=0 (should be overridden by user)
"$SQLITE3" "$ASSETS/merge_sys.db" << 'SQL_EOF'
CREATE TABLE IF NOT EXISTS access (
    service TEXT NOT NULL,
    client TEXT NOT NULL,
    client_type INTEGER NOT NULL,
    auth_value INTEGER NOT NULL,
    csreq BLOB,
    PRIMARY KEY (service, client, client_type)
);
INSERT INTO access VALUES ('kTCCServiceMicrophone', 'com.test.mergeapp', 0, 0, NULL);
SQL_EOF

# Full scan test: a real installed app, once with its own rule and once with another app's rule
"$BUILD/extract_csreq_bin" /System/Applications/Calculator.app "$ASSETS/calculator_csreq.bin"
rm -f "$ASSETS/real_app.db"
"$SQLITE3" "$ASSETS/real_app.db" << SQL_EOF
CREATE TABLE access (service TEXT, client TEXT, client_type INTEGER, auth_value INTEGER, csreq BLOB);
INSERT INTO access VALUES ('kTCCServiceCamera', 'com.apple.calculator', 0, 2, readfile('$ASSETS/calculator_csreq.bin'));
INSERT INTO access VALUES ('kTCCServiceMicrophone', 'com.apple.calculator', 0, 2, readfile('$ASSETS/v1_csreq.bin'));
SQL_EOF

echo "      OK"

# --- Step 5: Compile and run test runner ---
echo ""
echo "[5/5] Compiling test runner..."

SOURCES=(
    "$PROJ/Sources/Core/Models.swift"
    "$PROJ/Sources/Core/SignatureChecker.swift"
    "$PROJ/Sources/Core/TCCReader.swift"
    "$PROJ/Sources/Core/DecisionEngine.swift"
    "$PROJ/Sources/Core/RepairRunner.swift"
    "$PROJ/Sources/App/DataProvider.swift"
    "$PROJ/Sources/App/AppState.swift"
    "$PROJ/Tests/DemoTests.swift"
    "$PROJ/Tests/SignatureTests.swift"
    "$PROJ/Tests/TCCReaderTests.swift"
    "$PROJ/Tests/DecisionEngineTests.swift"
    "$PROJ/Tests/RepairRunnerTests.swift"
    "$PROJ/Tests/TestRunner.swift"
)

"$SWIFTC" \
    -sdk "$SDK" \
    -target "$TARGET" \
    -parse-as-library \
    -framework AppKit \
    -framework Security \
    -lsqlite3 \
    -o "$BUILD/test_runner" \
    "${SOURCES[@]}"

echo "      Compiled. Running tests..."
echo ""
TEST_ASSET_DIR="$ASSETS" "$BUILD/test_runner"
EXIT_CODE=$?

if [ $EXIT_CODE -eq 0 ]; then
    echo ""
    echo "=== All tests passed ==="
else
    echo ""
    echo "=== Tests FAILED (exit $EXIT_CODE) ==="
fi
exit $EXIT_CODE
