#!/bin/bash

# MIDIKeys Build Script
# Usage:
#   ./build.sh                - Build (Debug)
#   ./build.sh --build-only   - Build only (skip tests)
#   ./build.sh --install      - Build, install to ~/Applications/, and launch
#   ./build.sh +              - Increment build number before building
#   ./build.sh --notarize     - Build Release archive, create notarized DMG
#   ./build.sh --clean        - Clean build directories
#   ./build.sh --help         - Show this help
#
# Notarization prerequisites (one-time setup):
#   xcrun notarytool store-credentials "midikeys-notary" \
#       --apple-id "your@email.com" \
#       --team-id  "YOURTEAMID" \
#       --password "xxxx-xxxx-xxxx-xxxx"   # app-specific password
#
#   Then create .build-config (gitignored) with:
#     NOTARIZE_PROFILE="midikeys-notary"
#     TEAM_ID="YOURTEAMID"
#     BUNDLE_ID="com.yourname.MIDIKeys"

set -eo pipefail

# ─── Colors ───────────────────────────────────────────────────────────────────

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# ─── Paths ────────────────────────────────────────────────────────────────────

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
XCODE_PROJECT="$PROJECT_DIR/MIDIKeys.xcodeproj"
SCHEME="MIDIKeys"
APP_NAME="MIDIKeys"
APP_BUNDLE="${APP_NAME}.app"
BUILD_DIR="$PROJECT_DIR/build"
DERIVED_DATA_DIR="$BUILD_DIR/DerivedData"
ARCHIVES_DIR="$BUILD_DIR/Archives"

# ─── Defaults ─────────────────────────────────────────────────────────────────

CONFIGURATION="Debug"
DESTINATION="platform=macOS,arch=arm64"

# Notarization defaults (override via .build-config or environment)
NOTARIZE_PROFILE="${NOTARIZE_PROFILE:-midikeys-notary}"
TEAM_ID="${TEAM_ID:-}"
BUNDLE_ID="${BUNDLE_ID:-com.yourname.MIDIKeys}"

# Load local config if present (.build-config is gitignored)
CONFIG_FILE="$PROJECT_DIR/.build-config"
if [ -f "$CONFIG_FILE" ]; then
    # shellcheck source=/dev/null
    source "$CONFIG_FILE"
fi

# ─── xcbeautify ───────────────────────────────────────────────────────────────

PIPE="cat"
if command -v xcbeautify > /dev/null 2>&1; then
    PIPE="xcbeautify"
elif [ -x /opt/local/bin/xcbeautify ]; then
    PIPE="/opt/local/bin/xcbeautify"
fi

# ─── Argument Parsing ─────────────────────────────────────────────────────────

RUN_BUILD=true
CLEAN_ONLY=false
INSTALL_APP=false
DO_NOTARIZE=false
INCREMENT_BUILD=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --build-only)
            shift
            ;;
        --release)
            CONFIGURATION="Release"
            shift
            ;;
        --install)
            INSTALL_APP=true
            shift
            ;;
        --notarize)
            DO_NOTARIZE=true
            CONFIGURATION="Release"
            shift
            ;;
        +)
            INCREMENT_BUILD=true
            shift
            ;;
        --clean)
            CLEAN_ONLY=true
            shift
            ;;
        --help|-h)
            echo "MIDIKeys Build Script"
            echo ""
            echo "Usage:"
            echo "  ./build.sh                - Build (Debug)"
            echo "  ./build.sh --build-only   - Build only"
            echo "  ./build.sh --install      - Build, install to ~/Applications/, and launch"
            echo "  ./build.sh --release      - Build in Release configuration"
            echo "  ./build.sh +              - Increment build number before building"
            echo "  ./build.sh --notarize     - Build Release archive, create notarized DMG"
            echo "  ./build.sh --clean        - Clean build directories"
            echo "  ./build.sh --help         - Show this help"
            echo ""
            echo "Combinable:"
            echo "  ./build.sh + --install    - Increment build, build, install, and launch"
            echo "  ./build.sh + --notarize   - Increment build, build archive, notarize DMG"
            echo ""
            echo "Notarization prerequisites:"
            echo "  1. xcrun notarytool store-credentials \"midikeys-notary\" \\"
            echo "         --apple-id YOUR_APPLE_ID \\"
            echo "         --team-id  YOUR_TEAM_ID \\"
            echo "         --password YOUR_APP_SPECIFIC_PASSWORD"
            echo "  2. Create .build-config with NOTARIZE_PROFILE, TEAM_ID, BUNDLE_ID"
            echo ""
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            echo "Run './build.sh --help' for usage information"
            exit 1
            ;;
    esac
