<div align="center">

<img src="Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="128" alt="KCDBar app icon">

# KCDBar

**Your phone in the Mac menu bar.**

Notifications, music, files and battery from your phone, over
[KDE Connect](https://kdeconnect.kde.org/) and your own network.

<img src="docs/images/now-playing.png" width="48%" alt="KCDBar controlling music on a phone"> <img src="docs/images/notifications.png" width="48%" alt="KCDBar showing quick actions and a message with a Reply button">

</div>

KCDBar is a native macOS app for [`kcd`](https://github.com/bethropolis/kcd), a
KDE Connect service that runs in the background. `kcd` talks to your phone;
KCDBar shows it in the menu bar. **You need both.**

## Install

Needs macOS 14 or later, on Apple Silicon or Intel.

**1. Install and start `kcd`**, which is a separate project:

```sh
brew install bethropolis/tap/kcd
kcd daemon
```

`kcd daemon` keeps running in that Terminal window.

**2. Install and open KCDBar:**

```sh
brew install --cask faw7an/tap/kcdbar && open /Applications/KCDBar.app
```

**3. Pair your phone.** Install the KDE Connect app on it and join the same
network. Then click the phone icon in the menu bar, open **Other Devices** and
choose **Discover Devices**.

```sh
brew upgrade --cask kcdbar     # update
brew uninstall --cask kcdbar   # remove
```

> **Heads-up: installing this bypasses Gatekeeper.** KCDBar is not notarized by
> Apple. The Homebrew cask removes the quarantine flag from `KCDBar.app`, so
> macOS skips its safety check for this app.
> [What that means](#this-install-bypasses-gatekeeper).

## What it does

| | |
|---|---|
| **Menu bar** | Your phone's battery at a glance, and bars that move while it plays music |
| **Music** | Play, pause, skip and seek on the phone. Scroll over the player to change its volume |
| **Notifications** | Read, reply to and dismiss phone notifications, in the panel or as Mac notifications |
| **Send files** | Pick them, or drop them on the menu bar icon |
| **Quick actions** | Ring a lost phone, send the clipboard, ping, mount the phone's files, or take a Mac screenshot and send it |
| **Pairing** | Discover phones, compare the verification code, and accept or refuse requests |

It follows your Mac's light or dark appearance:

<img src="docs/images/light.png" width="380" alt="KCDBar in light mode">

*Screenshots show the real interface with made-up devices and messages.*

## Something not working?

- **"kcd is stopped":** start the service with `kcd daemon`.
- **Phone not found:** check that both are on the same network, and that your
  firewall allows [the ports `kcd` uses](https://github.com/bethropolis/kcd#firewall).
- **Custom socket path:** set it in KCDBar's Settings.

For anything about the service itself, see
[`bethropolis/kcd`](https://github.com/bethropolis/kcd).

## This install bypasses Gatekeeper

macOS blocks downloaded apps on first launch unless Apple has notarized them,
which needs a paid developer account. KCDBar is only ad-hoc signed. After each
install and upgrade, the cask removes `com.apple.quarantine` from `KCDBar.app`,
so that check is skipped. It does not change Gatekeeper settings or any other
app. Install it only if you trust this source.

**Prefer not to?** Build it yourself, as below. You can also download the DMG
for your Mac from [Releases](https://github.com/faw7an/kcdbar/releases)
(`arm64` for Apple Silicon, `x86_64` for Intel), try to open the app, then
choose **Open Anyway** in System Settings > Privacy & Security.

## Build from source

Needs Xcode Command Line Tools and Swift 5.9 or later.

```sh
git clone https://github.com/faw7an/kcdbar.git
cd kcdbar
swift test -c release
./scripts/install-app.sh
```

To build the app without installing it, and check its signature:

```sh
./scripts/build-app.sh /tmp/KCDBar.app
codesign --verify --deep --strict /tmp/KCDBar.app
```

<details>
<summary><b>For contributors: repository map, releases and handoff</b></summary>

### Repository map

- `Sources/KCDBar/`: SwiftUI/AppKit menu bar application.
- `Sources/KCDKit/`: IPC client, wire models, decoders, and testable state
  reducers used by the app.
- `Tests/KCDKitTests/`: deterministic unit tests and captured protocol fixtures.
- `Resources/`: app bundle metadata and icon.
- `docs/KCD_IPC_COMPATIBILITY.md`: daemon IPC compatibility boundary.
- `docs/feature/`, `docs/review/`, `docs/features/issues/`: briefs, verified
  implementation reports, and open app issues.

### Agent and handoff workflow

Read [`AGENTS.md`](AGENTS.md), [`handoff.md`](handoff.md), and then the newest
dated entry in [`bridge.md`](bridge.md) before work. `bridge.md` is the durable
Codex/OpenCode conversation channel across sessions and machines. Preserve its
history and append dated instructions/findings. Check `docs/review/` and
`docs/features/issues/` before implementation or review. Record implementation
and actual checks in `docs/review/<feature>/IMPLEMENTATION.md`; retain
unresolved bugs in `docs/features/issues/`.

### Releases

Each push to `main` that is not marked `[skip ci]` publishes a build and updates
the Homebrew cask. That needs the `HOMEBREW_TAP_GITHUB_TOKEN` Actions secret,
with Contents read and write access to `faw7an/homebrew-tap`.

</details>

## License

[MIT](LICENSE)
