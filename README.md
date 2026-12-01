# Triage

> A native macOS menu-bar app that silently routes every clicked link to the right browser — and the right Chrome profile — based on rules you write in a YAML file.

No picker. No dock icon. No Node runtime. ~500 lines of Swift, single-digit MB of RAM at rest.

---

## 🌟 Highlights

- **Rule-based, never asks.** Routes by URL host, path, source app, Slack workspace, or terminal cwd — first-match-wins. You write the rules once; Triage just obeys.
- **First-class Chrome profile support.** Use friendly names in YAML (`"Work [Dev]"`), or internal names such as `Profile 4` if you do not want to grant Application Data access.
- **Native, lightweight, invisible.** Pure Swift, no Node/Electron. Status-bar item only — no dock icon, no main window. Sleeping process at rest.
- **Live config reload.** Edit `~/.config/triage/config.yaml`; Triage picks up the change on save. Broken YAML pops a modal alert and writes a plain-text log so you know.
- **Source-app aware.** Match by the app the link came from (`Slack`, `WhatsApp`, …) — useful for "every work-Slack link goes to the work browser, regardless of URL."
- **Silent fallback.** URLs that match no rule open in whatever your previous default browser was at first launch (captured automatically). Configurable via the menu bar.

## ℹ️ Overview

If you use more than one browser — or one browser with multiple profiles — you've felt this: macOS routes every clicked link to the *system default browser*, ignoring where the link came from or where it points. A work Slack link opens in your personal browser. A `github.com/your-employer/...` URL opens in the wrong Chrome profile. You re-route by hand, dozens of times a day.

**Triage** is a small, opinionated macOS background app that fixes this. Set it as your default browser, write a YAML config describing where links *should* go, and forget it. From then on, every clicked link gets routed deterministically:

```
Slack click → kAEGetURL → Triage → match rules → open -na <browser> --args --profile-directory=<profile> <url>
```

The whole thing runs as a status-bar accessory app. It wakes up when a URL arrives, evaluates rules, shells out to the right browser, and goes back to sleep.

## 🆚 How it compares

There are several good tools in this space. Triage exists to fill a specific niche the others don't quite hit:

| Tool                         | Asks before opening?  | Native?            | Chrome profiles? | Cost  | Niche                                                     |
| ---------------------------- | --------------------- | ------------------ | ---------------- | ----- | --------------------------------------------------------- |
| **Triage**                   | ❌ No, rules only      | ✅ Swift            | ✅ First-class    | Free  | Silent rule-based routing, YAML-configured                |
| [Velja][velja]               | ✅ Picker by default   | ✅ Swift            | ⚠️ Limited       | Freemium (Pro upgrade)  | When you *want* to be asked occasionally — rule routing is a Pro feature |
| [Browserosaurus][browserosaurus] | ✅ Picker          | ⚠️ Electron         | ❌                | Free  | Picker-first, cross-platform-ish                          |
| [Finicky][finicky]           | ❌ Rules only          | ✅ Swift + JSCore   | ✅                | Free  | Rule-based, native — but you write rules in JavaScript    |
| [Choosy][choosy]             | Configurable          | ✅                  | ✅                | $12   | Rule-based, native, GUI-configured, paid                  |

[velja]: https://sindresorhus.com/velja
[browserosaurus]: https://browserosaurus.com/
[finicky]: https://github.com/johnste/finicky
[choosy]: https://www.choosyosx.com/

In short: if you want a picker, use Browserosaurus (free) or Velja (free with paid Pro). If you'd rather write rules in JavaScript, Finicky is excellent. If you'll pay for a polished GUI, use Choosy. If you want a tiny native binary you configure in YAML and never see again, that's Triage.

## 🚀 Usage

A minimal config looks like this:

