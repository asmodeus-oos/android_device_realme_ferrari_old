#!/bin/bash
#
# Apply UDFPS framework patches to frameworks/base
#
# Usage: Run from your LineageOS source root after repo sync
#   bash device/realme/ferrari/patches/apply-patches.sh
#
# These patches fix the full-screen brightness spike when pressing the
# under-display fingerprint sensor on lockscreen and AOD.
#

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PATCHES_DIR="$SCRIPT_DIR/frameworks-base"
TARGET_DIR="frameworks/base"

if [ ! -d "$TARGET_DIR" ]; then
    echo "ERROR: Run this script from the LineageOS source root"
    echo "  Expected: $TARGET_DIR to exist"
    exit 1
fi

echo "=== Applying UDFPS framework patches to $TARGET_DIR ==="

cd "$TARGET_DIR"

applied=0
skipped=0

for patch in "$PATCHES_DIR"/*.patch; do
    patch_name="$(basename "$patch")"

    # Check if already applied by testing reverse application
    if git apply --reverse --check "$patch" 2>/dev/null; then
        echo "  SKIP (already applied): $patch_name"
        skipped=$((skipped + 1))
        continue
    fi

    echo "  APPLYING: $patch_name"
    git am --3way "$patch"
    applied=$((applied + 1))
done

echo ""
echo "=== Done: $applied applied, $skipped skipped ==="
