# The Sky Science Academy ERP

Native Flutter Android app for multi-academy school operations, following the Sky Science Academy Lovable reference. The active app uses Supabase Auth and tenant-scoped Postgres records.

## Current implementation

- Academy-branded mobile shell with Home, Attendance, Students, Fees, and More navigation.
- Tenant-scoped student create, search, class filter, edit, profile, and archive flows. Admission numbers are unique per academy.
- Teacher attendance and accountant fee balances read tenant-scoped Supabase data.
- Staff profiles, class and subject assignments, work schedules, and monthly or per-lecture pay.
- Staff attendance, monthly payroll snapshots, salary payments, and profile photos.
- Teacher student and attendance views focused on assigned classes.
- Deterministic tests for fee and attendance calculations.
- Email/password sign-in with secure session storage and role-specific navigation. The signed-in profile determines the academy; staff no longer need to enter a separate academy code.
- Tenant schema and row-level security migrations for schools, users, classes, students, fees, attendance, notices, audit history, and app versions.

## Build

Requirements: Flutter 3.32 or newer, Dart 3.11, Android SDK platform/build tools, and a Java 17 JDK.

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --release
```

The configured Supabase project URL and publishable key are included as public client configuration so a normal `flutter run` works without extra flags. They can be overridden with Dart defines for a separate development project. Never add a service role key or database password to the app.

Expected APK output: `build/app/outputs/flutter-apk/app-release.apk`.

The package ID is `com.skyscienceacademy.sky`. The current Gradle release signing block uses the generated debug signing configuration. Configure the academy's private signing key before distributing a production-signed APK.

## Data and privacy

The app uses Supabase for authentication and tenant-owned records. Row-level security scopes requests to the signed-in user's academy. Auth sessions use platform secure storage. The SQLite dependency, local database, and offline-only screens have been removed.

## Current limitations

Payment reversal, password change/onboarding, exams/marks/results, PDFs/printing, reports, backup/restore, and production signing still need work. Hosted deployment and migration history may differ from the local files.

## Development notes

Supabase schema changes use ordered additive migrations; see [Supabase setup](docs/SETUP.md) before applying them.

The staff payroll schema previously applied through the Dashboard is recorded in
`docs/staff_payroll_fresh.sql`. Do not run it again on a project where it has
already been applied. The optional profile-photo column is documented separately
in `docs/staff_avatar_column.sql`.
