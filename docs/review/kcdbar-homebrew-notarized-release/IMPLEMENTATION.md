# KCDBar Homebrew releases for a free Apple developer account

## Current implementation

- `faw7an/kcdbar` and the public `faw7an/homebrew-kcdbar` tap are public.
- Pushes to `main` test and build KCDBar for Apple Silicon and Intel, then
  publish immutable architecture-specific DMGs to a GitHub release in the tap
  and update the cask with each artifact's SHA-256 checksum.
- The workflow publishes the existing ad-hoc-signed app. It does not require
  Apple Developer ID or notarization credentials and does not remove macOS
  quarantine.
- README and tap README disclose that macOS may require first-launch approval.
  The daemon remains a separate install.

## Required secret

Add `HOMEBREW_TAP_GITHUB_TOKEN` in `faw7an/kcdbar` → Settings → Secrets and
variables → Actions. Use a fine-grained GitHub token limited to
`faw7an/homebrew-kcdbar` with Contents read/write permission. No Apple secrets
are needed.

Without the token, regular `main-latest` releases continue, but the Homebrew
cask update is skipped. After adding it, either push to `main` or run the
workflow manually on `main` using `workflow_dispatch`.

## Gatekeeper behavior

The app is not notarized. Homebrew installs it but does not bypass Gatekeeper;
macOS may require the user to approve the first launch. The workflow never
removes quarantine. A notarized, warning-free distribution requires Developer
ID and Apple notarization access, which are unavailable with a free account.

## Validation

- Workflow YAML parse, shell syntax, and `git diff --check` are run for this
  free-account workflow update.
- The prior release workflow passed both architecture builds and updated the
  public rolling release. The cask has not yet been published because the tap
  write token is not configured; verify its first automatic update after that
  secret is added.

## History

The initial implementation attempted Developer ID signing and notarization.
After the user clarified they use a free Apple developer account, they asked to
switch to ad-hoc signed Homebrew distribution. The current files reflect that
updated direction.
