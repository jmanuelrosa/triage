#!/usr/bin/env bash
# Installs the latest GitHub release if it is 1.0 or later and Gatekeeper
# confirms that the extracted app is Developer ID signed and notarized.

set -euo pipefail

REPO="jmanuelrosa/triage"
APP_NAME="Triage.app"
INSTALL_DIR="/Applications"

# macOS-only.
if [ "$(uname -s)" != "Darwin" ]; then
    echo "✗ Triage is macOS-only. Detected: $(uname -s)"
    exit 1
fi

echo "→ Fetching latest Triage release metadata…"
release_json=$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest")

if ! tag=$(printf '%s' "$release_json" | /usr/bin/plutil -extract tag_name raw -expect string -o - -); then
    echo "✗ Could not read the latest release tag." >&2
    exit 1
fi

version="${tag#v}"
if ! [[ "$version" =~ ^[1-9][0-9]*\.[0-9]+\.[0-9]+$ ]]; then
    echo "✗ The terminal installer requires a Developer ID signed and notarized release (1.0 or later). Latest release: ${tag}." >&2
    echo "  Download in your browser: https://github.com/${REPO}/releases/latest" >&2
    echo "  Or use Homebrew once the tap's cask leaves quarantine intact." >&2
    exit 1
fi

if [ ! -w "${INSTALL_DIR}" ]; then
    echo "✗ ${INSTALL_DIR} is not writable. Run the installer from an account that can write to it." >&2
    exit 1
fi

asset_url=$(printf '%s\n' "$release_json" \
    | grep -o '"browser_download_url": *"https://[^"]*\.zip"' \
    | sed -n '1s/.*"\(https[^"]*\)"/\1/p') || true

if [ -z "$asset_url" ]; then
    echo "✗ Could not find a .zip asset in the latest release."
    echo "  Check https://github.com/${REPO}/releases"
    exit 1
fi

echo "→ Latest release: ${tag}"

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

echo "→ Downloading ${asset_url##*/}…"
curl -fsSL --progress-bar "$asset_url" -o "$tmpdir/Triage.zip"

echo "→ Unpacking…"
ditto -x -k "$tmpdir/Triage.zip" "$tmpdir"

if [ ! -d "$tmpdir/${APP_NAME}" ]; then
    echo "✗ Archive did not contain ${APP_NAME}. Aborting."
    exit 1
fi

echo "→ Checking Gatekeeper assessment…"
if ! assessment=$(LC_ALL=C /usr/sbin/spctl --assess --type execute --verbose "$tmpdir/${APP_NAME}" 2>&1) \
    || ! grep -Fxq 'source=Notarized Developer ID' <<< "$assessment"; then
    echo "✗ ${APP_NAME} did not pass Gatekeeper as a notarized Developer ID app. Aborting." >&2
    printf '%s\n' "$assessment" >&2
    exit 1
fi

if [ -d "${INSTALL_DIR}/${APP_NAME}" ]; then
    echo "→ Replacing existing ${INSTALL_DIR}/${APP_NAME}…"
    rm -rf "${INSTALL_DIR:?}/${APP_NAME:?}"
fi
cp -R "$tmpdir/${APP_NAME}" "${INSTALL_DIR}/"

echo "→ Registering with LaunchServices…"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
    -f "${INSTALL_DIR}/${APP_NAME}"

echo "→ Launching Triage…"
open "${INSTALL_DIR}/${APP_NAME}"

cat <<EOF

✓ Installed Triage ${tag}.

  Next:
    1. Set Triage as your default browser:
       System Settings → Desktop & Dock → Default web browser → Triage
    2. Click the Triage icon in the menu bar (top-right) → Open Config File
       to start writing rules. See:
       https://github.com/${REPO}#%EF%B8%8F-configuration

EOF
