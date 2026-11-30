# Native Note iOS architecture

Shares [NativeNoteKit](../apple/native-note-kit) with macOS, so its dependencies and decisions in [macOS DESIGN.md](../macos/DESIGN.md) hold here too; this file records where iOS differs.

- One app for iPhone and iPad, iOS 26, under the Mac app's bundle ID `dev.hloth.nativenote`, so one App Store record carries both (Universal Purchase)
- SwiftUI, with UIKit where SwiftUI falls short
- Leaving means the scene entering the background: Face ID, Control Center and notifications only make it inactive. Auto-lock times from there, and returning rechecks the time and locks before the next draw
- Protected data becoming unavailable, the device locking, locks at once
- While the scene is not active, a cover hides the library, so the app switcher's snapshot holds no notes
- Every app holds its own keychain group, so the unlock record always lives in the keychain, under an account named by the library folder's path inside the app (`~/Library/Application Support`): an install can move the app's folder, as the simulator does, and a full path would then lose the library. A test bundle without a host app has none, and the package then uses the file record as unsigned macOS tests do
- Face ID and Touch ID ask through the system prompt: `LAAuthenticationView`, macOS's in-window glyph, is unavailable on iOS
- Hosted tests run in the simulator, and `native-note-uitests` walks the real app through onboarding, locking and Auto-lock; Face ID and the Secure Enclave wait for a device, since the simulator's Secure Enclave accepts a damaged key blob