```yaml
browsers:
  personal:
    bundle_id: net.imput.helium
  work_general:
    bundle_id: com.google.Chrome
    profile: "Work"          # human-readable Chrome profile name
  work_dev:
    bundle_id: com.google.Chrome
    profile: "Work [Dev]"

rules:
  # All work domains go to the dev Chrome profile
  - host: "*.example.com"
    browser: work_dev

  # Specific GitHub orgs go to specific places
  - host: github.com
    path: "/work-org/*"
    browser: work_general

  # Anything Slack opens, regardless of URL, goes to the work browser
  - source_app: Slack
    browser: work_general

  # Links clicked in a specific Slack workspace, matched by domain, name, or ID.
  # Place these above any broader `source_app: Slack` rule.
  - slack_workspace: acme
    browser: work_dev

  # Anything opened from a work checkout (terminal commands, `npm run dev`,
  # `gh pr view -w`, …) goes to the work browser.
  - cwd: "~/Developer/work/*"
    browser: work_dev
```

Match rules:

- First matching rule wins, top-down.
- `host`, `path`, `source_app`, `slack_workspace`, and `cwd` are all optional. Missing field = match anything.
- `host` and `path` support `*` glob (case-insensitive, anchored both ends).
- `source_app` matches against either the bundle ID (`com.tinyspeck.slackmacgap`) or the app's display name (`Slack`).
- `cwd` matches the working directory the URL was opened from. Works for terminal commands (`open <url>`, `gh pr view -w`, …) and for dev-server auto-opens of loopback URLs (`npm run dev` → `http://localhost:3000/`). Recognised as loopback: `localhost`, `127.0.0.1`, `::1`, plus anything ending in `.local`, `.localhost`, or `.test`. For bare `/etc/hosts` aliases like `my-test-app`, add them to the optional `loopback_aliases:` field at the top of the config — see [`config.example.yaml`](./config.example.yaml).
- `slack_workspace` matches the Slack workspace that was on screen when you clicked, against its domain (`acme` from `acme.slack.com`), display name, or team ID, with `*` glob support. Triage reads the selection from Slack's `storage/root-state.json`, only for links coming from Slack and only when a rule uses this field. That file is Slack internals, so a Slack update can break it; when the workspace can't be read, `slack_workspace` rules don't match and the link falls through to the next rule.
- A rule with no `host`/`path`/`source_app`/`slack_workspace`/`cwd` is a valid catch-all.

### Chrome profile access

Friendly Chrome profile names require Triage to read Chrome's local profile index at `~/Library/Application Support/Google/Chrome/Local State`.
macOS may ask you to allow Triage access to Application Data.
Triage uses only profile display names and directory identifiers, not browsing history, cookies, passwords, or page content.
Allow it in *System Settings → Privacy & Security → Files & Folders* or *Files & Settings*.
If you prefer not to grant access, set `profile:` to Chrome's internal directory name, such as `Default` or `Profile 4`.

A live, fuller example with Chrome multi-profile is at [`config.example.yaml`](./config.example.yaml).

## ⬇️ Installation

> **Beta — unsigned builds.** Triage is not yet code-signed with an Apple Developer ID, so Gatekeeper would normally refuse to launch it. The Homebrew Cask and `install.sh` paths strip the quarantine attribute automatically. If you download the DMG directly, you'll need to right-click the app and choose *Open* the first time.

Requires macOS 13 or later. Universal binary — runs on both Apple Silicon and Intel.

### Option 1: Homebrew (recommended)

```sh
brew install --cask jmanuelrosa/tap/triage
```

Updates ride the same channel: `brew upgrade --cask triage` once a new release is out.

### Option 2: curl | bash

```sh
curl -fsSL https://raw.githubusercontent.com/jmanuelrosa/triage/main/Scripts/install.sh | bash
```

This script downloads the latest release ZIP, copies `Triage.app` to `/Applications`, strips the Gatekeeper quarantine, registers with LaunchServices, and launches the app. Inspect it before running if you'd like:

```sh
curl -fsSL https://raw.githubusercontent.com/jmanuelrosa/triage/main/Scripts/install.sh -o install.sh
less install.sh
bash install.sh
```

### Option 3: DMG download

