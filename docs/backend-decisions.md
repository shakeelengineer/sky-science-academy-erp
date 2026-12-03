# Backend decisions

## Implemented in the workspace

- The identity foundation creates `academies` and `profiles` and provides academy-code lookup.
- The operations migration adds tenant-owned `classes`, `teacher_assignments`, `students`, `attendance`, `fee_structure`, `fee_payments`, `notices`, `audit_log`, and `app_versions` tables. Operational rows carry `academy_id`; composite foreign keys keep student, class, teacher, and payment references within one academy.
- Directors and principals can manage academy operations. Teachers can read assigned classes/students and maintain attendance for those classes. Accountants have read/collect access to fee data and a fee-balance projection, without student-table access. Audit records are written by database triggers. Fee payments are immutable.
- The Flutter client persists sessions with platform secure storage, restores existing sessions, and has role-specific navigation. Admissions and teacher attendance write through Supabase; the accountant screen uses the fee-balance RPC. The director screen creates staff through a JWT-verified Edge Function and assigns teachers to classes.

## Hosted project status (2026-12-03)

Both SQL migrations and the seed have been applied through the Supabase Dashboard SQL Editor. Live verification on 2026-12-03 found all 11 expected tables with RLS enabled, 24 policies, and the `SKYTEST` academy with five classes. The Auth check at that time returned zero users; refresh it before onboarding. The Edge Function is not deployed, role-based hosted access has not been tested, and the Dashboard-applied migrations have not been reconciled with the CLI migration history. Do not run `supabase db push` until reconciliation is complete. The local environment does not currently have the Supabase CLI installed.

## Remaining hardening

- Add and test reversal rows for fee corrections; the current database prevents changing or deleting a payment but does not yet implement a reversal workflow.
- Add a server-side receipt/reference allocator and payment-period rules.
- Run automated RLS tests for cross-tenant access and each role after applying migrations.
- Finish role-specific password onboarding/reset and production release signing.
- Decide the final attendance, notices, reporting, backup, and synchronization requirements before wider rollout.
