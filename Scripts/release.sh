#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

usage() {
    printf 'Usage: %s --adhoc 0.MINOR.PATCH | --notarized MAJOR.MINOR.PATCH\n' "$0" >&2
    exit 2
}

[[ $# -eq 2 ]] || usage
mode="$1"
version="$2"
case "$mode" in
    --adhoc)
        [[ "$version" =~ ^0\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || usage
        ;;
    --notarized)
        [[ "$version" =~ ^[1-9][0-9]*\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || usage
        if [[ -n "$(git status --porcelain)" ]] ||
            ! tag_commit=$(git rev-parse --verify "refs/tags/v${version}^{commit}") ||
            [[ "$tag_commit" != "$(git rev-parse HEAD)" ]]; then
            printf 'Build a notarized release from a clean checkout of v%s.\n' "$version" >&2
            exit 1
        fi
        : "${DEVELOPER_ID_APPLICATION:?Set DEVELOPER_ID_APPLICATION to the Developer ID Application certificate fingerprint}"
        : "${NOTARY_KEYCHAIN_PROFILE:?Set NOTARY_KEYCHAIN_PROFILE to a saved notarytool profile}"
        if ! security find-identity -v -p codesigning | awk -v id="$DEVELOPER_ID_APPLICATION" '
            $2 == id && /"Developer ID Application: / { found = 1 }
            END { exit !found }
        '; then
            printf 'No valid Developer ID Application identity matches the specified fingerprint.\n' >&2
            exit 1
        fi
        ;;
    *) usage ;;
esac

if ! command -v gitleaks >/dev/null; then
    printf 'Install Gitleaks before packaging a release.\n' >&2
    exit 1
fi

build_number=$(git rev-list --first-parent --count HEAD)
UNIVERSAL=1 TRIAGE_RELEASE_VERSION="$version" TRIAGE_BUILD_NUMBER="$build_number" ./Scripts/build.sh release
archs=" $(lipo -archs Triage.app/Contents/MacOS/triage) "
if [[ "$archs" != *' arm64 '* || "$archs" != *' x86_64 '* ]]; then
    printf 'Expected a universal build, found:%s\n' "$archs" >&2
    exit 1
fi

stage=$(mktemp -d)
mount="$stage/mount"
mounted=false
cleanup() {
    if [[ "$mounted" == true ]]; then
        hdiutil detach "$mount" || return
    fi
    rm -rf "$stage"
}
trap cleanup EXIT

app="$stage/image/Triage.app"
archive="Triage-$version.zip"
image="Triage-$version.dmg"
mkdir "$stage/image" "$mount"
ditto Triage.app "$app"
if [[ "$mode" == --notarized ]]; then
    codesign --force --sign "$DEVELOPER_ID_APPLICATION" --options runtime --timestamp "$app"
fi
codesign --verify --deep --strict "$app"
gitleaks dir --redact=100 "$app"

if [[ "$mode" == --notarized ]]; then
    ditto -c -k --keepParent "$app" "$stage/notary-submission.zip"
    xcrun notarytool submit "$stage/notary-submission.zip" --keychain-profile "$NOTARY_KEYCHAIN_PROFILE" --wait
    xcrun stapler staple "$app"
fi

ditto -c -k --keepParent "$app" "$stage/$archive"
ditto -x -k "$stage/$archive" "$stage/check"
codesign --verify --deep --strict "$stage/check/Triage.app"
if [[ "$mode" == --notarized ]]; then
    xcrun stapler validate "$stage/check/Triage.app"
    syspolicy_check distribution "$stage/check/Triage.app"
fi

ln -s /Applications "$stage/image/Applications"
# Copy-backed images avoid the Finder metadata that can invalidate the app signature.
hdiutil create -srcfolder "$stage/image" -fs APFS -format UDZO -volname "Triage $version" "$stage/$image"
if [[ "$mode" == --notarized ]]; then
    codesign --sign "$DEVELOPER_ID_APPLICATION" --timestamp "$stage/$image"
    xcrun notarytool submit "$stage/$image" --keychain-profile "$NOTARY_KEYCHAIN_PROFILE" --wait
    xcrun stapler staple "$stage/$image"
    xcrun stapler validate "$stage/$image"
    codesign --verify --strict "$stage/$image"
fi
hdiutil verify "$stage/$image"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$stage/$image"
mounted=true
codesign --verify --deep --strict "$mount/Triage.app"
test "$(readlink "$mount/Applications")" = /Applications
hdiutil detach "$mount"
mounted=false

(cd "$stage" && shasum -a 256 "$archive" "$image" > SHA256SUMS.txt)
mkdir -p build/distribution
mv "$stage/$archive" "$stage/$image" "$stage/SHA256SUMS.txt" build/distribution/
printf '\nRelease files: build/distribution/\n'