1. Download `Triage-<version>.dmg` from the [latest release](https://github.com/jmanuelrosa/triage/releases/latest).
2. Open it, drag `Triage.app` to `/Applications`.
3. **First launch only:** right-click `Triage.app` → *Open* (Gatekeeper dialog → click *Open*). After that, normal launches work without prompting.

   If you'd rather strip the quarantine attribute up front:

   ```sh
   xattr -dr com.apple.quarantine /Applications/Triage.app
   ```

### Option 4: Build from source

For development or if you prefer to compile yourself.

```sh
git clone https://github.com/jmanuelrosa/triage.git
cd triage
./Scripts/build.sh
cp -R Triage.app /Applications/
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/Triage.app
open /Applications/Triage.app
```

Requires Xcode Command Line Tools (`xcode-select --install`); the full Xcode is **not** needed.

> Source builds produce a binary for *your* arch only (arm64 or x86_64). The Homebrew/DMG/`install.sh` channels ship a universal binary built in CI on a machine with full Xcode — use those if you need to install on the other architecture.

### After installing — set as default browser

Click Triage's menu bar icon (top-right) → *Set as Default Web Browser*. macOS will pop a confirmation dialog asking *"Do you want to use 'Triage' as your default web browser?"* — click **Use 'Triage'**. The menu item then changes to *Triage is the Default Web Browser*.

(You can still do it the long way via *System Settings → Desktop & Dock → Default web browser → Triage* if you prefer.)

While you're in the menu, *Launch at Login* keeps Triage running across reboots without you having to launch it by hand.

Then click *Open Config File* — the empty template is created at `~/.config/triage/config.yaml`. Edit it; Triage reloads on save.

## ⚙️ Configuration

| File                                          | What it is                                                                          |
| --------------------------------------------- | ----------------------------------------------------------------------------------- |
| `~/.config/triage/config.yaml`                | Your rules. You edit this; Triage only reads.                                       |
| `~/.config/triage/fallback-browser.json`      | Auto-managed. The bundle ID Triage falls back to for URLs matching no rule.         |
| `~/.config/triage/triage.log`                 | Plain-text error log (timestamped). Created on first error.                         |

The fallback browser is captured automatically on first launch — whatever your previous system default was. To change it later, use the menu bar → *Set Fallback Browser*.

## 🩺 Troubleshooting

**A URL went to the wrong browser**

```bash
log stream --predicate 'subsystem == "com.jmrosamoncayo.triage"' --info
```

Click the URL again; you'll see the matched rule (or "no rule matched, using fallback").

**Triage isn't catching URLs at all**

Open the menu bar icon — if it shows *Set as Default Web Browser* (instead of *Triage is the Default Web Browser*), it isn't the system default yet. Click that item and confirm the macOS dialog.

If you'd rather verify from the shell:

```bash
plutil -p ~/Library/Preferences/com.apple.LaunchServices/com.apple.launchservices.secure.plist \
  | grep -A1 LSHandlerURLScheme | grep -B1 -A2 'http[s]\?'
```

You should see `com.jmrosamoncayo.triage` next to `http`/`https`.

**Config error alert keeps popping up**

```bash
cat ~/.config/triage/triage.log
```

Triage validates YAML at launch and on every save. The log shows the parse error with line/column.

## 🚧 Status

Beta. The author daily-drives it on macOS 26 (Apple Silicon). Specifically:

- ✅ All core features (rule matching, Chrome profiles, fallback, watcher, menu bar) implemented and tested (66 unit tests).
- ✅ No dock icon, no flash on launch.
- ⚠️ No code-signed/notarized release — you build from source. Gatekeeper will warn the first time.
- ⚠️ No auto-update.

If you're using it and hit something rough, please file an issue.

## 💭 Contributing

Issues and PRs welcome — especially:

- Bug reports with a `log stream` excerpt
- Documentation fixes
- Cross-platform-ish ideas (e.g., better profile resolution for Edge / Brave / Arc)

For larger changes, please open an issue first so we can talk through the approach.

## 📖 Further reading

- [Yams](https://github.com/jpsim/Yams) — the YAML library Triage uses
- [`man open`](https://ss64.com/osx/open.html) — the underlying launcher (`open -na <bundle> --args --profile-directory=<dir> <url>`)
- [LaunchServices reference](https://developer.apple.com/documentation/coreservices/launch_services) — how the default-browser registration works under the hood

## License

[MIT](./LICENSE) © Jose Manuel Rosa Moncayo
