# BookQuest

A local-first Flutter / Material 3 reading app for Android and iOS. All personal
data lives in SQLite. There is no backend, remote authentication, or cloud sync.
Local profiles separate data inside the app; they are not password-protected.

## Run

Use the existing Flutter SDK (3.50.0 / Dart 3.14.0 at implementation time):

```sh
flutter pub get
flutter devices
flutter run -d <device-id>
```

Create a local profile on first launch. To return, use **Open saved profile** or
Settings → Switch profile and select the profile with your saved-book count.
Creating another profile does not reconnect an existing library. Duplicate names
are refused for new profiles; older same-name profiles remain selectable by their
profile number and book count. Database loading errors show Retry instead of
onboarding, and explicit logout preserves the profiles and libraries.

Open Discover to search Open Library by
book title or author, browse categories, view descriptions, and save books.
Use **Free EPUBs** to search Gutendex / Project Gutenberg editions. If Gutendex
fails or takes over eight seconds, search switches to Project Gutenberg's official
OPDS feed for the rest of the session. Direct results verify public-domain rights
and fetch a supported EPUB link when you open the book; downloads are enabled only
after that check. Switching catalogues restarts pagination to keep results consistent. Discovery
records and free full-text availability are separate; selecting a free edition
is explicit, and its catalogue ID is retained.

In My Library, choose Want to Read, Reading, or Completed. Create collections
with the folder button; each book's folder button changes its membership.
Download a supported free edition from its details page, then choose Read Offline.
The reader offers chapters, selectable text passages, bookmarks, font size,
saved position, and a Finish button at the end. Challenges and Statistics reflect
actual local reading sessions and library statuses. Settings supports theme,
daily reading goals, profile editing/switching/logout, download removal, and
confirmed profile deletion.

## Architecture

```text
lib/
├── main.dart
├── app/
│   ├── app.dart                 # startup, dependency injection, profile scope
│   └── router/app_router.dart   # existing / and /books plus feature routes
├── core/
│   ├── api/
│   ├── database/app_database.dart
│   ├── theme/app_theme.dart
│   ├── constants/
│   └── utils/
├── shared/widgets/             # book-independent dialogs/error handling
└── features/
    ├── home/                   # dashboard and interest-based recommendations
    ├── books/                  # catalogue model, HTTP service, repository, state, UI
    ├── library/                # SQLite library/status/collection CRUD and state
    ├── reader/                 # EPUB parser, filesystem storage, progress and reader
    ├── challenges/             # activity summaries, goals, XP and achievements
    ├── statistics/             # reading history, progress and completed books
    └── profile/                # profile/session/settings CRUD and UI
```

Each module has only the screens, widgets, models, services, repositories, and
providers it needs. The existing Book model, BooksApiService, BooksRepository,
BooksProvider, and named routes were extended. Provider owns application state;
repositories own SQL. The keyed profile scope replaces navigation and scoped
Providers when selecting another profile, preventing stale screens from exposing
another profile's data. SQL queries use profile IDs and parameterized values.

## Local persistence

`AppDatabase` opens `bookquest.db` once, enables foreign keys, and performs
transactional versioned migrations. Version 1 creates the schema; version 2 adds
indexes. Failed opens or upgrades leave data intact and offer retry. Downgrades
are refused rather than discarding data.

Tables: profiles, app_state, books, libraries, collections, collection_books,
reading_progress, bookmarks, downloads, reading_sessions, challenges,
achievements, and settings. Books use stable Open Library work IDs or prefixed
Gutenberg IDs. A profile/book composite key prevents duplicate library entries.
Shared book metadata is public catalogue data; all personal records are scoped
to a profile. Book updates do not use SQLite REPLACE, which could delete child
rows. Composite foreign keys prevent cross-profile collection membership.

EPUB files live in application support storage under
`ebooks/<profile-id>/<gutenberg-id>.epub`. SQLite stores relative paths and
metadata, never EPUB blobs. Downloads are streamed, bounded, parsed before
promotion, and can be deleted without removing bookmarks or progress.

Deleting a library entry removes that profile's file, progress, bookmarks, and
reading sessions. Deleting collections keeps the books. Deleting a profile
cascades its personal data and removes its files, leaving other profiles intact.
Earned badges survive library/goal removal but not profile deletion. Uninstalling
the app can remove all local data; there is no server recovery.

## Reading goals and rewards

Reader time is checkpointed every 15 seconds, on navigation, app pause, and close.
Background time is excluded. A forced process kill may lose the final unflushed
interval. Streaks use local dates; sessions crossing midnight are split by day.
The daily goal defaults to 15 minutes and is editable. Reaching it awards 20 XP
once per day. Personal goals count books, minutes, or active days since goal
creation and award 100 XP once. The first completed book, 100 reading minutes,
and a seven-day streak earn badges. Every 100 XP advances a level. These rewards
are local achievements, with no currency, purchases, or anti-cheat claims.

## Dependencies

Existing Provider, HTTP, sqflite, path, Material UI, Cupertino icons, and Flutter
lint/test packages are retained. Added:

- `sqflite_common`: platform-independent SQLite interfaces for repository testing.
- `path_provider`: private application support directory for ebook files.
- `archive`, `xml`, `html`: EPUB ZIP/package/spine parsing and safe text extraction.
- Development-only `sqflite_common_ffi`, `sqlite3`, `test`: actual SQLite persistence
  tests on the Dart VM without an emulator. sqlite3 2.x uses system SQLite in tests;
  production mobile persistence uses sqflite's native platform plugin.

## Validation

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
# Runs actual SQLite, repository, HTTP fixture, and EPUB/storage tests on Dart VM:
dart run test test/core test/features
```

Tests cover real CRUD, profile isolation, stable IDs, collection relationships,
progress/bookmarks, settings, cascade deletion, versioned upgrades, disk reopen,
XP idempotency, midnight sessions, HTTP queries/errors, EPUB spine ordering,
unsupported formats, offline file reopening, download failure cleanup, and
profile-scoped file deletion. Widget tests cover local profile onboarding and
Provider-driven dashboard navigation. See the work report for actual outcomes.

## Limits

- Online discovery/recommendations/downloads require reachable third-party APIs;
  saved metadata and downloaded reading work offline. Missing cover art falls
  back to a book icon. Service outages/rate limits have retry and error states.
- Gutenberg's copyright metadata describes public-domain status in the USA;
  check local copyright rules before downloading.
- The reader supports DRM-free reflowable **text EPUBs**, not PDF, DRM, fixed-layout
  EPUBs, original typography/CSS, images, audio, or scripts. Downloads are limited
  to 30 MB, declared uncompressed content to 60 MB, and archives to 3000 entries.
- Web and Windows/Linux app targets are not supported by the mobile SQLite setup.
- There is no cross-device synchronization, remote login, or account recovery.

Local release instructions are in ignored `DEPLOYMENT.md`; no signing secrets or
store-ready artifacts are included. Use the official [Android deployment guide](https://docs.flutter.dev/deployment/android)
and [iOS deployment guide](https://docs.flutter.dev/deployment/ios) for signing and
current store submission workflows.
