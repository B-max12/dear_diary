# Dear Diary v7.0.2

## Android In-App Installer Reliability Fix
- Fixed the "Ready to install" / "Install" button across **Home update banner**, **Settings → Updates**, and **Community → Check for Updates** so downloading transitions directly to an active **Install** button with progress feedback and double-tap protection.
- Fixed Android 9–15 `getPackageArchiveInfo` signature parsing fallback so valid APKs are never rejected when `GET_SIGNING_CERTIFICATES` returns `null` on raw archive files.
- Hardened Android 11–15 / MIUI / HyperOS / OneUI APK handoff: added dedicated `UpdaterFileProvider`, `<queries>` entries for `ACTION_VIEW` & `ACTION_INSTALL_PACKAGE`, `ClipData` + explicit `grantUriPermission`, system PackageInstaller targeting, and off-main-thread APK verification so 100+ MB packages never freeze the UI.
- Persisted the verified downloaded APK path across Android 11+ process restarts when granting *"Allow from this source"*, eliminating re-downloads.
- Replaced silent `unsupportedPlatform` error swallowing with explicit `ApkInstallOutcome.launchFailed` diagnostics.

## Included from v7.0.1 & v7.0.0
- Native Android `WebsiteUpdaterPlugin` with multi-ABI selection (`universal`, `arm64-v8a`, `armeabi-v7a`, `x86_64`), constant-memory streaming SHA-256 verification, and fail-closed production release signing.
- Classic-only Theme Mode, 1-tap BunBun Study Buddy access on More & Home shortcuts, and instant Frame-1 Safina loading.
