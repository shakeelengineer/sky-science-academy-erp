-- SkyPro staff payroll: fresh installation of the proposed data model.
-- Use only if neither earlier staff payroll script has been applied.
-- Requires public.profiles to have a unique key on (academy_id, id).
-- This draft does not configure access to private payroll records.
-- Have access reviewed before using it with real staff data.
begin;

alter table public.teacher_assignments
  add column if not exists subject text
  check (subject is null or char_length(trim(subject)) between 2 and 80);

create table public.staff_pay_settings (
  academy_id uuid not null,
  staff_id uuid not null,
  employment_type text not null default 'full_time'
    check (employment_type in ('full_time','part_time_monthly','per_lecture')),
  monthly_salary numeric(12,2) not null check (monthly_salary >= 0),
  rate_per_lecture numeric(12,2) check (rate_per_lecture >= 0),
  working_days integer not null check (working_days between 1 and 31),
  expected_lectures_per_day integer not null default 1
    check (expected_lectures_per_day between 1 and 30),
  shift_start time,
  shift_end time,
  updated_at timestamptz not null default now(),
  primary key (academy_id, staff_id),
  foreign key (academy_id, staff_id)
    references public.profiles(academy_id, id) on delete restrict,
  check (employment_type <> 'per_lecture' or rate_per_lecture is not null)
);

create table public.staff_attendance (
  academy_id uuid not null,
  staff_id uuid not null,
  attendance_date date not null,
  status text not null check (status in ('Present','Absent','Late','Leave')),
  check_in time,
  check_out time,
  scheduled_lectures integer not null default 0
    check (scheduled_lectures between 0 and 30),
  delivered_lectures integer not null default 0
    check (delivered_lectures between 0 and scheduled_lectures
      and (status in ('Present','Late') or delivered_lectures = 0)),
  created_at timestamptz not null default now(),
  primary key (academy_id, staff_id, attendance_date),
  foreign key (academy_id, staff_id)
    references public.profiles(academy_id, id) on delete restrict
);

create table public.staff_payroll (
  id uuid primary key default gen_random_uuid(),
  academy_id uuid not null,
  staff_id uuid not null,
  payroll_month date not null check (extract(day from payroll_month) = 1),
  employment_type text not null default 'full_time'
    check (employment_type in ('full_time','part_time_monthly','per_lecture')),
  monthly_salary numeric(12,2) not null check (monthly_salary >= 0),
  rate_per_lecture numeric(12,2) check (rate_per_lecture >= 0),
  delivered_lectures integer not null default 0 check (delivered_lectures >= 0),
  working_days integer not null check (working_days between 1 and 31),
  absent_days integer not null check (absent_days between 0 and working_days),
  deduction numeric(12,2) not null check (deduction >= 0),
  net_salary numeric(12,2) not null check (net_salary >= 0),
  created_at timestamptz not null default now(),
  unique (academy_id, staff_id, payroll_month),
  unique (academy_id, id),
  foreign key (academy_id, staff_id)
    references public.profiles(academy_id, id) on delete restrict,
  check (deduction <= monthly_salary and net_salary = monthly_salary - deduction)
);

create table public.staff_salary_payments (
  id uuid primary key default gen_random_uuid(),
  academy_id uuid not null,
  payroll_id uuid not null,
  amount numeric(12,2) not null check (amount > 0),
  paid_on date not null default current_date,
  created_at timestamptz not null default now(),
  foreign key (academy_id, payroll_id)
    references public.staff_payroll(academy_id, id) on delete restrict
);

commit;
