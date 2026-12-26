# Dear Diary v7.0.1

## Android In-App Updater & Release Hardening
- Implemented native Android `WebsiteUpdaterPlugin` (`com.yourname.deardiary/website_updater`) with real signing certificate SHA-256 verification, actual installed `versionCode` detection, installed APK architecture detection (`universal`, `arm64-v8a`, `armeabi-v7a`, `x86_64`), scoped `FileProvider` APK handoff, explicit Android installer confirmation, and reboot-persisted 24-hour network-constrained checks.
- Added multi-ABI update artifact selection so Universal and Split-ABI installations (`arm64-v8a`, `armeabi-v7a`, `x86_64`) always select a strictly increasing, compatible in-place upgrade without ever forcing uninstall or clearing app data.
- Upgraded APK downloads to constant-memory streaming SHA-256 verification with trusted HTTPS redirect checks, size checks, and immediate cleanup of cancelled or tampered files.
- Hardened production Android release signing in Gradle and CI to fail closed when the release keystore is absent (never silently falling back to debug signing), verify every built platform artifact, and gate GitHub releases on all CI tests and platform builds passing.
- Fixed reduced-motion / ticker handling in `AnimatedGifIcon` and resolved the remaining animated-GIF test leakage in CI without weakening any test assertions.

## Included from v7.0.0
- Restricted Theme Mode (Light / Dark / System) exclusively to Dear Diary Classic.
- Added direct 1-tap BunBun Study Buddy access on the More screen and as a default Home shortcut.
- Optimized Safina for instant Frame-1 loading and faster single-round-trip responses.
