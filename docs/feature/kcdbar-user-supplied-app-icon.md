# Replace the KCDBar app icon with the supplied logo

Status: OpenCode implementation brief  
Scope: Replace only KCDBar's bundle identity icon with the user's supplied
artwork. Do not change notification content, the notification source-image
attachment, the UI, or the daemon.

## User request

The user added two logo files under `assets/` and asked for a recommendation
between SVG and PNG, with a plan for OpenCode to implement. The user explicitly
said Codex is planning only and must not write app code unless separately asked.

## Asset inspection and recommendation

- `assets/kcd logo 1.png` is 1254×1254 RGB PNG with no alpha channel. Its
  checkerboard is baked into the pixels; it is not transparency.
- `assets/kcdbar-latest-icon-exact.svg` contains one embedded PNG and no
  scalable vector artwork. The embedded PNG is byte-for-byte identical to
  `kcd logo 1.png`.
- Use the PNG as the raster source if the artwork is accepted for the icon. Do
  not use the SVG expecting vector scaling, and do not pass either source
  directly to the icon generator while the checkerboard remains visible.
- Prepare the existing logo artwork for the app icon by excluding the
  checkerboard canvas and preserving the central logo composition without
  redrawing or adding elements. Inspect the result at small icon sizes. If a
  clean square app-icon source cannot be derived without guessing at the crop
  or altering the artwork, stop and report the specific issue for the user.
- The current app already has `Resources/AppIcon.icns`; `Resources/Info.plist`
  names it with `CFBundleIconFile`, and `scripts/build-app.sh` copies it into
  `Contents/Resources/`. This task replaces that existing identity artwork; it
  does not add the missing-resource wiring described in older reports.

## Existing issue and report to reconcile

Use open issue
[`011-kcdbar-native-banner-source-icon-not-visible.md`](../features/issues/011-kcdbar-native-banner-source-icon-not-visible.md)
and review
[`kcdbar-native-notification-app-icon/IMPLEMENTATION.md`](../review/kcdbar-native-notification-app-icon/IMPLEMENTATION.md)
for the native notification behavior and verification requirements. Their
historical finding that no app icon resource exists is stale in this checkout:
verify the current `Resources/AppIcon.icns`, `Info.plist`, build script, and
built bundle before editing, then correct the issue/report with current
findings. Preserve the distinction between the KCDBar identity icon in the
leading notification slot and a phone-provided source image attachment. Do not
claim the source app image can replace KCDBar's bundle identity.

## Implementation plan

1. Inspect both assets and the current icon at native resolution and at small
   Finder/Dock/notification sizes. Keep an unmodified copy of the user's input
   assets; create only derived packaging artwork as needed.
2. Produce a clean square raster master from the supplied logo. Remove only the
   baked checkerboard outside the logo tile; retain the logo's colors, shapes,
   proportions, and internal artwork. Do not invent or substitute elements.
3. Generate a macOS `.icns` with the required size representations from that
   master, replacing `Resources/AppIcon.icns`. Keep the existing
   `CFBundleIconFile` and `build-app.sh` wiring unless verification proves it
   is incorrect.
4. Build the app and inspect the generated `.app` bundle: verify the icon
   resource is present, `Info.plist` resolves it, and the ad-hoc signature
   remains valid. Check that packaging and the arm64/x86_64 release workflow
   include the updated resource.
5. Update issue 011 and the icon implementation report with the actual asset
   preparation, files changed, checks run, and native verification status.
   Keep issue 011 open until the user confirms the installed app icon and native
   notification identity on macOS.

## Acceptance

- Finder/Dock and the leading identity icon for KCDBar's native notifications
  use the supplied KCDBar artwork.
- The packaged icon has no checkerboard canvas or accidental cropping, and
  remains recognizable at small sizes.
- The app's source-image attachment behavior remains unchanged; it continues to
  use only the real phone-provided image.
- Build, bundle-resource, plist, and signature checks pass on macOS. Record
  native UI/notification appearance checks separately; do not mark them passed
  without a Mac retest.
- No daemon files, IPC behavior, notification actions/content, or unrelated UI
  are changed.