done

# ─── Read Version / Build Number ──────────────────────────────────────────────

PROJECT_FILE="$XCODE_PROJECT/project.pbxproj"
PROJECT_YML="$PROJECT_DIR/project.yml"

read_versions_from_yml() {
    VERSION=$(grep -m1 "MARKETING_VERSION:" "$PROJECT_YML" \
        | sed -E 's/.*MARKETING_VERSION:[[:space:]]+"?([^"[:space:]]+)"?.*/\1/')
    BUILD_NUM=$(grep -m1 "CURRENT_PROJECT_VERSION:" "$PROJECT_YML" \
        | sed -E 's/.*CURRENT_PROJECT_VERSION:[[:space:]]+"?([^"[:space:]]+)"?.*/\1/')
}

write_versions_to_yml() {
    # Update MARKETING_VERSION in project.yml
    sed -i '' \
        "s/MARKETING_VERSION: *\"[^\"]*\"/MARKETING_VERSION: \"${VERSION}\"/" \
        "$PROJECT_YML"
    # Update CURRENT_PROJECT_VERSION in project.yml
    sed -i '' \
        "s/CURRENT_PROJECT_VERSION: *\"[^\"]*\"/CURRENT_PROJECT_VERSION: \"${BUILD_NUM}\"/" \
        "$PROJECT_YML"
}

# Read current version from project.yml (authoritative source)
if [ -f "$PROJECT_YML" ]; then
    read_versions_from_yml
else
    VERSION="1.0.0"
    BUILD_NUM="1"
fi

if [ "$INCREMENT_BUILD" = true ]; then
    NEW_BUILD_NUM=$((BUILD_NUM + 1))
    echo -e "${YELLOW}Incrementing build number: ${BUILD_NUM} → ${NEW_BUILD_NUM}${NC}"
    BUILD_NUM=$NEW_BUILD_NUM
    # Write new build number back to project.yml so xcodegen stays in sync
    write_versions_to_yml
fi

# Regenerate xcodeproj from (now up-to-date) project.yml
if command -v xcodegen > /dev/null 2>&1; then
    xcodegen generate --quiet 2>/dev/null || xcodegen generate
elif [ -x /opt/homebrew/bin/xcodegen ]; then
    /opt/homebrew/bin/xcodegen generate --quiet 2>/dev/null || /opt/homebrew/bin/xcodegen generate
fi

# ─── Header ───────────────────────────────────────────────────────────────────

echo -e "${BLUE}============================================${NC}"
echo -e "${BLUE}        MIDIKeys Build Script${NC}"
echo -e "${BLUE}============================================${NC}"
echo ""
echo -e "${GREEN}Version: ${VERSION} (Build ${BUILD_NUM})${NC}"
echo -e "${YELLOW}Configuration: ${CONFIGURATION}${NC}"
echo -e "${YELLOW}Build Directory: ${BUILD_DIR}${NC}"
echo ""

# ─── Functions ────────────────────────────────────────────────────────────────

clean_build() {
    echo -e "${YELLOW}Cleaning build directories...${NC}"
    if [ -d "$BUILD_DIR" ]; then
        rm -rf "$BUILD_DIR"
        echo -e "${GREEN}✓ Removed ${BUILD_DIR}${NC}"
    else
        echo -e "${YELLOW}  No build directory to clean${NC}"
    fi
    echo ""
    echo -e "${GREEN}✓ Clean complete${NC}"
}

run_build() {
    echo -e "${BLUE}Building application...${NC}"
    echo ""
    mkdir -p "$DERIVED_DATA_DIR"

    cd "$PROJECT_DIR"
    if xcodebuild build \
        -project "$XCODE_PROJECT" \
        -scheme "$SCHEME" \
        -configuration "$CONFIGURATION" \
        -destination "$DESTINATION" \
        -derivedDataPath "$DERIVED_DATA_DIR" \
        -quiet | $PIPE; then
        echo ""
        echo -e "${GREEN}✓ Build successful${NC}"

        APP_PATH="$DERIVED_DATA_DIR/Build/Products/${CONFIGURATION}/${APP_BUNDLE}"
        if [ -d "$APP_PATH" ]; then
            mkdir -p "$BUILD_DIR"
            cp -r "$APP_PATH" "$BUILD_DIR/"
            echo -e "${GREEN}✓ App bundle → ${BUILD_DIR}/${APP_BUNDLE}${NC}"
        else
            echo -e "${YELLOW}⚠ App bundle not found at expected path${NC}"
        fi
        return 0
    else
        echo ""
        echo -e "${RED}✗ Build failed${NC}"
        return 1
    fi
}

