# Supabase setup

## Current project

The project reference configured for this workspace is `meteluuutsdjiwcprzvx`. The `academies` row is the tenant root; each school-owned operational row carries its `academy_id`. The Flutter app reads `SUPABASE_URL` and the publishable key from Dart defines. The publishable key belongs in the app; never put a service role key or database password in Flutter or source control.

The mobile manifest now requests Android internet access. Supabase sessions are persisted through `flutter_secure_storage`; `supabase_flutter`'s default shared-preferences storage is replaced on mobile.

## Live backend status (2026-12-03)

The two SQL migration files and `supabase/seed.sql` were run from the Supabase Dashboard SQL Editor on the configured project. A read-only check confirmed all 11 expected tables exist with RLS enabled, 24 policies are installed, and the `SKYTEST` academy has five classes. The last Auth check (2026-12-03) returned zero users; refresh the count after provisioning a director account.

The Dashboard execution has not been reconciled with the Supabase CLI migration history. Do not run `supabase db push` until that history is reconciled; otherwise the CLI may attempt to apply SQL that is already live. The `create-staff-user` Edge Function has not been deployed.

## CLI workflow for future changes

The ordered migrations create the identity foundation and tenant-scoped operational tables. Review both migrations, install the official Supabase CLI, authenticate, then run:

```powershell
supabase link --project-ref meteluuutsdjiwcprzvx
supabase db push
supabase functions deploy create-staff-user
```

Before pushing, reconcile the Dashboard-applied migration files with the CLI migration history using the official Supabase migration repair workflow. Then verify the CLI's remote migration list before applying new migrations.

The function uses Supabase's server-managed `SUPABASE_SERVICE_ROLE_KEY`. That key must stay in the Edge Function environment. Do not add it to `.env` files committed to git, Dart defines, or the Android app.

## Test academy and role accounts

`supabase/seed.sql` has created the `SKYTEST` academy and five starter classes. To create one Auth user per role, run `scripts/seed_test_tenant.mjs` from an operator environment with the service-role key and a private test password set as environment variables. The script refuses to run unless `SKYPRO_ALLOW_TEST_TENANT=YES` and the configured project reference matches the URL. It does not print the password. At the last live check (2026-12-03), no users existed.

Use the same academy code `SKYTEST` with each test email. The script is for a development/test project only. Never use a real family's information as fixture data.

## Run the app

```powershell
Copy-Item .env.example .env.local.json
# Fill the local publishable key in .env.local.json, then:
flutter run --dart-define-from-file=.env.local.json
```

In VS Code, select the `SkyPro (Supabase)` launch configuration. It reads the ignored `.env.local.json`; do not commit that file. If running from Android Studio, add `--dart-define-from-file=.env.local.json` to the Flutter run arguments. A plain `main.dart` launch omits the defines and uses local mode. In local mode, the Students screen now disables admission creation and displays this explicitly so a new record is not mistaken for a cloud save.

Without both defines, the existing local SQLite app remains available. With them, the academy-code login, role navigation, student admissions, teacher attendance, and accountant fee-balance view use Supabase policies and data.

## Known deployment boundary

The database schema and test academy are live. Verify that a director Auth user/profile exists, deploy the Edge Function, reconcile migration history, and validate hosted RLS role-by-role. Admissions can be written remotely after a role account exists and the app is launched with Supabase Dart defines.
