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
LAUNCH_JSON=$(wget -qO- "https://api.github.com/repos/SildurFX/Switchdeck/contents/files/steam/launch-steam.sh?ref=main")
UPDATE_JSON=$(wget -qO- "https://api.github.com/repos/SildurFX/Switchdeck/contents/files/steam/update-switchdeck.sh?ref=main")
LATEST_LAUNCH_SHA=$(echo "$LAUNCH_JSON" | sed -n 's/.*"sha": "\([^"]*\)".*/\1/p' | head -n 1)
LATEST_UPDATE_SHA=$(echo "$UPDATE_JSON" | sed -n 's/.*"sha": "\([^"]*\)".*/\1/p' | head -n 1)

update_script() {
    local name="$1" sha="$2" sha_file="$3" dest="$STEAMROOT/$1"
    # don't update if API is unreachable or rate limited
    [ -n "$sha" ] || return 0
    [ "$sha" != "$(cat "$sha_file" 2>/dev/null)" ] || [ ! -f "$dest" ] || return 0

    echo "Updating $name.."
    if wget -q --header="Accept: application/vnd.github.v3.raw" -O "$dest.tmp" "https://api.github.com/repos/SildurFX/Switchdeck/contents/files/steam/$name?ref=main" \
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

# Check for DXVK-Sarek update
DX_DIR="$SWITCHDECK_DIR/DXVK"
VERSION_FILE="$SWITCHDECK_DIR/dxvk-sarek_version.txt"
LATEST_JSON=$(wget -qO- "https://api.github.com/repos/pythonlover02/DXVK-Sarek/releases/latest")
LATEST_TAG=$(echo "$LATEST_JSON" | sed -n 's/.*"tag_name": "\([^"]*\)".*/\1/p' | head -1)

if [ "$LATEST_TAG" != "$(cat "$VERSION_FILE" 2>/dev/null)" ] || [ ! -d "$DX_DIR" ]; then
    echo "Updating DXVK-Sarek to $LATEST_TAG.."
    DXVK_URL=$(echo "$LATEST_JSON" | sed -n 's/.*"browser_download_url": "\([^"]*\)".*/\1/p' | head -1)

    # protection fallback
    [ -z "$DXVK_URL" ] && { echo "Error: GitHub API URL empty. Aborting update to protect current installation."; return 1; }

    # Clean up old folders if they exist
    rm -rf "$SWITCHDECK_DIR/x64" "$SWITCHDECK_DIR/x32"
    rm -rf "$DX_DIR" && mkdir -p "$DX_DIR"

    wget -q --show-progress -c -t 5 -O "$DX_DIR/dxvk-sarek.tar.gz" "$DXVK_URL"
    tar -xzf "$DX_DIR/dxvk-sarek.tar.gz" --directory "$DX_DIR" --strip-components=1
    rm -f "$DX_DIR/dxvk-sarek.tar.gz"

    echo "$LATEST_TAG" > "$VERSION_FILE"
    echo "DXVK-Sarek updated successfully."
fi

# Check if VKD3D is installed
VK_DIR="$SWITCHDECK_DIR/VKD3D"
VK_URL="https://github.com/HansKristian-Work/vkd3d-proton/releases/download/v2.3.1/vkd3d-proton-2.3.1.tar.zst"

if [ ! -d "$VK_DIR" ]; then
    echo "Missing VKD3D folder. Downloading.."
    mkdir -p "$VK_DIR"

    # Check if zstd is missing
    command -v zstd >/dev/null || { echo "zstd is missing. Installing dependency.. (Requires sudo)"; [ -f /etc/fedora-release ] && sudo dnf install zstd -y || sudo apt-get install zstd -y; }

    wget -q --show-progress -c -t 5 -O "$VK_DIR/vkd3d.tar.zst" "$VK_URL"
    tar -xf "$VK_DIR/vkd3d.tar.zst" --directory "$VK_DIR" --strip-components=1
    rm -f "$VK_DIR/vkd3d.tar.zst"
    
    echo "VKD3D added successfully."
fi

# FEX Build migration
if [ ! -f "$SWITCHDECK_DIR/.fex_update2" ]; then
    echo "Old FEX version detected, updating.."
    rm -rf "$STEAMROOT/compatibilitytools.d/Proton 11.0-1 Armv8.0 (FEX)"
fi

# Check if Proton 11 Arm64 is installed
if [ ! -d "$STEAMROOT/compatibilitytools.d/Proton 11.0-2e Armv8.0 (FEX)" ]; then
    echo "Downloading Proton 11.0-2e Armv8.0 (FEX).."
    mkdir -p "$STEAMROOT/compatibilitytools.d"

    if wget -q --show-progress -c -t 5 -O "$STEAMROOT/compatibilitytools.d/Proton.11.0-2e.Armv8.0.FEX.tar.gz" "https://github.com/SildurFX/Switchdeck-Extras/releases/download/Proton-11.0-2e-Armv8.0/Proton.11.0-2e.Armv8.0.FEX.tar.gz"; then
        echo "Extracting files (this may take a moment).."
        tar -xzf "$STEAMROOT/compatibilitytools.d/Proton.11.0-2e.Armv8.0.FEX.tar.gz" --directory "$STEAMROOT/compatibilitytools.d"
        rm -f "$STEAMROOT/compatibilitytools.d/Proton.11.0-2e.Armv8.0.FEX.tar.gz"

        touch "$SWITCHDECK_DIR/.fex_update2"
        echo "Proton 11.0-2e Armv8.0 (FEX) successfully installed."
    else
        echo "Error: Failed to download Proton 11.0-2e Armv8.0 (FEX)."
        exit 1
    fi
fi