run_install() {
    INSTALL_DIR="$HOME/Applications"
    INSTALL_PATH="$INSTALL_DIR/$APP_BUNDLE"

    echo -e "${BLUE}Installing to ~/Applications/...${NC}"
    mkdir -p "$INSTALL_DIR"

    if pgrep -x "$APP_NAME" > /dev/null 2>&1; then
        echo -e "${YELLOW}Stopping running instance...${NC}"
        killall "$APP_NAME" 2>/dev/null || true
        sleep 1
    fi

    [ -d "$INSTALL_PATH" ] && rm -rf "$INSTALL_PATH"

    if [ -d "$BUILD_DIR/$APP_BUNDLE" ]; then
        cp -r "$BUILD_DIR/$APP_BUNDLE" "$INSTALL_DIR/"
        echo -e "${GREEN}✓ Installed → ${INSTALL_PATH}${NC}"
        echo -e "${BLUE}Launching ${APP_NAME}...${NC}"
        open "$INSTALL_PATH"
        echo -e "${GREEN}✓ ${APP_NAME} launched${NC}"
        return 0
    else
        echo -e "${RED}✗ App bundle not found at ${BUILD_DIR}/${APP_BUNDLE}${NC}"
        return 1
    fi
}

run_notarize() {
    # ── Validate config ──────────────────────────────────────────────────────
    if [ -z "$TEAM_ID" ]; then
        echo -e "${RED}✗ TEAM_ID is not set.${NC}"
        echo "  Add TEAM_ID=XXXXXXXXXX to .build-config or set the environment variable."
        return 1
    fi
    if [ -z "$BUNDLE_ID" ]; then
        echo -e "${RED}✗ BUNDLE_ID is not set.${NC}"
        return 1
    fi

    ARCHIVE_PATH="$ARCHIVES_DIR/${APP_NAME}.xcarchive"
    EXPORT_DIR="$BUILD_DIR/Export"
    DMG_STAGING="$BUILD_DIR/dmg-staging"
    DMG_NAME="${APP_NAME}-${VERSION}-${BUILD_NUM}.dmg"
    DMG_PATH="$BUILD_DIR/$DMG_NAME"

    mkdir -p "$ARCHIVES_DIR" "$EXPORT_DIR"

    # ── 1. Archive ───────────────────────────────────────────────────────────
    echo -e "${BLUE}Archiving...${NC}"
    cd "$PROJECT_DIR"
    xcodebuild archive \
        -project "$XCODE_PROJECT" \
        -scheme "$SCHEME" \
        -configuration Release \
        -destination "generic/platform=macOS" \
        -archivePath "$ARCHIVE_PATH" \
        DEVELOPMENT_TEAM="$TEAM_ID" \
        -quiet | $PIPE
    echo -e "${GREEN}✓ Archive → ${ARCHIVE_PATH}${NC}"

    # ── 2. Export (Developer ID / outside Mac App Store) ────────────────────
    echo -e "${BLUE}Exporting...${NC}"
    EXPORT_PLIST=$(mktemp /tmp/ExportOptions.XXXXXX.plist)
    cat > "$EXPORT_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
    "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>developer-id</string>
    <key>teamID</key>
    <string>${TEAM_ID}</string>
    <key>signingStyle</key>
    <string>automatic</string>
    <key>hardened runtime</key>
    <true/>
    <key>stripSwiftSymbols</key>
    <true/>
</dict>
</plist>
PLIST
    xcodebuild -exportArchive \
        -archivePath "$ARCHIVE_PATH" \
        -exportPath "$EXPORT_DIR" \
        -exportOptionsPlist "$EXPORT_PLIST" \
        -quiet | $PIPE
    rm -f "$EXPORT_PLIST"

    APP_PATH="$EXPORT_DIR/$APP_BUNDLE"
    if [ ! -d "$APP_PATH" ]; then
        echo -e "${RED}✗ Exported app not found at ${APP_PATH}${NC}"
        return 1
    fi
    echo -e "${GREEN}✓ Exported → ${APP_PATH}${NC}"

    # ── 3. Zip and submit for notarization ───────────────────────────────────
    NOTARIZE_ZIP="$BUILD_DIR/${APP_NAME}-notarize.zip"
    echo -e "${BLUE}Submitting for notarization (profile: ${NOTARIZE_PROFILE})...${NC}"
    /usr/bin/ditto -c -k --keepParent "$APP_PATH" "$NOTARIZE_ZIP"

    NOTARIZE_OUTPUT=$(xcrun notarytool submit "$NOTARIZE_ZIP" \
        --keychain-profile "$NOTARIZE_PROFILE" \
        --wait 2>&1)
    echo "$NOTARIZE_OUTPUT"
    rm -f "$NOTARIZE_ZIP"

    NOTARIZE_ID=$(echo "$NOTARIZE_OUTPUT"     | grep -E '^\s+id:' | head -1 | awk '{print $2}')
    NOTARIZE_STATUS=$(echo "$NOTARIZE_OUTPUT" | grep -E '^\s+status:' | tail -1 | awk '{print $2}')

    if [ "$NOTARIZE_STATUS" != "Accepted" ]; then
        echo -e "${RED}✗ Notarization failed (status: ${NOTARIZE_STATUS:-unknown})${NC}"
        if [ -n "$NOTARIZE_ID" ]; then
            echo -e "${YELLOW}Fetching rejection log (id: ${NOTARIZE_ID})...${NC}"
            xcrun notarytool log "$NOTARIZE_ID" \
                --keychain-profile "$NOTARIZE_PROFILE" 2>&1 || true
        fi
        return 1
    fi
    echo -e "${GREEN}✓ Notarization accepted${NC}"

    # ── 4. Staple the .app ───────────────────────────────────────────────────
    echo -e "${BLUE}Stapling...${NC}"
    xcrun stapler staple "$APP_PATH"
    xcrun stapler validate "$APP_PATH"
    echo -e "${GREEN}✓ Stapled${NC}"

    # ── 5. Create DMG from the stapled .app ──────────────────────────────────
    echo -e "${BLUE}Creating DMG...${NC}"
    rm -rf "$DMG_STAGING" && mkdir -p "$DMG_STAGING"
    cp -r "$APP_PATH" "$DMG_STAGING/"
    ln -s /Applications "$DMG_STAGING/Applications"

    [ -f "$DMG_PATH" ] && rm -f "$DMG_PATH"
    hdiutil create \
        -volname "$APP_NAME" \
        -srcfolder "$DMG_STAGING" \
        -ov -format UDZO -fs HFS+ \
        "$DMG_PATH" > /dev/null
    rm -rf "$DMG_STAGING"
    echo -e "${GREEN}✓ DMG → ${DMG_PATH}${NC}"

    # ── Verify ───────────────────────────────────────────────────────────────
    spctl --assess --type open --context context:primary-signature \
        --verbose "$DMG_PATH" 2>&1 | grep -E "accepted|rejected|source" || true
    echo ""
    echo -e "${GREEN}✓ Notarized DMG ready:${NC}"
    echo "  $DMG_PATH  ($(du -h "$DMG_PATH" | cut -f1))"
}

