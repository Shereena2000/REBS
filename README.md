# REBS HRMS — Offline-Capable Employee Workspace

A Flutter take-home assignment: an employee can view their attendance dashboard, check in/out with GPS geofencing, and apply for leave — all of it usable offline, with reliable background-free synchronization once connectivity returns.

Target platform: Android/iOS. Single preconfigured employee, no login.

## Contents

- [Architecture](#architecture)
- [State management](#state-management)
- [Offline storage & sync engine](#offline-storage--sync-engine)
- [Event identity & idempotency](#event-identity--idempotency)
- [GPS / geofencing](#gps--geofencing)
- [Setup](#setup)
- [Mock API & test scenarios](#mock-api--test-scenarios)
- [Assumptions & trade-offs](#assumptions--trade-offs)
- [Completed features](#completed-features)
- [Known limitations](#known-limitations)
- [Tests](#tests)
- [Time spent](#time-spent)
- [AI tool disclosure](#ai-tool-disclosure)

## Architecture

```
lib/
  core/
    config/        office coordinates, geofence radius, company timezone offset, API base URL
    network/        Dio-based API client + typed exceptions (timeout / offline / server error)
    storage/        Hive wrapper — the cache and the attendance outbox
    connectivity/    online/offline watcher (connectivity_plus)
    location/        geolocator wrapper, turns every outcome into a distinct result type
    sync/            SyncEngine — drains the attendance outbox, no Flutter imports
    theme/, widgets/, utils/   shared UI theming and formatting helpers
  features/
    dashboard/
      cubit/         DashboardCubit + DashboardState
      domain/        Employee, TodayAttendance models + DashboardRepository
      pages/         DashboardPage
    attendance/
      cubit/         AttendanceCubit + AttendanceState
      domain/        AttendanceEvent model + AttendanceRepository
      pages/         CheckInPage
    leave/
      cubit/         LeaveCubit + LeaveState
      domain/        LeaveRequest model + LeaveRepository
      pages/         ApplyLeavePage, MyLeaveRequestsPage
    settings/        static employee/office info display
    splash_screen/   launch screen
  app/               root bottom-nav shell + NavigationCubit
  main.dart
bin/
  mock_server.dart   the stand-in backend (see below)
```

Each feature is self-contained: **cubit** (presentation state), **domain/repository** (API access + caching decisions), **domain/model** (plain data classes). A feature only gets a `domain/` layer once it actually calls the API — `settings` has none, since it has nothing to fetch. No model classes hold business logic; validation rules live in cubits, not in `build()` methods.

## State management

**flutter_bloc / Cubit** throughout — no `setState` anywhere in the app. Each page has one cubit that owns its state transitions (loading → loaded/error/offline) and exposes intent methods (`checkIn()`, `submit()`, `syncNow()`, ...). This keeps all business logic testable in isolation from widgets, which was a hard requirement for the automated tests below.

**Dio** is the HTTP client (not a more minimal option like `package:http`) because this project already follows that convention elsewhere, and its interceptor-free usage here is simple: one `ApiClient` wrapper per app, typed exceptions (`ApiTimeoutException`, `ApiOfflineException`, `ApiServerException`) so repositories can react to *why* a call failed instead of re-parsing raw Dio errors.

**Hive** (`hive` + `hive_flutter`, no code generation) is the persistence layer — flat `Map<String, dynamic>` documents, no typed adapters, since every payload here is small JSON that already round-trips through the mock API as a map. Rejected alternatives: `sqflite`/`drift` (real relational guarantees, but migration/DAO overhead not justified for a handful of record types with no joins); `shared_preferences` (no structured queries, fragile for a growing queue).

## Offline storage & sync engine

Two Hive boxes:

- **`cache_box`** — the last successful response for each endpoint (employee, attendance history, leave balance, leave requests). Read first-fail-over: every repository tries the network first, and only falls back to this cache if the network call fails. If neither succeeds, the UI shows a real error state — there's always an honest signal to the user about what's actually happening.
- **`outbox_box`** — pending/synced/rejected attendance check-in/out events. This is what survives an app restart: each event is written here the instant the user taps the button, before any network attempt, and Hive persists it to disk immediately.

Leave requests have **no offline queue** — the assignment requires connectivity for leave submission, so a network failure there just surfaces an error; there's nothing to retry later.

**Sync is triggered by:**
- A manual **"Sync Now"** action.
- A `connectivity_plus` listener that fires automatically the moment the device transitions from offline to online.

**Ordering** is preserved by assigning every outbox event a monotonically increasing `sequence` number at creation time (not relying on Hive's own insertion order or wall-clock timestamps). `SyncEngine.syncPendingEvents()` drains the queue **serially** — sends one event, waits for its resolved outcome, then moves to the next — so a check-out can never be sent ahead of its check-in. If an event's outcome is still unknown after an attempt (see idempotency below), the drain stops rather than risk sending the next one out of order.

## Event identity & idempotency

This is the crux of "retries must not produce duplicate server records":

1. The instant the user taps Check In/Out, a **UUID v4 `clientEventId`** is generated — this is the event's permanent identity. The exact same id is sent on every retry of that event, no matter how many times it's attempted.
2. The mock server keeps a map of every `clientEventId` it has ever resolved. If a request arrives with an id it's already processed, it returns the **original stored result** instead of creating a second record — a safe, idempotent replay.
3. On the client, an event is only ever marked:
   - **`synced`** — the server explicitly confirmed it.
   - **`rejected`** — the server gave a definitive "no" (a 409 duplicate-conflict, or a 422 business-rule rejection like being outside the geofence). These are not retried automatically.
   - **`pending`** — anything else, including a timeout or no connection. Critically, **a timeout never marks an event rejected** — the server's outcome is unknown, so the event stays retry-safe.

This means a timeout where "the server may have accepted the event before the client received a response" resolves correctly either way: if the server never got the first attempt, the resend is processed fresh; if it did, the resend returns the cached result. Either way, exactly one record ever exists server-side.

**Device-side validation is a convenience, not a security boundary.** The 200m geofence check and the "already checked in today" check both run on the client before a network call is even made, purely to save the user a wasted round-trip. The mock server **independently re-validates both** — recomputing the distance from the submitted coordinates, and checking its own attendance records for a conflict — because a real production server must never trust what the client claims.

## GPS / geofencing

`lib/core/location/location_service.dart` wraps `geolocator` and reduces every possible outcome to one of five explicit cases: a successful fix, permission denied, permission permanently denied, location services disabled, or position unavailable. Each has its own user-facing message in the Check-In screen.

Office coordinates, the geofence radius, and the company timezone offset are all in **`lib/core/config/app_config.dart`** — nothing else needs to change to point this at a different office.

**To simulate different locations for testing** (no need to physically travel anywhere):
- **Android emulator**: toolbar `...` → Extended Controls → **Location** tab → enter any latitude/longitude.
- **iOS Simulator**: menu bar → **Features → Location → Custom Location...**

To test a successful check-in, use the exact coordinates currently in `app_config.dart` (`12.9716, 77.5946`); to test the "outside the permitted area" rejection, use any coordinates further than 200m away.

## Setup

### 1. Run the mock server

```bash
dart run bin/mock_server.dart
```

Listens on `http://localhost:8080`. Everything is in-memory — restarting it resets all attendance/leave data back to a clean slate. Keep this running in its own terminal while using the app.

### 2. Point the app at it

This is already handled automatically in `lib/core/config/app_config.dart`:
- **Android emulator** → `http://10.0.2.2:8080` (the emulator's special alias for the host machine).
- **iOS Simulator** → `http://localhost:8080` (the simulator shares the host's network directly).
- **A real physical phone** → neither of the above works, since they're emulator/simulator-only addresses. Set `AppConfig.physicalDeviceHost` to your development machine's LAN IP (find it with `ipconfig getifaddr en0` on a Mac), and make sure the phone is on the **same Wi-Fi network** as the machine running the mock server. Leave it `null` otherwise.

### 3. Run the app

```bash
flutter pub get
flutter run
```

### 4. Build the debug APK

```bash
flutter build apk --debug
```
Output: `build/app/outputs/apk/debug/app-debug.apk`

## Mock API & test scenarios

A pure-Dart `shelf` server (`bin/mock_server.dart`), chosen over a Node/`json-server` setup to avoid a second toolchain, and over an in-process fake HTTP client because a real socket connection is what actually proves "an HTTP client, not hardcoded data" and lets slow/timeout behavior be demonstrated for real rather than simulated with a bare `Future.delayed`.

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/employee/me` | Employee + office configuration |
| GET | `/attendance?month=YYYY-MM` | Attendance history + today's summary |
| POST | `/attendance/events` | Submit a check-in/check-out event |
| GET | `/leave/balance` | Available leave balance |
| GET | `/leave/requests` | Existing leave requests |
| POST | `/leave/requests` | Submit a leave application |

**Repeatable scenarios**, as required by the assignment:

- **Success** — default behavior, no special input needed.
- **Slow response** — append `?scenario=slow` to any request (~3s delay, still succeeds).
- **Timeout** — append `?scenario=timeout` (~6s delay — longer than the app's 5s client timeout — but the server still processes and stores the result normally). This is the exact "server accepted it, client never found out" case; retrying with the same `clientEventId` resolves it without duplicating.
- **Server error** — append `?scenario=error` (forced `500`, nothing is written).
- **Duplicate attendance conflict** — happens naturally: submit a second check-in for a day that already has one → `409` with `"Attendance already exists for today."`.
- **Leave validation rejection (server-side)** — include the literal text `FORCE_REJECT` anywhere in the leave `reason` → `422`, demonstrating a rejection the client's own local validation couldn't have predicted.

Example:
```bash
curl -s "http://localhost:8080/employee/me?scenario=slow"
curl -s -X POST http://localhost:8080/leave/requests -H 'content-type: application/json' \
  -d '{"leaveType":"Casual Leave","startDate":"2026-12-10","endDate":"2026-12-11","reason":"FORCE_REJECT this one"}'
```

## Assumptions & trade-offs

- **Company timezone** is a fixed UTC offset constant (`AppConfig.companyUtcOffset`, defaults to +05:30), not a full IANA timezone package — correct for one configured office without pulling in timezone data tables.
- **One attendance session per day, no overnight shifts** — as specified. "Today" is computed in the company's configured timezone, not the device's local time.
- **All calendar days count as leave days** — no weekend/holiday exclusion, per the spec.
- **Leave has no offline queue** — submission requires connectivity by design; previously loaded requests remain viewable offline via the cache.
- The mock server's data is **in-memory only** — it is a correctness oracle for the client's offline engine, not a real database. Restarting it is the intended way to reset test data.
- No background sync while the app is terminated — explicitly out of scope per the assignment.

## Completed features

- Dashboard: employee info, today's attendance, working duration, leave balance, last 5 records; loading / loaded / error / offline states.
- Attendance: check-in/check-out with GPS + 200m geofence (client UX check + independent server re-check), all location-permission edge cases, double-tap guarding, offline queueing, Pending/Synced/Rejected tracking, manual + automatic sync, idempotent retries.
- Leave: full local + server-side validation (dates, reason length, balance, overlap), distinct "fix this before submitting" vs. "rejected by server" messaging, cache-first offline viewing.
- Mock API with all 6 endpoints and all 5 required repeatable scenarios.
- Settings screen showing employee/office/app info.

## Known limitations

- **Automated test coverage is partial.** One widget test exists (`test/widget_test.dart`, covering the dashboard's loading → error path). The four specific unit tests called out in the assignment (check-out-without-check-in rejected, retry-doesn't-duplicate, outbox-survives-restart-and-syncs-in-order, overlapping-leave-rejected) are **not yet written** — this is the most important remaining gap before final submission.
- Responsive layout has been checked on a couple of emulator/simulator screen sizes but not systematically across the full range of Android screen sizes.
- The mock server resets on every restart; there is no way to persist its state across restarts (deliberately, since it exists purely to exercise the client's own offline engine).

## Tests

```bash
flutter analyze   # no issues
flutter test
```

## Time spent

Roughly 8 hours across static UI, the mock server, the offline sync engine, the three features' real API/cache wiring, and visual polish — in line with the assignment's effort budget.


