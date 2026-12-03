# The Sky Science Academy ERP

Native Flutter Android app for multi-academy school operations, following the Sky Science Academy Lovable reference. It supports a local SQLite mode and a Supabase-backed, tenant-scoped mode.

## Current implementation

- Academy branded mobile shell with Home, Attendance, Students, Fees, and More navigation.
- SQLite schema for students, daily attendance, fee transactions, notices, staff, classes, and activity history.
- Student create, search, class filter, edit, profile, and archive flows. Admission numbers are unique.
- Daily class attendance with Present, Absent, Late, Leave, bulk Present, and a unique student/date constraint.
- Monthly fee balance view, partial payment entry, unique references, and transaction-safe payment logging.
- Dashboard totals are queried from local database records.
- Notice creation and importance flag.
- Deterministic tests for fee balances, payment validation, and attendance percentages.
- Supabase academy-code and email/password sign-in with secure session storage and role-specific navigation.
- Supabase-backed student admissions, teacher attendance, accountant fee balances, and director staff/class assignment screens.
- Tenant schema and row-level security migrations for schools, users, classes, students, fees, attendance, notices, audit history, and app versions.

## Build

Requirements: Flutter 3.32 or newer, Dart 3.11, Android SDK platform/build tools, and a Java 17 JDK.

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release --dart-define-from-file=.env.local.json
```

Create the ignored local config from `.env.example` and fill in the project URL and publishable key. The Supabase key is public client configuration; never add a service role key or database password to the app.

Expected APK output: `build/app/outputs/flutter-apk/app-release.apk`.

The package ID is `com.skyscienceacademy.sky`. The current Gradle release signing block uses the generated debug signing configuration. Configure the academy's private signing key before distributing a production-signed APK.

## Data and privacy

Without Supabase defines, `sky_academy.db` is created under the Android app's private database directory and records stay on that device. In Supabase mode, tenant-owned records are stored in Postgres and RLS scopes requests to the signed-in user's academy. Auth sessions use platform secure storage.

## Current limitations

The database migrations and `SKYTEST` academy/classes seed were applied through the Supabase Dashboard; the Edge Function is not deployed, and migration history still needs CLI reconciliation. At the last live Auth check (2026-12-03), no Auth users existed; refresh this before onboarding. Payment reversal, password change/onboarding, exams/marks/results, PDFs/printing, reports, backup/restore, and production signing still need work. The academy logo asset was not present in the workspace, so the header uses a science crest symbol in the established purple palette. No student or financial demo records are seeded.

## Development notes

The local SQLite schema version is 1. Supabase schema changes use ordered additive migrations; see [Supabase setup](docs/SETUP.md) before applying them.
