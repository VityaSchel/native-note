# Contributing to Native Note

## Layout

```
docs/              cross-cutting design, protocol, user guides
spec/              conformance vectors, their generator, BIP39 wordlists
server/            Rust server workspace, docs in its root
contrib/           the server's systemd unit
clients/           shared client design, one directory per platform
clients/apple/     NativeNoteKit, the Swift package macOS and iOS share
clients/macos/     Xcode project, docs in its root
clients/ios/       Xcode project, docs in its root
clients/android/   Gradle project, docs in its root
devtools/          development-only tools, never shipped
```

## Checks

CI runs repository hygiene, the link check and the Rust checks below with `--locked`, the server tests on arm64, armv7 and ARMv6 under qemu, and the Android lint, unit tests and unsigned release build, on every pull request ([checks.yml](.forgejo/workflows/checks.yml)), the supply-chain checks nightly ([audit.yml](.forgejo/workflows/audit.yml)), and builds the server binaries for a release tag it is dispatched with ([release.yml](.forgejo/workflows/release.yml)).

### Conformance vectors

```sh
cd spec/generator
cargo fmt --check
cargo clippy --all-targets -- -D warnings
cargo test
cargo run --bin gen-vectors
../../.forgejo/scripts/rust-coverage.sh
```

### Server

```sh
cd server
cargo fmt --check
rustfmt --check --edition 2024 native-note-core/fuzz/fuzz_targets/*.rs
cargo clippy --all-targets -- -D warnings
(cd native-note-core/fuzz && cargo clippy --all-targets -- -D warnings && cargo build)
cargo test
../.forgejo/scripts/server-coverage.sh
```

