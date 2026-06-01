#!/bin/bash

# Xcode Build Phase Script for MIDIKeys
# This script should be added as a "Run Script" build phase in Xcode
# It uses Xcode environment variables to generate version and build info files

set -e

echo "Creating version and build info files using Xcode variables..."

# Get the Resources directory in the built app bundle
RESOURCES_DIR="${BUILT_PRODUCTS_DIR}/${PRODUCT_NAME}.app/Contents/Resources"

# Ensure Resources directory exists
if [ ! -d "$RESOURCES_DIR" ]; then
    echo "Error: Resources directory not found at $RESOURCES_DIR"
    exit 1
fi

# Create version.txt using Xcode variables
VERSION_FILE="$RESOURCES_DIR/version.txt"
echo "${MARKETING_VERSION}" > "$VERSION_FILE"
echo "✓ Created version.txt: ${MARKETING_VERSION}"

# Create buildtime.txt with current timestamp
BUILDTIME_FILE="$RESOURCES_DIR/buildtime.txt"
date '+%Y-%m-%d %H:%M' > "$BUILDTIME_FILE"
echo "✓ Created buildtime.txt: $(cat "$BUILDTIME_FILE")"

# Create buildinfo.txt with comprehensive build information
BUILDINFO_FILE="$RESOURCES_DIR/buildinfo.txt"
cat > "$BUILDINFO_FILE" << EOF
Product Name: ${PRODUCT_NAME}
Bundle Identifier: ${PRODUCT_BUNDLE_IDENTIFIER}
Marketing Version: ${MARKETING_VERSION}
Build Version: ${CURRENT_PROJECT_VERSION}
Configuration: ${CONFIGURATION}
Platform: ${PLATFORM_NAME}
SDK: ${SDK_NAME}
Target Architecture: ${ARCHS}
Build Date: $(date '+%Y-%m-%d %H:%M:%S %Z')
Build User: ${USER}
Build Host: $(hostname)
Xcode Version: ${XCODE_VERSION_ACTUAL}
Swift Version: ${SWIFT_VERSION}
Min Deployment Target: ${MACOSX_DEPLOYMENT_TARGET}
EOF

echo "✓ Created buildinfo.txt with comprehensive build information"

# Log the created files
echo ""
echo "Build script completed successfully!"
echo "Files created in: $RESOURCES_DIR"
echo "- version.txt (${MARKETING_VERSION})"
echo "- buildtime.txt ($(cat "$BUILDTIME_FILE"))"
echo "- buildinfo.txt (comprehensive build info)"
