# Releasing

Notes for the project maintainer. Not user-facing.

## Flow

Two long-lived branches:

- **`dev`** is the default branch. Feature PRs target it. Every push to `dev` publishes a beta.
- **`main`** holds what is released as stable. It only takes promotion PRs from `dev`, hotfix PRs, and the release PR.

Releases are automated with [release-please](https://github.com/googleapis/release-please) and GitHub Actions.

1. **Every change lands through a PR.** Direct pushes to `dev` and `main` are blocked. Feature PRs are squash-merged and the **PR title becomes the commit subject**, so it must be a [Conventional Commit](https://www.conventionalcommits.org/) (`feat: …`, `fix: …`). The `PR title` check enforces this, and `CI` must pass.
2. **Each merge to `dev` publishes a beta.** The `Beta` workflow builds `uSwitch-vX.Y.Z-beta.N-arm64.dmg` and `.zip` (X.Y.Z is the next stable version, N the number of commits since the last one) and replaces the `beta` prerelease. Users who turn on **Receive beta updates** get it through Sparkle.
3. **Promote `dev` to `main`** when the betas are good: open a PR from `dev` to `main`, titled `chore: promote dev to main`, and merge it with **Create a merge commit**. Do not squash: release-please reads the individual `feat:`/`fix:` commits from `dev`.
4. **release-please keeps a release PR open** on `main` (`chore: release vX.Y.Z`). Each merge to `main` updates it: next version, `CHANGELOG.md` entry, `version.txt`.
5. **Merge the release PR to ship.** The `Release` workflow then tags `vX.Y.Z`, creates the GitHub release with the changelog entry as notes, builds `uSwitch-vX.Y.Z-arm64.dmg` and `.zip` on a macOS runner, signs the Sparkle `appcast.xml`, and attaches them to the release with a `SHA256SUMS.txt` and a build provenance attestation.
6. **Merge `main` back into `dev`.** The `Sync dev` workflow keeps a `chore: sync main into dev` PR open whenever `main` has commits that `dev` lacks. Merge it with **Create a merge commit**. The merge triggers a new beta with the new version.

Do not edit `CHANGELOG.md` or `version.txt` in feature PRs. release-please owns them.

### Hotfixes

Branch from `main`, open the PR against `main`, and squash-merge it. Merge the release PR for a patch release, then merge the sync PR so `dev` gets the fix.

### Versions and build numbers

`CFBundleShortVersionString` is the version people see (`0.8.0`, `0.9.0-beta.3`). `scripts/beta-version.sh` works out the beta version, and N starts again after each stable release. `CFBundleVersion` is the build number: the commit count (`git rev-list --count HEAD`), so CI checks out with `fetch-depth: 0`. Sparkle compares build numbers, so stable and beta builds share one order. A beta user who turns betas off keeps the beta until a stable build with a higher number ships.

### Beta feed

The stable feed is `releases/latest/download/appcast.xml` (`SUFeedURL`). GitHub's `latest` skips prereleases, so neither the stable feed nor the Homebrew tap sees betas. With **Receive beta updates** on, the app reads `releases/download/beta/appcast.xml` instead. Beta builds turn the setting on by default.

### Release notes

`scripts/release-notes.sh` writes the notes that Sparkle shows in its update window. A stable release uses its `CHANGELOG.md` entry. A beta lists the `feat`, `perf` and `fix` commits since the last stable tag, and CI also adds them to the bundled changelog as **Unreleased**, so About → Changelog shows them.

## Writing PR titles

The PR title is the changelog entry, so write it for users.

| Type | Changelog section | Version bump (pre-1.0) |
|------|-------------------|------------------------|
| `feat` | ✨ Features | minor (0.3.0 → 0.4.0) |
| `perf` | 🔧 Improvements | patch |
| `fix`, `revert` | 🐛 Fixes | patch |
| `refactor`, `docs`, `build`, `ci`, `test`, `style`, `chore` | hidden | none on their own |

A `!` after the type (`feat!: …`) or a `BREAKING CHANGE:` footer marks a breaking change. Before 1.0 that is still a minor bump.

## Editing the release

The release PR is a normal PR on the `release-please--branches--main` branch. To reword the changelog, edit `CHANGELOG.md` on that branch before merging. release-please rewrites the branch when another PR merges to `main`, so edit it last.

To force a version, add `Release-As: 1.0.0` to the body of a commit merged to `main`.

## Homebrew

The cask lives in [nunoh/homebrew-tap](https://github.com/nunoh/homebrew-tap). Its `Update uSwitch` workflow runs hourly, reads the latest release's `SHA256SUMS.txt`, and commits the new version. Run it from that repo's Actions tab to publish at once. Nothing in this repo needs a token for it.

## Rebuilding assets

If the asset build fails after the release exists, run the `Release` workflow manually from `main` (Actions → Release → Run workflow) with the tag, e.g. `v0.3.0`. It rebuilds and re-uploads the DMG and zip. To rebuild the beta, run the `Beta` workflow on `dev`.

## Sparkle update signing

The app embeds Sparkle's EdDSA public key. Its matching private key is stored in the maintainer's login Keychain under account `com.nh.uswitch`. Once authenticated with `gh auth login`, run `scripts/set-sparkle-secret.sh` to export that key into the repository's `SPARKLE_ED_KEY` Actions secret. The script deletes its temporary export. Keep the Keychain item and a secure backup: losing this key prevents existing self-signed builds from trusting future updates.

The release workflow fails if the secret is missing. It signs the zip and generates a one-item `appcast.xml` pointing to that release's zip, then uploads both as GitHub release assets. The app reads the stable `releases/latest/download/appcast.xml` URL. Sparkle verifies the EdDSA signature before installing. Check that the feed and zip are attached to each release; an appcast from one build must never be paired with a rebuilt zip from another build.

## Verifying a download

```sh
shasum -a 256 -c SHA256SUMS.txt --ignore-missing
gh attestation verify uSwitch-vX.Y.Z-arm64.dmg --repo nunoh/uSwitch
```

The attestation proves the file was built by this repo's `Release` workflow. Release builds are self-signed, not notarized, so this is the most reliable way to tell an official build from a rebuilt copy.

## Local builds

```sh
make dmg                  # → dist/uSwitch-vX.Y.Z-arm64.dmg (+ .zip), version from version.txt
make dmg VERSION=0.3.0    # override the version
```

The `release` target uses `ditto -c -k --keepParent`, which preserves the bundle's code signature and symlinks. `zip -r` can mangle `.app` internals. The DMG holds `uSwitch.app` and an `Applications` link for drag-to-install.

## Tokens

release-please runs with `RELEASE_PLEASE_TOKEN` when that secret exists, else the default `GITHUB_TOKEN`. PRs opened with `GITHUB_TOKEN` do not trigger other workflows, so the release PR has no CI run and the admin merges it by bypassing the required checks. A fine-grained PAT with *Contents* and *Pull requests* read/write on this repo, stored as `RELEASE_PLEASE_TOKEN`, makes CI run on the release PR.

## Signing

`scripts/setup-cert.sh` creates a self-signed cert (`uSwitch Self-Signed`, SHA-1 `BC502E94…3A39`) in the login keychain on first run. Every build is signed with it: local `dev`, `bundle`, `install`, and the CI release. macOS ties Accessibility / Screen Recording grants to the signing certificate, so they survive rebuilds and updates. An ad-hoc signature would tie them to the build's hash and reset them on every update.

CI imports the cert from two secrets and fails the release if the app is not signed with it:

| Secret | Value |
|--------|-------|
| `MACOS_SIGN_P12` | The cert and private key as a base64 `.p12` |
| `MACOS_SIGN_P12_PASSWORD` | The `.p12` password |

To set them, run `scripts/export-signing-secret.sh`. Keychain Access cannot export the cert as `.p12`, because `setup-cert.sh` imports the key and cert separately. The script exports the keychain identities to a temp dir, keeps the key that matches the cert, rebuilds a `.p12` with just that pair, checks that it imports, and sets both secrets. macOS asks to allow each key export.

Keep the cert: a new one changes the signing identity, and every user must grant the permissions again. If you lose it, run `make reset-perms` locally after installing the first build with the new one, and update `SIGN_CERT_SHA1` in `scripts/check-signature.sh`.

The release is **not notarized**. The Homebrew cask removes the quarantine flag after install, so brew users skip Gatekeeper. Users who download the DMG approve it once in System Settings → Privacy & Security → Open Anyway. Sparkle uses an additional EdDSA signature for updates. Revisit notarization when a Developer ID is available.

## Version surfaces

- `version.txt` — bumped by release-please; the Makefile reads it as the default `VERSION`
- `CHANGELOG.md` — written by release-please; bundled into the app and shown in About → Changelog
- `Resources/Info.plist` — `__VERSION__` placeholder is filled by `make bundle`, `make release`, `make dmg`, or `make install`

The About panel reads `CFBundleShortVersionString`, so the version flows through every release build.