- Property tests live in modules named `props`, which the [coverage gate](server/DESIGN.md#server-core) skips.
- Fuzzing is manual: run `frame`, `envelope` and `http` overnight with `cargo-fuzz` 0.13.2 on the nightly `server-coverage.sh` pins, and keep each minimized finding as a regression test in `tests/suite`.
- Versions: one version for the server and both apps, checked by [release.yml](.forgejo/workflows/release.yml). A feature or a change of default behavior raises the minor version (0.y.0), fixes alone the patch (0.y.z)
- Release binaries: `.forgejo/scripts/server-release.sh`, per [BUILD.md](BUILD.md#sync-server). A release starts by pushing a signed tag and dispatching [release.yml](.forgejo/workflows/release.yml) with it, which offers the binaries both cloud builds agree on as the `native-note-server-<tag>` artifact, and the unsigned APK and AAB as `native-note-android-<tag>`. `.forgejo/scripts/release-sign.sh <tag> <server artifact> <android artifact>`, with `ANDROID_KEYSTORE` and `ANDROID_UPLOAD_KEYSTORE` naming the release and Play upload keystores, then rebuilds them, the macOS app and the Android app on this Mac, refuses any that differ, signs the APK and the AAB, stages the seven files in `releases/<tag>/` and the AAB for Google Play in `releases/`, and writes `releases/<tag>-notes.md`, the clearsigned SHA-256 list to end the release notes with, for a release created by hand on the tag.

### Supply chain

In `server/`, `server/native-note-core/fuzz/` and `spec/generator/`, with the versions [audit.yml](.forgejo/workflows/audit.yml) pins:

```sh
cargo deny --config <repository>/deny.toml check
cargo audit --deny warnings
```

### macOS client

Xcode 26.2 or newer on macOS 26.0. Touch ID needs a team-signed build: put these in the git-ignored `clients/macos/Local.xcconfig` and pass `-allowProvisioningUpdates` to `xcodebuild`:

```
DEVELOPMENT_TEAM = <your team ID>
NATIVE_NOTE_ENTITLEMENTS = NativeNote.entitlements
```

```sh
cd clients/macos
../apple/native-note-kit/Scripts/sqlcipher-amalgamation.sh
xcodebuild build -project native-note.xcodeproj -scheme native-note -configuration Release -destination 'generic/platform=macOS' -derivedDataPath build -allowProvisioningUpdates
ditto "build/Build/Products/Release/Native Note.app" "/Applications/Native Note.app"
xcodebuild test -project native-note.xcodeproj -scheme native-note -destination 'platform=macOS'
(cd ../apple/native-note-kit && swift test)
```

The package's sync tests build and run the server. Hosted coverage needs `ENABLE_APP_SANDBOX=NO`. A release, one notarized zip per architecture in `releases/`, built from a clean tree with the version set in the project, needs Xcode 27A266a, the team's Developer ID certificate and provisioning profile and the `native-note` notarytool profile: `.forgejo/scripts/macos-release.sh [<tag>]`. An App Store package, one universal `.pkg` in `releases/` for Transporter, needs an Apple Distribution and a Mac Installer Distribution certificate and a Mac App Store provisioning profile instead: `.forgejo/scripts/macos-appstore.sh [<tag>]`. Building without signing and checking published zips: [BUILD.md](BUILD.md#macos-app).

- Every feature gets unit tests and headless end-to-end tests, which run real Argon2 and the Secure Enclave on the generated `RealisticCorpus` library and relaunch through a fresh `AppModel`.
- Tests never present windows, sheets or alerts; host views in `OffscreenWindow`.
- Power loss and the [force-quit budget](clients/DESIGN.md#local-db): [devtools/macos-power-loss](devtools/macos-power-loss/README.md).

### iOS client

Xcode 26.2 or newer and an iOS 26 simulator. A device build needs a team: put `DEVELOPMENT_TEAM = <your team ID>` in the git-ignored `clients/ios/Local.xcconfig` and pass `-allowProvisioningUpdates` to `xcodebuild`.

```sh
cd clients/ios
xcodebuild test -project native-note.xcodeproj -scheme native-note -destination 'platform=iOS Simulator,name=iPhone 17'
(cd ../apple/native-note-kit && xcodebuild test -scheme NativeNoteKit -destination 'platform=iOS Simulator,name=iPhone 17')
```

The UI journey leaves the app for over a minute to cross the Auto-lock delay, and signs in with its own password: it erases nothing, so run it on a simulator whose Native Note library it made.

### Android client

A JDK 17 or newer to launch Gradle, which downloads the Temurin 25 that builds, and the Android SDK with platform 37.1 revision 1, build-tools 36.0.0, NDK r30 (`30.0.16248370`) and CMake 4.1.2, with `ANDROID_HOME` set to it, a C compiler and `make` for SQLCipher's amalgamation, and the native submodules (`git submodule update --init clients/android/argon2 clients/android/libtomcrypt clients/apple/native-note-kit/sqlcipher`); on Debian or Ubuntu, as root, `.forgejo/scripts/install-android-sdk.sh <sdk directory>` installs them. Instrumented tests run on a headless emulator of the `google_atd` API 36 image, or a phone, under the application ID `dev.hloth.nativenote.debug`.

```sh
cd clients/android
./gradlew lint testDebugUnitTest
"$ANDROID_HOME/emulator/emulator" -avd <API 36 AVD> -no-window -no-audio -no-snapshot -gpu swiftshader_indirect &
"$ANDROID_HOME/platform-tools/adb" wait-for-device shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 1; done'
./gradlew connectedDebugAndroidTest
```

Tests that need no device live in `app/src/sharedTest` and run both with `testDebugUnitTest` and on the device; vector files reach them from `spec/` on the JVM and through an asset link on the device.

- `ScreenRenderTest` writes every screen in light and dark to the debug app's `files/renders`; on the emulator `captureToImage` needs the software GPU above.
- `BiometricTouchTest` runs only with `-e touch true`, on a phone with an enrolled fingerprint and someone to touch it.
- The force-kill budget: [devtools/android-force-kill](devtools/android-force-kill/README.md).
- Sync against real servers through `adb reverse`: [devtools/android-sync-e2e](devtools/android-sync-e2e/README.md); without it `ServerSyncTest` skips.
- What TalkBack says over the common tasks, after a change to screens, focus or live regions: [devtools/android-talkback](devtools/android-talkback/README.md).

After a dependency change, empty `<components>` in `gradle/verification-metadata.xml`, keeping `<configuration>`, run `./gradlew --write-verification-metadata sha256 help assembleRelease bundleRelease lint testDebugUnitTest assembleDebugAndroidTest` with an empty `GRADLE_USER_HOME`, then add the AAPT2 classifiers this host did not fetch. The unsigned release APK and AAB, with their SHA-256: `.forgejo/scripts/android-build.sh [<commit>]`. Pull requests run lint without the Google Play SDK Index checks, whose index changes without a commit; [audit.yml](.forgejo/workflows/audit.yml) runs them nightly with `./gradlew lint -PplaySdkIndex`. Store listings live in `clients/android/fastlane/metadata/android`, with each release's notes in `changelogs/<versionCode>.txt`. Checking a published APK: [BUILD.md](BUILD.md#android-app).

## Rules

- A spec change regenerates the vectors in the same commit; `cargo test` in `spec/generator` fails on a stale or stray vector file. A new vector file is listed in the server's `tests/suite/support/vectors.rs` and the client's `VectorFile`.
- No floating dependencies: pin an exact version backed by a lockfile checksum, a commit revision or a content hash.
- A new server dependency needs a written justification in [server/DESIGN.md](server/DESIGN.md).
- Every claim in the README and docs matches the code; a mismatch is a defect.

## Naming

| Context                            | Form                                            | Examples                                                                          |
| ---------------------------------- | ----------------------------------------------- | --------------------------------------------------------------------------------- |
| Human-readable                     | `Native Note`                                   | window title, README, release notes                                               |
| Paths, URLs, identifiers           | `native-note`                                   | directories, repo, crates, Xcode targets                                          |
| PascalCase languages, mainly Swift | `NativeNote`                                    | type names, the files holding them, Swift modules (`NativeNote`, `NativeNoteKit`) |
| Where a hyphen is not allowed      | `nativenote` or `native_note`, decided per case | bundle IDs, Rust crate names in code                                              |

Never `nativeNote`. The bundle ID is `dev.hloth.nativenote` on every platform, since Android package segments disallow hyphens.

## Style

- Tabs for indentation, four-wide, where possible.
- Comment only what the code cannot say, with a spec citation or reference link.
- Split files past roughly 300–400 lines.
- Rust: `rustfmt` with hard tabs. Clippy warnings are errors.
- Swift: no `try!` outside tests.
- Dates as `YYYY-MM-DD`. US English. Metric units.

## Security

Read [docs/ARCHITECTURE.md § Threat model](docs/ARCHITECTURE.md#threat-model) before touching crypto, key storage or the request path. Never log secrets or plaintext: server key material stays in [`Secret<T>`](server/DESIGN.md#server-storage), Swift key material in `SymmetricKey`. Report vulnerabilities per [SECURITY.md](SECURITY.md).
