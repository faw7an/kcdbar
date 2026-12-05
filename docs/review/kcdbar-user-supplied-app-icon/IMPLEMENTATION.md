# Supplied KCDBar app icon — implementation report

Feature brief:
[`docs/feature/kcdbar-user-supplied-app-icon.md`](../../feature/kcdbar-user-supplied-app-icon.md)

Issue:
[`011-kcdbar-native-banner-source-icon-not-visible.md`](../../features/issues/011-kcdbar-native-banner-source-icon-not-visible.md)

Status: icon replaced from the supplied artwork. Native macOS/Finder/Dock and
notification-identity checks remain pending.

## Supplied artwork

- `assets/kcd logo 1.png` — 1254×1254, 8-bit RGB, no alpha channel. The
  transparency checkerboard is baked into the pixels.
- `assets/kcdbar-latest-icon-exact.svg` — a 1254×1254 wrapper around the exact
  same PNG bytes, not scalable artwork.
- The user confirmed the dark rounded card is the intended icon background.

The SVG must not be treated as vector artwork, and the PNG cannot be packaged
directly because its checkerboard would appear in the icon.

## Derivation

The existing `Resources/AppIcon.icns` was the old blue tile. The new icon was
derived from the supplied PNG without redrawing the card or logo:

1. Find the dark/blue card as the largest connected region, separating it from
   the checkerboard canvas.
2. Crop the card plus its soft edge/shadow (1138×1096 source pixels).
3. Turn the checkerboard canvas into transparency with an alpha matte: solid
   card and blue artwork are opaque; the soft shadow/edge ramps out; the gray
   checkerboard is fully transparent.
4. Place the crop on a transparent 1024×1024 canvas, preserving aspect ratio.
5. Downsample in premultiplied alpha to the standard icon sizes.
6. Pack PNG representations for 16, 32, 64, 128, 256, 512, and 1024 px into
   `Resources/AppIcon.icns`; the 2x slots reuse the corresponding PNGs.

The logo composition, colors, card gradient, and rounded shape are preserved.

## Files changed

- `Resources/AppIcon.icns` — replaced.
  - old: `c66a7983c9857c11d71bd5830cd1bd96deaaf67aa194f7e8b4857cccaa804c94`
  - new: `28653edbca4f448689c3b64f597962d386e704747f8120846aee2d4c80e1e8a5`
  - size: 1,547,439 bytes
- `assets/kcd logo 1.png`, `assets/kcdbar-latest-icon-exact.svg` — added as
  unmodified source artwork.
- `docs/feature/kcdbar-user-supplied-app-icon.md` — implementation brief.
- This report and issue 011.

Existing wiring was verified, not changed:

- `Resources/Info.plist` has `CFBundleIconFile` = `AppIcon.icns`.
- `scripts/build-app.sh` copies `Resources/AppIcon.icns` into
  `Contents/Resources/AppIcon.icns` before signing.

## Checks run

- Parsed the new `.icns`: `icp4`, `icp5`, `icp6`, `ic07`, `ic08`, `ic09`,
  `ic10`, `ic11`, `ic12`, `ic13`, `ic14` all parse to the end of the container.
- Confirmed the 1024×1024 preview has transparent corners, an opaque dark card,
  and the blue logo.
- Verified the source PNG and both build/plist references.
- No Swift toolchain, `iconutil`, `codesign`, or macOS runtime is available in
  this Linux container. The app was not built, signed, or visually inspected.

## Native verification pending

1. Rebuild/install and confirm Finder and the Dock show the new dark-card icon.
2. Inspect `KCDBar.app/Contents/Resources/AppIcon.icns` and `Info.plist`.
3. Confirm the signature still verifies.
4. Trigger a native notification and confirm the leading identity icon is the
   new KCDBar icon. The phone-provided image remains the separate attachment.
5. Check small Finder/Dock sizes for edge artifacts from the checkerboard matte
   or cropped shadow.
