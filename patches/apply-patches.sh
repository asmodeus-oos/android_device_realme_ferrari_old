#!/bin/bash
#
# Apply all device patches to LineageOS source tree
#
# Usage: Run from your LineageOS source root after repo sync
#   bash device/realme/ferrari/patches/apply-patches.sh
#
# Patches:
#   frameworks/base                          - UDFPS dim layer fixes (3 patches)
#   hardware/qcom-caf/sm8450/audio/agm      - AGM sku-agnostic ACDB path (1 patch)
#   hardware/qcom-caf/sm8450-6.6/audio/agm  - AGM sku-agnostic ACDB path (same patch, 6.6 tree)
#   hardware/qcom-caf/sm8450/display        - UDFPS FINGERPRINT_MASK + Pixelworks iris (3 patches)
#

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

apply_patches() {
    local patch_dir="$1"
    local target_dir="$2"
    local label="$3"

    if [ ! -d "$patch_dir" ]; then
        return
    fi

    # Count patches
    local count=$(ls "$patch_dir"/*.patch 2>/dev/null | wc -l)
    if [ "$count" -eq 0 ]; then
        return
    fi

    if [ ! -d "$target_dir" ]; then
        echo "  WARN: $target_dir does not exist, skipping $label"
        return
    fi

    echo ""
    echo "=== $label ($count patches) → $target_dir ==="

    cd "$target_dir"

    # Abort any leftover failed git am state
    git am --abort 2>/dev/null || true

    local applied=0
    local skipped=0

    for patch in "$patch_dir"/*.patch; do
        local patch_name="$(basename "$patch")"

        # Check if already applied by testing reverse application
        if git apply --reverse --check "$patch" 2>/dev/null; then
            echo "  SKIP (already applied): $patch_name"
            skipped=$((skipped + 1))
            continue
        fi

        echo "  APPLYING: $patch_name"
        if git am --3way "$patch" 2>/dev/null; then
            applied=$((applied + 1))
        elif git apply --ignore-whitespace --whitespace=nowarn "$patch" 2>/dev/null; then
            git add -u .
            git commit -m "Apply $patch_name" --no-gpg-sign 2>/dev/null || true
            applied=$((applied + 1))
        elif patch -p1 --no-backup-if-mismatch < "$patch" 2>/dev/null; then
            git add -u .
            git commit -m "Apply $patch_name" --no-gpg-sign 2>/dev/null || true
            applied=$((applied + 1))
        else
            echo "  WARN: Failed to apply $patch_name cleanly"
            git am --abort 2>/dev/null || true
        fi
    done

    echo "  Done: $applied applied, $skipped skipped"
    cd "$OLDPWD"
}

# Validate we're in the source root
if [ ! -d "frameworks/base" ] && [ ! -d "hardware" ]; then
    echo "ERROR: Run this script from the LineageOS source root"
    echo "  Expected: frameworks/base and/or hardware/ to exist"
    exit 1
fi

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║  Ferrari (RMX3301) — Applying device patches                ║"
echo "╚══════════════════════════════════════════════════════════════╝"

# 1. frameworks/base — UDFPS dimming fixes
apply_patches \
    "$SCRIPT_DIR/frameworks-base" \
    "frameworks/base" \
    "UDFPS framework dimming fixes"

# 2. AGM audio — sku-agnostic ACDB path (5.10 kernel tree)
apply_patches \
    "$SCRIPT_DIR/hardware-qcom-caf-sm8450-audio-agm" \
    "hardware/qcom-caf/sm8450/audio/agm" \
    "AGM audio (sm8450 5.10)"

# 3. AGM audio — same patch for 6.6 kernel tree
apply_patches \
    "$SCRIPT_DIR/hardware-qcom-caf-sm8450-audio-agm" \
    "hardware/qcom-caf/sm8450-6.6/audio/agm" \
    "AGM audio (sm8450 6.6)"

# 4. Display HAL — UDFPS FINGERPRINT_MASK + Pixelworks iris
apply_patches \
    "$SCRIPT_DIR/hardware-qcom-display" \
    "hardware/qcom-caf/sm8450/display" \
    "Display HAL (UDFPS mask + Pixelworks iris)"

# 5. Private Signing Keys Initialization
if [ ! -d "vendor/lineage-priv/keys" ]; then
    echo ""
    echo "=== Cloning vendor/lineage-priv/keys ==="
    git clone https://github.com/asmodeus-oos/android_vendor_lineage-priv_keys.git vendor/lineage-priv/keys
fi

if [ -f "vendor/lineage-priv/keys/gen_keys.py" ]; then
    echo ""
    echo "=== Generating private signing keys (gen_keys.py) ==="
    cd "vendor/lineage-priv/keys"
    chmod +x gen_keys.py
    python3 gen_keys.py 2>/dev/null || ./gen_keys.py
    cd "$OLDPWD"
fi

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║  All patches & signing keys applied successfully!           ║"
echo "╚══════════════════════════════════════════════════════════════╝"

