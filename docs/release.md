# Triage releases

## One-time GitHub setup

1. In Triage's **Settings > Environments**, create `release` and `homebrew-tap`. Restrict both to the `main` branch, with no tag deployments.
2. In `release`, set the environment variable `RELEASES_ENABLED=true` to permit public releases.
3. Use a GitHub App installed only on `jmanuelrosa/homebrew-tap`, with **Contents** and **Pull requests** set to **Read and write**. In Triage's `homebrew-tap` environment, set `TAP_APP_CLIENT_ID` as a variable and `TAP_APP_PRIVATE_KEY` as a secret. The App issues a short-lived token for opening PRs; it does not bypass the tap's branch protection. The old `HOMEBREW_TAP_TOKEN` is not used by this workflow.

## Automated 0.x releases

1. Confirm CI passed on `main`, then select **Actions > Release > Run workflow** on `main`. The next version is based on the highest published regular release and the first-parent commits since its tag. A `feat` commit bumps the minor version; other non-breaking commits bump the patch. The workflow stops if there are no new commits or the next version requires notarization. It does not create version-bump commits.
2. The workflow tests and builds a universal app on macOS, scans it with Gitleaks, checks the signatures in the ZIP and mounted DMG, and writes `SHA256SUMS.txt`. A separate job verifies the checksums, tags the exact build commit, and publishes the three files on GitHub.
3. The Homebrew job opens a PR in `jmanuelrosa/homebrew-tap` updating `Casks/triage.rb` to the verified ZIP. Review and merge it to make `brew upgrade --cask triage` pick up the release. The first PR also removes the old quarantine-stripping hook while preserving the cask's other settings.
4. Smoke-test a browser download of the DMG and the Homebrew cask on macOS 13 and current macOS, leaving quarantine intact. The app is ad-hoc signed, not notarized, so macOS may block the first launch. On a test Mac where you trust the build and can launch it, set Triage as the default browser explicitly from its menu and verify a URL routes to the expected browser.

To package locally without publishing, use full Xcode and Gitleaks:

```sh
./Scripts/release.sh --adhoc 0.4.1
```

Find the versioned ZIP, DMG, and `SHA256SUMS.txt` in `build/distribution/`. The version is stamped into the built app, not the source plist.

### Recover a failed run

- If the Homebrew job failed after publication, correct its setup and rerun the failed job. If it is too late to rerun, open a tap PR with the version and ZIP hash from `SHA256SUMS.txt`. Do not republish a release just to update the cask.
- If publishing stopped after creating the tag, check for a draft. Verify that the tag points to the failed run's build commit, and use only that run's verified artifacts to complete publication. If those artifacts have expired, verify that the tag was never published before removing the draft and unused tag and dispatching again. For a broken published release, fix forward rather than replacing assets or moving the tag.

## Notarized releases (1.0 and later)

1. Confirm CI passed on the release commit. Create an annotated version tag locally and use a clean checkout of that tag with full Git history, full Xcode on macOS 14 or later, and Gitleaks installed.
2. Run `security find-identity -v -p codesigning` for the Developer ID Application certificate fingerprint and use `xcrun notarytool store-credentials` to create a Keychain profile. Keep the signing identity and Apple credentials out of GitHub and the repository.

   ```sh
   env DEVELOPER_ID_APPLICATION=FINGERPRINT NOTARY_KEYCHAIN_PROFILE=PROFILE ./Scripts/release.sh --notarized 1.0.0
   ```

3. The script signs with hardened runtime, notarizes and staples the app and DMG, and verifies the packaged copies before generating checksums.
4. Push the exact tag you built from and upload the verified ZIP, DMG, and `SHA256SUMS.txt` to a draft GitHub Release. Download the uploaded assets and compare their SHA-256 digests with the local output. On test Macs running macOS 13 and current macOS, check that a browser download launches without an override and exercise URL routing. Then publish the draft as the latest release.
5. Open a PR in `jmanuelrosa/homebrew-tap` with the new version and ZIP checksum. Test the updated cask and `Scripts/install.sh` against the published notarized ZIP on a test Mac.
