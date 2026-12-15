# Security policy

## Why this file matters

Triage runs as the system default browser handler. Every URL you click on macOS passes through it before being routed. That position implies a meaningful trust boundary — a vulnerability here could:

- Exfiltrate the URLs (and source apps) the user clicks
- Redirect the user to a phishing/malicious origin instead of the intended browser
- Persist arbitrary code via tampering with `~/.config/triage/config.yaml` or the bundle on disk

We take reports in this area seriously, including for beta releases.

## Supported versions

Only the **latest released version** receives security fixes. There is no LTS branch.

| Version    | Supported          |
| ---------- | ------------------ |
| Latest tag | ✅                  |
| Older tags | ❌                  |

## Reporting a vulnerability

**Please do not open a public GitHub issue for security reports.**

Use [GitHub Security Advisories](https://github.com/jmanuelrosa/triage/security/advisories/new) — the *Report a vulnerability* button on the *Security* tab. That gives us a private channel to triage and coordinate disclosure.

If GitHub Security Advisories isn't an option for you, email **josemanuel.rosamoncayo+github@gmail.com** with `[triage security]` in the subject line.

In the report, please include:

- A clear description of the issue and what an attacker could do with it
- Reproduction steps (or a proof-of-concept)
- Triage version (`Triage.app/Contents/Info.plist` → `CFBundleShortVersionString`)
- macOS version and architecture
- Whether the vulnerability is in the binary, the build pipeline, or in a dependency

## Disclosure timeline

- **Acknowledgement**: within 5 business days of receiving the report.
- **Triage decision**: within 14 days — confirm, reject, or request more info.
- **Fix release**: depends on severity. Critical issues aim for a release within 30 days; lower severity may bundle with the next planned release.
- **Public disclosure**: 90 days after the report or 7 days after a fix is released, whichever comes first. We coordinate with reporters who need a different timeline.

We don't currently run a bug bounty. If you'd like attribution, mention that in the report and you'll be credited in the release notes.

## Out of scope

Reports about the following will be closed without action:

- **Expected macOS Gatekeeper warnings or blocks on 0.x downloads.** Public 0.x ZIP and DMG builds are ad-hoc signed and not notarized. Leave quarantine intact.
- **Path traversal in `~/.config/triage/config.yaml`.** This file is user-authored and trusted by definition.
- **Generic missing-hardening reports** (no PIE, no stack canaries, etc.) without a concrete exploit.
- **Issues in third-party browsers Triage launches.** Report those upstream (Chrome, Helium, etc.).

## Supply chain

Triage has a small dependency surface (Yams for the app; Astro + Tailwind for the landing site), but supply-chain compromise is still the most likely route to a malicious release. The following run continuously against this repo:

- **[Socket](https://socket.dev/)** — GitHub App that inspects every PR touching `web/package.json` / `bun.lock` and flags risky package behavior (install scripts, network access, obfuscated code, typosquats, sudden maintainer changes). Reports land as PR comments; high-risk findings block merge until reviewed.
- **Dependabot security alerts** — enabled for Swift, npm, and GitHub Actions ecosystems (see `.github/dependabot.yml`). Version-bump PRs are intentionally disabled (`open-pull-requests-limit: 0`); only CVE-driven alerts surface, which we triage manually.
- **GitLeaks** — runs on every push and PR in `.github/workflows/ci.yml`, regardless of which paths changed. Gates merges on any committed secret.

If you spot a malicious dependency or a Socket/Dependabot alert that we appear to have missed, please report it via the private channel above rather than opening a public issue.

## Hardening checklist (for our reference)

Releases starting at 1.0 require Apple Developer ID signing and notarization. The terminal installer refuses to replace an app unless Gatekeeper accepts the extracted bundle as a notarized Developer ID app.

Other hardening items may not all ship in v1:

- [ ] Reproducible builds (deterministic timestamps in the bundle)
- [ ] Sparkle EdDSA-signed update channel
- [ ] Sandboxed config parsing (currently runs in-process)
