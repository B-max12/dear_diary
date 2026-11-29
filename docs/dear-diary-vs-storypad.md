# Dear Diary and StoryPad project review

## Follow-up: Dear Diary 6.0, 29 November 2026

The review below records the pre-upgrade code. Version 6.0 removes app accounts and live drafts, launches directly into a local journal, adds all 33 StoryPad writing templates, and reorganizes navigation around Timeline, Calendar, Safina and a searchable library.

The destructive import cleanup is removed. StoryPad import now accepts current and legacy envelopes and preserves every page's text. Drive snapshots scope database records to the journal owner, include supported keepsake files, and fail when an attachment upload fails. Recovery vaults now use AES-256-GCM with PBKDF2, and the app lock rearms when the app is paused. Navigation labels now cover all 20 language choices.

Static analysis passed. The full offline suite had 281 passes and one editor overflow; after the fix, all seven editor/navigation rechecks passed. A new synthetic backup test passed owner scoping and restoration into a fresh database. See the [README](../README.md) and [release notes](../RELEASE_NOTES.md) for current behavior.

Remaining validation includes real-device Google Drive authorization and restore, platform locking and animation performance, and iOS packaging. Feature-screen translations remain incomplete. StoryPad attachment archives still require separate migration. Supabase sync findings below describe the removed integration. References into the excluded StoryPad checkout apply to the original local review only.

## Original comparison

