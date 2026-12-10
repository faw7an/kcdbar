# KCDBar Homebrew quarantine handling

## Implemented

- GitHub Actions builds the whole app bundle with an ad-hoc signature and
  verifies it using `codesign --verify --deep --strict`.
- The tap cask pins each architecture DMG to the release SHA-256.
- Cask release publishing runs through the generic reusable workflow in
  `faw7an/homebrew-kcdbar`; callers provide the cask, version, artifact pattern,
  destination tap, and architecture-to-filename map.
- The cask uses Homebrew's structured `postflight_steps` and `run` operation to
  execute `/usr/bin/xattr -dr com.apple.quarantine {{appdir}}/KCDBar.app`, with
  `sudo: false`. This targets only `KCDBar.app` and runs after cask installs and
  upgrades.
- The cask caveat and both READMEs clearly state that KCDBar is not notarized,
  that the cask removes quarantine from KCDBar.app only, and how to build from
  source. No system-wide Gatekeeper setting is changed.

## Validation

- Homebrew loaded the cask and displayed its caveats with `brew info --cask`.
- Clean install of cask `0.1.0.12` succeeded. Recursive `xattr -lr
  /Applications/KCDBar.app` showed no `com.apple.quarantine`; the root-level
  `xattr -l` showed only `com.apple.provenance`.
- Upgrade `0.1.0.12` → `0.1.0.13` succeeded. Recursive `xattr -lr` again showed
  no quarantine anywhere in the app bundle.
- `codesign --verify --deep --strict /Applications/KCDBar.app` passed after
  install and upgrade. The app reports `Signature=adhoc`.
- `open -a /Applications/KCDBar.app` started the process after upgrade; it was
  stopped after the check.
- `spctl --assess --type execute --verbose=2` still reports `rejected` for this
  ad-hoc app. This is expected without Developer ID/notarization; the tested
  normal launch succeeded after removing the quarantine attribute.
- Homebrew emitted “signer changed so macOS may prompt at next launch” on
  upgrade. The app launch check succeeded, but the GUI warning state was not
  visually inspected.
- A full Homebrew metadata refresh stalled. Directly updating the KCDBar tap
  worked, and Homebrew clean install and upgrade both completed.

## Build from source

The cask caveat and READMEs provide these commands:

```sh
git clone https://github.com/faw7an/kcdbar.git
cd kcdbar
swift test -c release
./scripts/build-app.sh /tmp/KCDBar.app
codesign --verify --deep --strict /tmp/KCDBar.app
```
