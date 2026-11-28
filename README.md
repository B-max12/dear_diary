# Dear Diary

A local Flutter journal with warm notebook styling, rich text, photos, audio, writing prompts and Safina reflection.

Version 6 opens directly into your journal. Your profile and writing live on the device. An optional device lock protects access when you reopen the app.

## Write and find your way

- Write from the home screen or choose from 33 StoryPad templates across seven categories.
- Browse Calendar and use the searchable Journal library for every feature.
- Keep dreams, gratitude notes, time capsules, letters, photos and voice notes.
- Explore moods, routines, statistics and past memories.
- Personalize paper, text, themes, launcher icons and ambient sounds.
- Use the animated Time Capsule shortcut. Reduced-motion settings use a static icon.

## Backup and recovery

Open Settings → Data & Backup to connect Google Drive on supported mobile platforms. Drive snapshots contain the current owner's database records, supported keepsake files and selected preferences. Media-enabled snapshots upload referenced attachments and record checksums. A failed attachment upload fails the backup.

Drive snapshots use GZip compression. For an encrypted portable export, choose the recovery vault. New vaults use AES-256-GCM and PBKDF2. Keep the recovery phrase separately. Legacy vaults remain readable. The vault exports entry text, gratitude notes and map pins. Keep a media-enabled Drive snapshot for attachments.

Restore merges snapshot records by ID and can replace matching entries. Create a backup before restoring an older snapshot.

StoryPad JSON imports accept current and legacy envelopes and retain text from every page. Markdown page text is retained. Attachment archives require separate migration.

## Run locally

Use a recent stable Flutter SDK compatible with the committed dependency lockfile.

```sh
flutter pub get
flutter run
```

The journal runs without backend credentials. Configure optional AI providers in AI Settings. Google Drive requires your platform OAuth client configuration. Google Maps requires a restricted platform API key.

Android builds read `GOOGLE_MAPS_API_KEY` from the build environment. iOS reads the `GOOGLE_MAPS_API_KEY` build setting through Info.plist. Local `.env` files are excluded from source control and application assets.

```sh
flutter analyze lib test tool
flutter test --exclude-tags network
flutter build apk --debug
```

Android release signing currently uses the development signing configuration. Configure a release keystore for store distribution.

## Project structure

- `lib/presentation` contains screens, widgets, controllers and Riverpod providers.
- `lib/domain` contains journal models and repository contracts.
- `lib/data` contains Drift persistence and repositories.
- `lib/services` contains import, backup, audio, AI and device services.
- `test` contains unit and widget checks.

The bundled StoryPad checkout is excluded from this app repository.

## Credits and licensing

Writing template text is adapted from StoryPad's bundled YAML catalogs, with all page prompts retained. Its GPL-3.0 license is included in `licenses/storypad.txt` and applies to that derived material. Existing Dear Diary licensing is recorded in LICENSE. Review the combined distribution's license obligations before distributing binaries.

## Current verification limits

Device-specific Google authorization and restore, iOS packaging, and real-device animation performance require platform validation. Navigation labels cover 20 language choices. Some feature-screen text remains English.

## Validation for this revision

Static analysis passed. The full offline suite completed with 281 passes and one attachment-menu overflow. After fixing that overflow, all seven editor and navigation rechecks passed. A separate synthetic backup check passed owner scoping and restoration into a fresh database.
