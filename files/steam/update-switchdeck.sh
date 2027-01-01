#!/usr/bin/env bash

# Switchdeck by SildurFX | https://github.com/SildurFX/Switchdeck
# License: GPLv3

set -o pipefail
shopt -s failglob
set -u

echo "Checking for Switchdeck updates.."

STEAMROOT="$HOME/.local/share/Steam"
SWITCHDECK_DIR="$HOME/.local/share/Steam/Switchdeck"

# Check for Switchdeck updates
LAUNCH_SHA_FILE="$SWITCHDECK_DIR/launch-steam.sha"
UPDATE_SHA_FILE="$SWITCHDECK_DIR/update-switchdeck.sha"
LAUNCH_JSON=$(wget -qO- "https://api.github.com/repos/SildurFX/Switchdeck/contents/files/steam/launch-steam.sh?ref=switch1-l4t-ap15th")
UPDATE_JSON=$(wget -qO- "https://api.github.com/repos/SildurFX/Switchdeck/contents/files/steam/update-switchdeck.sh?ref=switch1-l4t-ap15th")
LATEST_LAUNCH_SHA=$(echo "$LAUNCH_JSON" | sed -n 's/.*"sha": "\([^"]*\)".*/\1/p' | head -n 1)
LATEST_UPDATE_SHA=$(echo "$UPDATE_JSON" | sed -n 's/.*"sha": "\([^"]*\)".*/\1/p' | head -n 1)

update_script() {
    local name="$1" sha="$2" sha_file="$3" dest="$STEAMROOT/$1"
    # don't update if API is unreachable or rate limited
    [ -n "$sha" ] || return 0
    [ "$sha" != "$(cat "$sha_file" 2>/dev/null)" ] || [ ! -f "$dest" ] || return 0

    echo "Updating $name.."
    if wget -q --header="Accept: application/vnd.github.v3.raw" -O "$dest.tmp" "https://api.github.com/repos/SildurFX/Switchdeck/contents/files/steam/$name?ref=switch1-l4t-ap15th" \
        && [ -s "$dest.tmp" ] && bash -n "$dest.tmp" && chmod +x "$dest.tmp" && mv -f "$dest.tmp" "$dest"; then
        # only restart if the version was recorded, otherwise it would update again
        echo "$sha" > "$sha_file" && touch "$SWITCHDECK_DIR/.needs_restart"
        sleep 2
    else
        rm -f "$dest.tmp"
        echo "Error: failed to update $name, keeping the current version."
    fi
}

update_script launch-steam.sh "$LATEST_LAUNCH_SHA" "$LAUNCH_SHA_FILE"
update_script update-switchdeck.sh "$LATEST_UPDATE_SHA" "$UPDATE_SHA_FILE"

chmod +x "$STEAMROOT/launch-steam.sh" "$STEAMROOT/update-switchdeck.sh"

# Check for DXVK-All update
DX_DIR="$SWITCHDECK_DIR/DXVK"
VERSION_FILE="$SWITCHDECK_DIR/dxvk_version.txt"
LATEST_JSON=$(wget -qO- "https://api.github.com/repos/SildurFX/dxvk-all-arm64ec/releases/latest")
LATEST_TAG=$(echo "$LATEST_JSON" | sed -n 's/.*"tag_name": "\([^"]*\)".*/\1/p' | head -1)

if [ "$LATEST_TAG" != "$(cat "$VERSION_FILE" 2>/dev/null)" ] || [ ! -d "$DX_DIR" ]; then
    echo "Updating DXVK to $LATEST_TAG.."
    DXVK_URL=$(echo "$LATEST_JSON" | sed -n 's/.*"browser_download_url": "\([^"]*\)".*/\1/p' | head -1)

    # protection fallback
    [ -z "$DXVK_URL" ] && { echo "Error: GitHub API URL empty. Aborting update to protect current installation."; return 1; }

    # Clean up old folders if they exist
    rm -rf "$SWITCHDECK_DIR/x64" "$SWITCHDECK_DIR/x32" "$SWITCHDECK_DIR/arm64ec"
    rm -rf "$DX_DIR" && mkdir -p "$DX_DIR"

    wget -q --show-progress -c -t 5 -O "$DX_DIR/dxvk.tar.gz" "$DXVK_URL"
    tar -xzf "$DX_DIR/dxvk.tar.gz" --directory "$DX_DIR" --strip-components=1
    rm -f "$DX_DIR/dxvk.tar.gz"

    echo "$LATEST_TAG" > "$VERSION_FILE"
    echo "DXVK updated successfully."
