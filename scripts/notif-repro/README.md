# Notification identity repro

A tiny accessory (`LSUIElement`) app that posts a notification with a controlled
shape, using the installed KCDBar icon assets. It exists to isolate the blank
notification identity tile on macOS 27 from KCDBar itself.

## Run

```sh
./scripts/notif-repro.sh A
```

Then run `B`, `C`, `D`, `E` one at a time and look at the leading tile of each
notification.

To use a freshly built bundle instead of the installed one:

```sh
KCD_REPRO_SOURCE=/tmp/KCDBar.app ./scripts/notif-repro.sh A
```

| Variant | Content |
|---|---|
| A | plain title/body |
| B | + attachment |
| C | + attachment + subtitle + `threadIdentifier` + reply text-input action |
| D | same as C, but a fresh bundle identifier |
| E | subtitle + `threadIdentifier` + reply action, no attachment |

## What each result means

- **A blank** → macOS 27 + accessory/ad-hoc app behaviour, not KCDBar content.
- **A shows the icon, C blank** → one of attachment/subtitle/thread/reply makes
  the leading slot blank.
- **D shows the icon, C blank** → the original bundle-ID notification identity
  is stale/poisoned.
- **B blank but E fine** → the attachment is the trigger.

## Real-app variant test

KCDBar also has a diagnostic-only launch flag that posts one notification with
a controlled shape using the real bundle ID:

```sh
pkill -x KCDBar
open -n /Applications/KCDBar.app --args --notif-test default
```

Variants: `default`, `plain`, `no-attachment`, `no-thread`, `no-subtitle`,
`no-reply`. Quit KCDBar and relaunch normally afterwards. This flag is inert
unless passed and is intended to be removed once the identity issue is solved.

## Notes

- The first run of `A` and `D` asks for notification permission; allow it.
- The repro app quits two seconds after posting; the banner remains.
- It copies `AppIcon.icns` and `Assets.car` from `/Applications/KCDBar.app`
  when present, so it exercises the same icon representation.
- Remove it with:
  ```sh
  rm -rf ~/Applications/KCDNotifRepro.app ~/Applications/KCDNotifRepro-Fresh.app
  ```
