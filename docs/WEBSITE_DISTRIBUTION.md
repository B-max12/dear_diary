# Dear Diary Website APK Distribution & Update Metadata (`https://aurlabs.online/dear-diary`)

> **Security Notice**: Never publish, commit, or expose any Android keystore, keystore password, or signing private key in this repository or on the website. Signing happens exclusively in secure CI secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) or on the maintainer's offline build machine.

## 1. Channel Separation
- **Website builds** (default):
  ```bash
  flutter build apk --release --dart-define=DISTRIBUTION_CHANNEL=website \
    --dart-define=RELEASE_SIGNING_SHA256=<64-hex-release-cert-sha256>
  ```
- **Google Play Store builds**:
  ```bash
  flutter build appbundle --release --dart-define=DISTRIBUTION_CHANNEL=play
  ```
  Play builds automatically hide the website APK updater UI and rely solely on Play Store updates.
- **Browser vs. Updater Permission Separation**:
  - The shared base `android/app/src/main/AndroidManifest.xml` intentionally omits `REQUEST_INSTALL_PACKAGES` so Play Store builds stay compliant and standard browser downloads are handled solely by the user's browser permissions.
  - Only the dedicated website distribution flavor (`android/app/src/website/AndroidManifest.xml`) should add `<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />` when enabling in-app handoff to Android's package installer.

## 2. Hosting Files Required at `https://aurlabs.online/dear-diary`
Because this workspace does not have deployment credentials for `aurlabs.online`, upload the following two static HTTPS artifacts whenever publishing a release:

1. **Signed APK** (or link directly to the GitHub Release asset on `github.com/B-max12/dear_diary/releases`):
   - `https://aurlabs.online/dear-diary/downloads/dear-diary-v6.0.6-arm64.apk`
2. **Signed Release Manifest JSON** at `https://aurlabs.online/dear-diary/release.json`:
   ```json
   {
     "packageId": "com.yourname.deardiary",
     "versionName": "6.0.6",
     "versionCode": 9,
     "apkUrl": "https://aurlabs.online/dear-diary/downloads/dear-diary-v6.0.6-arm64.apk",
     "sha256": "<exact-lowercase-64-hex-sha256-of-apk-file>",
     "sizeBytes": 42000000,
     "signingCertSha256": "<exact-lowercase-64-hex-sha256-of-apk-signing-certificate>",
     "changelog": "- Fixed Typewriter editing, keyboard reopen, and layout bounds\n- Added inline Calendar stories and Urdu/English November 8 lookup in Safina\n- Hardened Gratitude Jar durability and Google Drive backup status"
   }
   ```

## 3. Generating Verified Metadata Without Exposing Keys
```bash
# Compute exact APK SHA-256 digest
sha256sum build/app/outputs/flutter-apk/app-release.apk

# Print public certificate SHA-256 fingerprint (safe to publish)
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk | grep "SHA-256"
```

## 4. Client Verification Rules Enforced by `AppUpdateService`
1. Rejects non-HTTPS URLs and hosts outside `aurlabs.online` / `github.com`.
2. Rejects any manifest whose `packageId` is not `com.yourname.deardiary`.
3. Rejects downgrades (`versionCode <= installedVersionCode`).
4. Rejects signing certificate fingerprint mismatches when `RELEASE_SIGNING_SHA256` is pinned.
5. Verifies exact SHA-256 checksum of downloaded APK bytes and deletes tampered files immediately.
6. Displays `"Ready to install"` and opens Android's explicit system installation prompt — preserving all entries, keys, media, and settings with zero silent installation or data reset.
