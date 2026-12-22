# Contacts Manager (Offline-First)

Simple offline-first Flutter contacts app built as a take-home assignment.

- Repository: https://github.com/Vineetagrawal2005/contact_offline
- Data source (API): https://dummyjson.com/users

## Setup and run

```bash
flutter pub get
flutter run
```

Run on Chrome (web):

```bash
flutter run -d chrome
```

## Flutter version (exact)

```text
Flutter 3.47.4 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 9584c6713b (2026-09-10 15:25:10 -0700)
Engine • hash 0e228ec8c8d2abc9fcf1d053e8a40665bb859ec7 (revision 06a2e2a110)
Tools • Dart 3.13.3 • DevTools 2.60.0
```

## Architecture (simple)

The app follows a simple layered structure:

```text
lib/
  presentation/   -> UI screens/widgets + Riverpod providers (state)
  domain/         -> entities, repository interface, typed failures
  data/           -> repository impl, remote datasource, local Hive datasource, models

Flow (local DB is the source of truth):

UI (Widgets)
  -> Riverpod Provider / Notifier
    -> ContactRepository (domain interface)
      -> ContactRepositoryImpl (data)
         -> Remote datasource (Dio, dummyjson API)
         -> Local datasource (Hive boxes)

Read flow:
Hive/local DB -> Repository -> Provider -> UI

Sync flow:
UI action -> save to Hive + add sync_queue job -> UI reads local DB
When online -> SyncService flushes sync_queue -> API -> update local DB -> UI reload
```

## Why Riverpod and Hive

### Why Riverpod
- Simple state management for this app size.
- Providers also work as dependency injection (Dio, Hive DB, datasources, repository, sync service) so there are no global singletons.
- Easy to override providers in tests (mock repository / fake services).

### Why Hive (instead of Drift)
- The original plan mentioned Drift, but this implementation uses **Hive** (per project instruction).
- Hive is simple to explain: data is stored in local "boxes" (key-value) on device.
- It fits this assignment well because we only need two local stores:
  - `contacts` (local source of truth)
  - `sync_queue` (pending offline changes)

## Sync queue and conflict rules

### How sync works
1. UI reads contacts only from local Hive DB.
2. When user creates/edits/deletes:
   - change is saved to local Hive immediately
   - contact is marked `pending`
   - a job is added to `sync_queue` (persisted locally)
3. `SyncService` listens to connectivity (`connectivity_plus`).
4. When internet is available, it flushes pending jobs in order.
5. On success:
   - job is removed
   - contact becomes `synced`
6. On failure:
   - retry with exponential backoff: **2s, 4s, 8s, 16s** (max **5 tries**)
   - after max tries job becomes `failed` and contact badge becomes `failed`
7. User can tap the sync icon to retry failed jobs manually.

### Conflict rules (implemented)
- **Create then edit** => keep **one create** job with the latest payload.
- **Create then delete** => drop both jobs (nothing to sync, because server never got the create).
- **Edit then delete** => keep only the **delete** job.

## Tests and coverage

Run tests:

```bash
flutter test
```

Run tests with coverage:

```bash
flutter test --coverage
```

Current test status (local): all tests pass.

Approx coverage (from `coverage/lcov.info`):
- `lib/domain`: ~43.2% (16/37 lines)
- `lib/data`: ~41.2% (146/354 lines)
- Overall: ~47.2% (344/729 lines)

Covered areas include repository local-source-of-truth flow, offline create queueing, sync flush, backoff/failure path, and conflict rules (create+edit, create+delete, edit+delete), plus widget tests.

## What is completed

- Contacts list from local DB (source of truth)
- Pagination (limit/skip) + loading footer
- Pull-to-refresh re-syncs page 1
- List states: loading, loaded, empty (including offline/no cache), error + Retry
- Search by name/email with 350ms debounce and stale-response protection
- Offline search from local Hive DB
- Contact detail screen
- Create/Edit form with inline validation (name required, valid email, valid phone)
- Save disabled while saving (double-tap protection)
- Delete with confirmation + optimistic local removal
- Sync queue persisted in Hive
- Sync status badges (`synced/pending/failed`)
- Auto sync when connectivity returns
- Exponential backoff + failed state + manual retry
- Unit tests (repository + sync/conflict rules) and widget tests
- GitHub Actions workflow for analyze + test

## Skipped / not implemented

- No fancy UI/animations (kept simple on purpose)
- No full integration/end-to-end test
- No advanced offline conflict resolution with server versions (not required)

## Known issues / limitations

- dummyjson create/update/delete are simulated only; local Hive is the real source of truth.
- When a locally created contact syncs, dummyjson returns a simulated id; the app replaces the local temp id with the returned id.
- Coverage is focused on core logic (repository/sync/conflicts), not every datasource/model line.
- First run needs internet to fetch initial contacts (after that cached contacts are available offline).

## Assumptions

- "Name required" is enforced by requiring First name.
- Phone validation is basic (allows digits/spaces/+/-/() and minimum length).
- List pagination uses `limit/skip` against dummyjson and appends/saves pages into local DB.
- Sync queue processes jobs in order and retries failed jobs with exponential backoff up to 5 tries.

## Video 
https://github.com/user-attachments/assets/17a32d4e-58d7-4f9a-8556-c1a6707f9abf

## APK Link
https://github.com/Vineetagrawal2005/contact_offline/releases/tag/v1.0.0(Debug)