**28 November 2026 · Dear Diary 5.0.0+5 and StoryPad 2.34.0+834.** This comparison covers the two working copies in this repository, including Dear Diary’s uncommitted changes. [Dear Diary version](../pubspec.yaml#L4) · [StoryPad version](../storypad-develop/pubspec.yaml#L2)

**Dear Diary’s strongest reason to choose it is guided reflection. StoryPad is the stronger reference for keeping and moving a journal over time.** Dear Diary combines writing with Safina’s diary search, dreams, gratitude jars and time capsules. StoryPad has a multi-page editor, versioned backups, and tests for restoring attachments. The first Dear Diary fix should protect existing writing during import. In a local test, an invalid import shortened an entry that was already in the diary.

## What each app does well

| User task | Dear Diary | StoryPad |
|---|---|---|
| Start writing | The Quill editor supports templates, inline media and autosave. Entries save to SQLite before cloud sync. A fresh session without a signed-in user is routed to registration, which limits offline first use. [Editor](../lib/presentation/screens/diary/entry_editor_screen.dart) · [Local save](../lib/data/repositories/diary_repository_impl.dart#L49) · [Routing](../lib/core/routing/app_router.dart#L540) | The editor creates a story from a date, supports multiple pages, and reopens a draft. Its page model can read older Quill content and newer Markdown pages. [Editor](../storypad-develop/lib/views/stories/edit/edit_story_view_model.dart#L43) · [Page formats](../storypad-develop/lib/core/databases/models/story_page_db_model.dart#L25) |
| Look back on an experience | Safina can search diary entries conversationally. Dream journaling and time capsules give the writer specific ways to revisit an experience. [Safina](../lib/services/ai/chat/chatbot_service.dart#L17) · [Feature navigation](../lib/presentation/screens/home/nav_items.dart) | Tags, starred entries, moods and anniversary memories suit writers who prefer to browse their history. [StoryPad features](../storypad-develop/README.md#L11) |
| Move between devices | Supabase handles entry sync and live drafts. Google Drive snapshots and a separate recovery-phrase vault provide different recovery paths. Their coverage and privacy guarantees differ, as detailed below. [Sync engine](../lib/data/sync/sync_engine.dart#L62) · [Backup settings](../lib/presentation/screens/settings/data_backup_screen.dart#L119) | Versioned backups support older files. The source lists Google Drive, iCloud, Dropbox and Nextcloud. The last three are marked Pro-only, a practical limitation for users who want a choice of free providers. [Backup format](../storypad-develop/lib/core/objects/backup_object.dart#L13) · [Provider access](../storypad-develop/lib/core/services/backups/backup_service_type.dart#L5) |
| Use another language | Urdu labels and right-to-left layout are an advantage for Urdu writers. Coverage falls off outside selected navigation labels. [Language catalog](../lib/core/localization/app_localizations.dart#L18) | The app passes the selected locale to Flutter and ships 20 translation files. This snapshot has Arabic and Hindi catalogs and lacks an Urdu catalog. [Locale wiring](../storypad-develop/lib/app.dart#L67) · [Translation files](../storypad-develop/translations) |

## Findings in repair order

### 1. Import can change existing entries before it validates the file

**Release blocker · reproduced.** Import and cloud pull run a cleanup over existing diary text. An ordinary heading such as `# Daily Reflections` can cause the remainder of an entry to be trimmed. In the synthetic test, the incoming JSON failed to parse, but the old entry had already lost its heading and the paragraph below it. Remove the automatic rewrite from import and pull. Any repair of historical entries should identify affected records, preview the change and preserve the original. A rejected import should leave every existing entry intact. [Cleanup and callers](../lib/services/export/import_service.dart#L105) · [JSON import](../lib/services/export/import_service.dart#L165)

### 2. Private live drafts need an account access check

**Release blocker · deployment-dependent privacy risk.** Dear Diary sends the title, body and formatted document as the user types. The client creates the broadcast channel with default settings and supplies a user filter for database changes only. Supabase documents private channels and authorization policies for broadcast access. Where public channels are allowed, the client has no enforced account boundary on this path. Where they are disabled, live drafts can fail. Disable draft broadcasts until the channel requires account-scoped send and receive permissions. The deployed project settings and actual exposure were outside this review. [Draft sender](../lib/presentation/screens/diary/entry_editor_screen.dart#L531) · [Channel setup](../lib/data/sync/realtime_sync_manager.dart#L74) · [Supabase Realtime authorization](https://supabase.com/docs/guides/realtime/authorization)

### 3. A successful Drive backup can omit keepsakes and attachments

**Release blocker · source-confirmed.** The release notes promise that restoring a snapshot brings back gratitude jars, time capsules and media. The backup reads selected SQLite tables, preferences and a media directory. Jars, notes, capsules and dreams live in separate JSON files. Media uploads also catch errors while the outer operation can still record a successful backup. A writer could replace a phone after seeing success and discover missing material on restore. Include each supported data store in a versioned manifest, record missing files, and reserve “complete” for a verified snapshot. Test a fresh-device restore with a jar note, a dream, a capsule and an attachment. [Release promise](../RELEASE_NOTES.md#L35) · [Snapshot contents](../lib/services/google/google_drive_backup_service.dart#L109) · [Media errors](../lib/services/google/google_drive_backup_service.dart#L348) · [Jars and notes](../lib/services/gratitude/gratitude_service.dart#L20) · [Capsules](../lib/services/time_capsule/time_capsule_service.dart#L17) · [Dreams](../lib/services/dreams/dream_journal_service.dart#L97)

The same snapshot reads all rows from each listed table in the shared local database. If that database contains two users’ records, both can be included in the selected Drive account’s backup. Scope exports to the active diary owner, allowlist portable preferences, and verify an account switch with two synthetic journals. [Database identity](../lib/data/local/database/app_database.dart#L123) · [Snapshot query and preferences](../lib/services/google/google_drive_backup_service.dart#L120)

### 4. The privacy labels overstate what the app delivers

**High · source-confirmed.** The Drive screen calls its snapshot encrypted. The app compresses JSON with GZip and uploads the bytes to the private Drive folder without applying client-side encryption. The separate recovery-phrase vault does encrypt its payload, but the settings label names AES-256-GCM while the implementation constructs its own HMAC-based cipher. Also, after a normal pause, the root widget clears inline sessions and schedules sync on resume without rearming the app lock. StoryPad’s lifecycle handler covers content on focus loss and requires authentication after a pause when locking is active. Correct the two backup descriptions, adopt a reviewed authenticated-encryption implementation with legacy vault recovery, and verify pause/resume on a device with the lock enabled. [Backup labels](../lib/presentation/screens/settings/data_backup_screen.dart#L133) · [Drive upload](../lib/services/google/google_drive_backup_service.dart#L142) · [Vault implementation](../lib/services/security/e2ee_backup_service.dart#L89) · [Dear Diary lifecycle](../lib/app.dart#L43) · [StoryPad lifecycle](../storypad-develop/lib/widgets/sp_app_lock_wrapper.dart#L119)

### 5. Large sync backlogs can leave entries behind

**High · source-confirmed risk.** An incremental diary pull requests one page of up to 200 entries. After pushing changes, the engine saves the device’s current time as the next starting point. If 250 entries changed before the pull, the oldest 200 can be returned while the remaining 50 fall behind the new timestamp. That device can display “synced” with an incomplete diary. Drain all pages in stable order, save a per-account cursor based on processed server records, and test a backlog with equal timestamps and edits arriving mid-sync. [Cloud query](../lib/data/remote/supabase/cloud_data_source.dart#L212) · [Diary pull](../lib/data/sync/diary_puller.dart#L42) · [Sync completion](../lib/data/sync/sync_engine.dart#L215)

### 6. StoryPad migration can report success with missing writing

**High · reproduced with synthetic archives.** StoryPad writes current backup tables under `data`. Dear Diary looks for `tables.stories` or a top-level `stories` list. One synthetic current-format payload containing one story produced zero imported entries without an error. In a legacy payload containing two pages, Dear Diary imported the first page only. Add version-aware readers for both envelopes, preserve page order and Markdown content, and report unsupported attachments or formats before users accept a migration. Test the result against a file exported by this StoryPad version. [StoryPad serializer](../storypad-develop/lib/core/objects/backup_object.dart#L49) · [StoryPad page formats](../storypad-develop/lib/core/databases/models/story_page_db_model.dart#L25) · [Dear Diary importer](../lib/services/export/import_service.dart#L212)

### 7. The language picker promises more than the interface translates

**Medium · source-confirmed.** Dear Diary offers 20 language choices, has navigation dictionaries for nine, falls back to English for missing keys, and registers only English with Flutter. Someone choosing Japanese, for example, still gets English navigation. Wire the chosen locale into the app, translate the full write/save/restore flow for each language offered, and test those screens in Urdu and one language currently falling back to English. StoryPad’s locale wiring and translation tests are practical references. [Picker and dictionaries](../lib/core/localization/app_localizations.dart#L18) · [Flutter locales](../lib/app.dart#L116) · [StoryPad locale wiring](../storypad-develop/lib/app.dart#L67) · [StoryPad translation test](../storypad-develop/test/unused_translations_test.dart)

## Verification

| Local check | Result | What it establishes |
|---|---|---|
| Dear Diary’s four focused suites | 32 passed | Offline repository operations, sync, vault round trips and selected v5 features passed their existing assertions. The Drive test checks the compression format. [Offline repository](../test/diary_repository_offline_test.dart) · [Sync](../test/sync_engine_test.dart) · [Vault](../test/phase4_features_test.dart) · [Compression](../test/dear_diary_2_0_test.dart#L76) |
| StoryPad’s backup-version and media-import suites | 40 passed, 1 skipped | The exercised cases cover current and older backup formats and attachment archive handling. [Backup versions](../storypad-develop/test/core/services/backups/backup_v4_test.dart) · [Media import](../storypad-develop/test/core/services/assets/import_media_from_tar_service_test.dart) |
| Three additional Dear Diary import checks | All three demonstrated the reported defects | In-memory fixtures reproduced mutation after invalid input, zero entries from the current StoryPad envelope, and second-page loss from a legacy envelope. |

These were focused local tests. Live cloud accounts, production channel policies, full-device restores and platform lock screens were outside the runtime checks. Before release, verify that a failed import preserves existing writing, a private draft stays within one account, and a fresh device recovers every item the backup screen promises.