fi

# Build migration
if [ ! -f "$SWITCHDECK_DIR/.proton_update1" ]; then
    echo "Old Proton version detected, updating.."
    rm -rf "$STEAMROOT/compatibilitytools.d/Proton 11.0-3 Armv8.0 (FEX)"
fi
# if [ ! -f "$SWITCHDECK_DIR/.cachyos_update1" ]; then
    # echo "Old Proton-CachyOS version detected, updating.."
    # rm -rf "$STEAMROOT/compatibilitytools.d/SD-proton-cachyos-11-*"
# fi

# Check if Proton 11 Arm64 is installed
if [ ! -d "$STEAMROOT/compatibilitytools.d/SD-Proton-11.0-3-(ARMv8.0-FEX)" ]; then
    printf "\nDownloading SD-Proton-11.0-3-(ARMv8.0-FEX)..\n"
    mkdir -p "$STEAMROOT/compatibilitytools.d"

    if wget -q --show-progress -c -t 5 -O "$STEAMROOT/compatibilitytools.d/SD-Proton-11.0-3-(ARMv8.0-FEX).tar.gz" "https://github.com/SildurFX/Switchdeck-Extras/releases/download/Proton-11.0-3-Armv8.0/SD-Proton-11.0-3-ARMv8.0-FEX.tar.gz"; then
        printf "\nExtracting files (this may take a moment)..\n"
        tar -xzf "$STEAMROOT/compatibilitytools.d/SD-Proton-11.0-3-(ARMv8.0-FEX).tar.gz" --directory "$STEAMROOT/compatibilitytools.d"
        rm -f "$STEAMROOT/compatibilitytools.d/SD-Proton-11.0-3-(ARMv8.0-FEX).tar.gz"
        touch "$SWITCHDECK_DIR/.proton_update1"
        printf "\nSD-Proton-11.0-3-(ARMv8.0-FEX) successfully installed.\n"
    else
        printf "\nError: Failed to download SD-Proton-11.0-3-(ARMv8.0-FEX).\n"
        exit 1
    fi
fi

# Check if Proton-CachyOS Arm64 is installed
if [ ! -d "$STEAMROOT/compatibilitytools.d/SD-Proton-cachyos-11.0-20261204-(ARMv8.0-FEX)" ]; then
    printf "\nDownloading SD-Proton-cachyos-11.0-20261204-(ARMv8.0-FEX)..\n"
    mkdir -p "$STEAMROOT/compatibilitytools.d"

    if wget -q --show-progress -c -t 5 -O "$STEAMROOT/compatibilitytools.d/SD-Proton-cachyos-11.0-20261204-(ARMv8.0-FEX).tar.gz" "https://github.com/SildurFX/Switchdeck-Extras/releases/download/Proton-11.0-3-Armv8.0/SD-Proton-cachyos-11.0-20261204-ARMv8.0-FEX.tar.gz"; then
        printf "\nExtracting files (this may take a moment)..\n"
        tar -xzf "$STEAMROOT/compatibilitytools.d/SD-Proton-cachyos-11.0-20261204-(ARMv8.0-FEX).tar.gz" --directory "$STEAMROOT/compatibilitytools.d"
        rm -f "$STEAMROOT/compatibilitytools.d/SD-Proton-cachyos-11.0-20261204-(ARMv8.0-FEX).tar.gz"
        touch "$SWITCHDECK_DIR/.cachyos_update1"
        printf "\nSD-Proton-cachyos-11.0-20261204-(ARMv8.0-FEX) successfully installed.\n"
    else
        printf "\nError: Failed to download SD-Proton-cachyos-11.0-20261204-(ARMv8.0-FEX).\n"
        exit 1
    fi
fi