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
- The dark rounded card was initially kept as the icon background. The user
  then asked for it to be transparent so the icon is not visually confined, and
  the final asset keeps only the blue logo.

The SVG must not be treated as vector artwork, and the PNG cannot be packaged
directly because its checkerboard would appear in the icon.

## Derivation

The existing `Resources/AppIcon.icns` was the old blue tile. The new icon was
derived from the supplied PNG without redrawing the logo:

1. Find the card interior and separate it from the checkerboard canvas.
2. Keep only the saturated blue artwork and light logo details inside the card;
   the low-saturation dark card background becomes transparent.
3. Crop the logo plus a small margin (912×577 source region; visible artwork
   892×557).
4. Place the logo on a transparent 1024×1024 canvas, preserving aspect ratio.
5. Downsample in premultiplied alpha to the standard icon sizes.
6. Pack PNG representations for 16, 32, 64, 128, 256, 512, and 1024 px into
   `Resources/AppIcon.icns`; the 2x slots reuse the corresponding PNGs.

The logo composition and colors are preserved; the dark card background is not
part of the icon.

## Files changed

- `Resources/AppIcon.icns` — replaced.
  - old: `c66a7983c9857c11d71bd5830cd1bd96deaaf67aa194f7e8b4857cccaa804c94`
  - new: `33128d956c38c03cba066aec020a2bfaeed342b7d3b6fdc40f0b0249ab4b0bb6`
  - size: 1,033,613 bytes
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
- Confirmed the 1024×1024 preview has a transparent background and an opaque
  blue logo with its light details preserved.
- Verified the source PNG and both build/plist references.
- No Swift toolchain, `iconutil`, `codesign`, or macOS runtime is available in
  this Linux container. The app was not built, signed, or visually inspected.

## Native verification pending

1. Rebuild/install and confirm Finder and the Dock show the new transparent-background logo.
2. Inspect `KCDBar.app/Contents/Resources/AppIcon.icns` and `Info.plist`.
3. Confirm the signature still verifies.
4. Trigger a native notification and confirm the leading identity icon is the
   new KCDBar icon. The phone-provided image remains the separate attachment.
5. Check small Finder/Dock sizes for edge artifacts from the transparency matte.

## Superseded: transparent background triggered macOS 26 squircle jail

The transparent-background derivation above is no longer the shipped icon.
macOS 26 shrinks free-form/transparent app icons into a gray rounded tile
(“squircle jail”), which showed up as the blank native-notification identity
tile. The supplied artwork's original dark rounded card was the Tahoe-compliant
background.

On 2026-12-06 the icon was regenerated with the supplied logo centered on a
full-bleed dark-navy gradient. The logo composition, proportions, and colors
are preserved; there is no checkerboard and no separate dark card outline.
The `AppIcon.appiconset` PNGs are fully opaque squares for macOS 26, and
`Resources/AppIcon.icns` keeps a full-canvas rounded card for the legacy path.

See
[`kcdbar-native-notification-app-icon/IMPLEMENTATION.md`](../kcdbar-native-notification-app-icon/IMPLEMENTATION.md)
for the root-cause analysis and current checks. Native Finder/notification
verification remains.