# ─── Main ─────────────────────────────────────────────────────────────────────

clean_build

if [ "$CLEAN_ONLY" = true ]; then
    exit 0
fi

EXIT_CODE=0

if [ "$DO_NOTARIZE" = true ]; then
    # Notarize path: archive → export → DMG → notarize → staple
    if ! run_notarize; then
        EXIT_CODE=1
    fi
else
    # Normal build path
    if [ "$RUN_BUILD" = true ]; then
        if ! run_build; then
            EXIT_CODE=1
        fi
        echo ""
    fi

    if [ "$INSTALL_APP" = true ] && [ $EXIT_CODE -eq 0 ]; then
        if ! run_install; then
            EXIT_CODE=1
        fi
        echo ""
    fi
fi

# ─── Summary ──────────────────────────────────────────────────────────────────

echo -e "${BLUE}============================================${NC}"
if [ $EXIT_CODE -eq 0 ]; then
    echo -e "${GREEN}✓ All operations completed successfully${NC}"
    echo -e "${BLUE}============================================${NC}"
    echo ""

    if [ "$DO_NOTARIZE" = false ] && [ "$RUN_BUILD" = true ] \
       && [ -d "$BUILD_DIR/$APP_BUNDLE" ]; then
        echo -e "${GREEN}App bundle:${NC}"
        echo "  $BUILD_DIR/$APP_BUNDLE"
        echo ""
        if [ "$INSTALL_APP" = false ]; then
            echo -e "${YELLOW}To install:${NC}  ./build.sh --install"
            echo -e "${YELLOW}To notarize:${NC} ./build.sh + --notarize"
            echo ""
        else
            echo -e "${GREEN}Installed and launched from:${NC}"
            echo "  $HOME/Applications/$APP_BUNDLE"
            echo ""
        fi
    fi
else
    echo -e "${RED}✗ Some operations failed${NC}"
    echo -e "${BLUE}============================================${NC}"
fi

exit $EXIT_CODE
