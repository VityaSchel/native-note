# Native Note Android architecture

Kotlin and Jetpack Compose in one Gradle module, `:app`. Android 12 (API 31) or later, targets API 36, compiles against API 37.1. Application ID `dev.hloth.nativenote`; debug builds add `.debug`, so tests never touch an installed release library.

Dependencies:

- Platform: `javax.crypto` through Conscrypt (AES-GCM, HMAC-SHA256, SHA-256), Android Keystore, `BiometricPrompt`, `HttpURLConnection`, `java.util.zip`
- Jetpack Compose through its BOM, Material 3, Material 3 adaptive, `activity-compose`, `lifecycle`
- [SQLCipher](https://github.com/sqlcipher/sqlcipher): `v4.17.0`, the revision macOS pins, built from source with the NDK, with FTS5 its only optional feature, on the LibTomCrypt backend
- [LibTomCrypt](https://github.com/sqlcipher/libtomcrypt): revision `476a957`, Zetetic's v1.18.2 with the CVE-2019-17362 fix, built from source with the NDK, as SQLCipher's crypto provider only
- [phc-winner-argon2](https://github.com/P-H-C/phc-winner-argon2): revision `f57e61e`, built from source with the NDK

No Google Play services, Firebase, crash reporter, analytics, dependency-injection framework or navigation library.

## Decisions

- One `AppModel` held by the `Application`, mirroring macOS; no ViewModels. Onboarding, locked and unlocked are model state, not navigation. Wide windows show the list and the editor side by side
- Colors come only from the system's dynamic scheme; layout, shapes, motion and icons come from Material components. A custom layout needs a reason
- An option that a dialog applies on confirm is a checkbox; a switch acts at once
- English only; the libraries' translations are left out
- Secrets and note text never enter saveable state, since a stopped activity's saved state goes to the system process. The activity handles configuration changes itself, so a rotation or a new font size keeps them
- Password, API key and recovery-word fields turn off personalized keyboard learning. Recovery words are closed to autofill; passwords and the API key can be filled but are never offered for saving
- Requests carry the same headers as macOS and follow no redirects. Cleartext is allowed; https trusts system and user CAs
- Export zips are written and read by our own code, as on macOS
- Share to Native Note and the New note launcher shortcut unlock first; shared text stays in memory only
- Help opens the online guide from Settings only: leaving the app can lock it, and a lock ends onboarding and sync setup
- Auto-lock locks immediately, after 1 minute (the default) or after 5 minutes away; turning the screen off always locks at once, and there is no Never. Time asleep counts. The setting is kept beside the library and erased with it, and an unreadable value means immediately

## Accessibility

- Every screen and step announces itself and moves TalkBack to its heading
- With touch exploration on, a screen's first field takes focus only after the screen is announced, and the Undo snackbar stays until it is dismissed or a note opens
- Showing a pane never opens the keyboard
- Busy buttons say "In progress"; outcomes and errors are announced, interrupting when focus moves at the same time
- A field's name is its hint, read once, and an error is read as its message

## Platform equivalents

| clients/DESIGN.md                                | Android                                                                                                                                                                                                       |
| ------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Lock on sleep, screen lock or session switch     | Screen off locks at once; leaving the app or switching user locks after the Auto-lock delay. The app's own export and import pickers do not count as leaving                                                  |
| Sync when the app stops being active             | None: the lock cancels it, and edits push on the next unlock                                                                                                                                                  |
| Closing the window keeps the library unlocked    | Not applicable                                                                                                                                                                                                |
| Quit with an unsaved edit asks first             | Not applicable: stopping saves at once                                                                                                                                                                        |
| `fullfsync`, `F_FULLFSYNC`                       | `synchronous=FULL`, and `fsync` on the file and its directory                                                                                                                                                 |
| Unlock record in the key store                   | A fixed-layout binary file in `noBackupFilesDir`                                                                                                                                                              |
| Biometric prompt in the app's window             | The system `BiometricPrompt`, strong biometrics only, no device credential                                                                                                                                    |
| Enrollment state hash                            | The biometric key's invalidation on enrollment changes                                                                                                                                                        |
| Copy the recovery words, concealed and transient | Not offered: leaving the app to paste them would lock and cancel setup                                                                                                                                        |
| Editor zoom                                      | The system font scale                                                                                                                                                                                         |
| Menus and keyboard shortcuts                     | A note row's menu with Delete, by touch and hold or right-click; Ctrl+N, Ctrl+F, Ctrl+R and Ctrl+L, listed in the system's keyboard shortcuts helper. Ctrl+F searches notes, since there is no find in a note |

The database, its sidecars, the unlock record and the biometric blob live in `noBackupFilesDir`, and backup and device transfer exclude everything. The Recents thumbnail is hidden on Android 13 and later; Android 12 and 12L keep the last screen. Screenshots are allowed.

### Unlock record

The [unlock record](../DESIGN.md#unlock-record) is the file `unlock-record` in `noBackupFilesDir`, mode `0600`, replaced atomically:

```
version        1 byte = 0x01
localSalt      16 bytes
m, t, p        u32 big-endian each, m in KiB
hasMachineKey  1 byte, 0x00 or 0x01
machineKeyId   16 bytes, only when hasMachineKey
wrappedKey     60 bytes                       # localDbKey under unlockKey
```

Anything else is unreadable, never a first run.

### Machine ID

The Android [`hardwareOp`](../DESIGN.md#hardwarebinding):

```
machineKey   = Keystore HMAC-SHA256 key "native-note.machine.<hex machineKeyId>", StrongBox when present, else TEE
               no user authentication, no setUnlockedDeviceRequired; machineKeyId is random per setup
hardwareOp() = HMAC-SHA256(machineKey, "native-note/machine-id/v1")
```

A key the Keystore keeps only in software is deleted, and `machineId` is left out with the warning. A missing key reads as notes bound to another device.

### Biometric unlock

```
biometricKey = Keystore AES-256-GCM key "native-note.biometric", BIOMETRIC_STRONG, valid 5 s after a touch,
               invalidated by enrollment changes, in StrongBox when the device has it
blob         = nonce ‖ AES-256-GCM(biometricKey, localDbKey, aad "native-note/biometric-key/v1")    # biometric-key
```

Turning it on takes one touch. A canceled prompt during onboarding stays on the offer; only Not now skips it. The prompt shows on its own when the unlock screen comes to the front, never right after a manual Lock, and from a button after a cancel.

## Tests

- JVM unit tests where no device is needed; instrumented tests on a headless API 36 emulator for native code, Keystore, SQLCipher, end-to-end flows and sync against the real server
- A hardware suite on a physical phone before each release, for StrongBox or TEE binding and the fingerprint
- Real TalkBack on an emulator: [devtools/android-talkback](../../devtools/android-talkback/README.md)
- Android Lint and Kotlin warnings are errors

## Release

- Reproducible: the canonical builder is Linux x86_64 Debian at both CI providers, and macOS arm64 reproduces it. The build runs on the Temurin 25 that `gradle/gradle-daemon-jvm.properties` names; any JDK 17 or newer only launches Gradle
- Off Play, on the Forgejo release and F-Droid, the APK is signed with our own ECDSA P-384 key, whose certificate `release-certificate.sha256` pins; F-Droid publishes it when its own rebuild matches. The key moves to a P-384 and ML-DSA-65 pair once a published `apksigner` signs APK Signature Scheme v3.2
- Google Play gets the AAB under an RSA-4096 upload key, and Play App Signing holds Google's key, so switching between Play and the other channels takes a reinstall
- `versionCode` is `major × 10000 + minor × 100 + patch` of the shared release version
- The package and the off-Play key are registered for Android developer verification
- Play's Data safety form declares no data collected or shared; the privacy policy is [docs/PRIVACY.md](../../docs/PRIVACY.md)
- Third-party notices are in Settings → Third-party licenses
