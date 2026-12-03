-- Tenant-owned schema and role policies. Apply after the identity foundation migration.
alter table public.profiles add constraint profiles_academy_id_unique unique (academy_id,id);
alter table public.profiles add column email text;
create unique index profiles_academy_email_unique on public.profiles(academy_id,lower(email)) where email is not null;

create table public.classes (
 id uuid primary key default gen_random_uuid(), academy_id uuid not null references public.academies(id) on delete cascade,
 grade text not null, section text not null default 'A', name text generated always as (grade || ' ' || section) stored,
 created_at timestamptz not null default now(), unique(academy_id,id), unique(academy_id,grade,section)
);
create table public.teacher_assignments (
 id uuid primary key default gen_random_uuid(), academy_id uuid not null references public.academies(id) on delete cascade,
 teacher_id uuid not null, class_id uuid not null, assigned_by uuid,
 created_at timestamptz not null default now(), unique(academy_id,id), unique(academy_id,teacher_id,class_id),
 foreign key(academy_id,teacher_id) references public.profiles(academy_id,id) on delete cascade,
 foreign key(academy_id,class_id) references public.classes(academy_id,id) on delete cascade,
 foreign key(academy_id,assigned_by) references public.profiles(academy_id,id) on delete restrict
);
create table public.students (
 id uuid primary key default gen_random_uuid(), academy_id uuid not null references public.academies(id) on delete cascade,
 class_id uuid not null, admission_no text not null, name text not null, guardian text not null, phone text not null default '',
 roll_no text not null, monthly_fee integer not null default 0 check(monthly_fee>=0),
 admission_date date not null default current_date, status text not null default 'Active' check(status in ('Active','Archived')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(academy_id,id), unique(academy_id,id,class_id), unique(academy_id,admission_no),
 foreign key(academy_id,class_id) references public.classes(academy_id,id) on delete restrict
);
create index students_academy_class_idx on public.students(academy_id,class_id,status);
create index students_academy_name_idx on public.students(academy_id,name);
create table public.attendance (
 id uuid primary key default gen_random_uuid(), academy_id uuid not null references public.academies(id) on delete cascade,
 student_id uuid not null, class_id uuid not null, attendance_date date not null default current_date,
 status text not null check(status in ('Present','Absent','Late','Leave')), marked_by uuid,
 created_at timestamptz not null default now(), unique(academy_id,id), unique(academy_id,student_id,attendance_date),
 foreign key(academy_id,student_id,class_id) references public.students(academy_id,id,class_id) on delete cascade,
 foreign key(academy_id,class_id) references public.classes(academy_id,id) on delete restrict,
 foreign key(academy_id,marked_by) references public.profiles(academy_id,id) on delete restrict
);
create index attendance_academy_class_date_idx on public.attendance(academy_id,class_id,attendance_date);
create table public.fee_structure (
 id uuid primary key default gen_random_uuid(), academy_id uuid not null references public.academies(id) on delete cascade,
 class_id uuid, title text not null, amount integer not null check(amount>=0), due_day smallint check(due_day between 1 and 31),
 is_active boolean not null default true, created_at timestamptz not null default now(), unique(academy_id,id),
 foreign key(academy_id,class_id) references public.classes(academy_id,id) on delete restrict
);
create table public.fee_payments (
 id uuid primary key default gen_random_uuid(), academy_id uuid not null references public.academies(id) on delete cascade,
 student_id uuid not null, fee_structure_id uuid, amount integer not null check(amount>0), fee_month date not null,
 reference text not null, received_by uuid, note text not null default '',
 created_at timestamptz not null default now(), unique(academy_id,id), unique(academy_id,reference),
 foreign key(academy_id,student_id) references public.students(academy_id,id) on delete restrict,
 foreign key(academy_id,fee_structure_id) references public.fee_structure(academy_id,id) on delete restrict,
 foreign key(academy_id,received_by) references public.profiles(academy_id,id) on delete restrict,
 check(extract(day from fee_month)=1)
);
create index fee_payments_academy_month_idx on public.fee_payments(academy_id,fee_month);
create table public.notices (
 id uuid primary key default gen_random_uuid(), academy_id uuid not null references public.academies(id) on delete cascade,
 title text not null, body text not null, is_important boolean not null default false, published_at timestamptz not null default now(),
 created_by uuid, created_at timestamptz not null default now(), unique(academy_id,id),
 foreign key(academy_id,created_by) references public.profiles(academy_id,id) on delete restrict
);
create table public.audit_log (
 id bigint generated always as identity primary key, academy_id uuid not null references public.academies(id) on delete cascade,
 actor_id uuid, action text not null, entity text not null, entity_id text, details jsonb not null default '{}',
 created_at timestamptz not null default now()
);
create index audit_log_academy_created_idx on public.audit_log(academy_id,created_at desc);
create table public.app_versions (
 id uuid primary key default gen_random_uuid(), academy_id uuid not null references public.academies(id) on delete cascade,
 platform text not null check(platform in ('android','ios','web')), latest_version text not null, minimum_version text not null,
 download_url text, release_notes text not null default '', is_active boolean not null default true,
 updated_at timestamptz not null default now(), unique(academy_id,platform)
);

create or replace function public.can_access_class(p_class_id uuid) returns boolean
language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.classes c where c.id=p_class_id and c.academy_id=public.current_academy_id()
  and (public.current_role_name() in ('director','principal') or (public.current_role_name()='teacher' and exists(
   select 1 from public.teacher_assignments ta where ta.academy_id=c.academy_id and ta.class_id=c.id and ta.teacher_id=auth.uid()))))
$$;
revoke all on function public.can_access_class(uuid) from public,anon;
grant execute on function public.can_access_class(uuid) to authenticated;

-- Accountant-facing aggregate avoids granting student-table access.
create or replace function public.fee_balances(p_month date)
returns table(student_id uuid,student_name text,class_name text,fee_due integer,paid integer,balance integer)
language plpgsql stable security definer set search_path=public as $$
begin
 if public.current_academy_id() is null or public.current_role_name() not in ('director','principal','accountant') then raise exception 'not authorized'; end if;
 return query select s.id,s.name,c.name,s.monthly_fee,coalesce(sum(fp.amount)::integer,0),greatest(s.monthly_fee-coalesce(sum(fp.amount)::integer,0),0)
 from public.students s join public.classes c on c.academy_id=s.academy_id and c.id=s.class_id
 left join public.fee_payments fp on fp.academy_id=s.academy_id and fp.student_id=s.id and fp.fee_month=p_month
 where s.academy_id=public.current_academy_id() and s.status='Active'
 group by s.id,s.name,c.name,s.monthly_fee order by c.name,s.name;
end $$;
revoke all on function public.fee_balances(date) from public,anon;
grant execute on function public.fee_balances(date) to authenticated;

-- Keep profile identity fixed; users may only edit their own name/phone.
create or replace function public.guard_profile_identity() returns trigger language plpgsql set search_path=public as $$
begin
 if new.academy_id is distinct from old.academy_id then raise exception 'profile academy is immutable'; end if;
 if old.id=auth.uid() and (new.role is distinct from old.role or new.is_active is distinct from old.is_active or new.email is distinct from old.email or new.created_at is distinct from old.created_at) then
  raise exception 'users may only update their own name and phone';
 end if;
 return new;
end $$;

create or replace function public.prevent_fee_payment_mutation() returns trigger language plpgsql set search_path=public as $$
begin raise exception 'fee payments are immutable; record a reversal instead'; end $$;
create trigger fee_payments_immutable before update or delete on public.fee_payments for each row execute function public.prevent_fee_payment_mutation();

create or replace function public.write_audit_log() returns trigger language plpgsql security definer set search_path=public as $$
declare row_data jsonb; row_id text; tenant_id uuid;
begin
 if tg_op='DELETE' then row_data:=to_jsonb(old); else row_data:=to_jsonb(new); end if;
 tenant_id:=(row_data->>'academy_id')::uuid; row_id:=row_data->>'id';
 insert into public.audit_log(academy_id,actor_id,action,entity,entity_id,details)
 values(tenant_id,auth.uid(),lower(tg_op),tg_table_name,row_id,jsonb_build_object(
  'new',case when tg_op='DELETE' then null else row_data end,'old',case when tg_op='INSERT' then null else to_jsonb(old) end));
 return coalesce(new,old);
end $$;
do $$
declare t text;
begin
 foreach t in array array['classes','teacher_assignments','students','attendance','fee_structure','fee_payments','notices'] loop
  execute format('create trigger audit_%I after insert or update or delete on public.%I for each row execute function public.write_audit_log()',t,t);
 end loop;
end $$;

do $$
declare t text;
begin
 foreach t in array array['classes','teacher_assignments','students','attendance','fee_structure','fee_payments','notices','audit_log','app_versions'] loop
  execute format('alter table public.%I enable row level security',t);
  execute format('revoke all on public.%I from anon',t);
  execute format('grant select,insert,update,delete on public.%I to authenticated',t);
 end loop;
end $$;

create policy classes_select on public.classes for select to authenticated using(academy_id=public.current_academy_id() and (public.current_role_name() in ('director','principal') or public.can_access_class(id)));
create policy classes_manage on public.classes for all to authenticated using(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal')) with check(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal'));
create policy assignments_select on public.teacher_assignments for select to authenticated using(academy_id=public.current_academy_id() and (public.current_role_name() in ('director','principal') or teacher_id=auth.uid()));
create policy assignments_manage on public.teacher_assignments for all to authenticated using(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal')) with check(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal'));
create policy students_select on public.students for select to authenticated using(academy_id=public.current_academy_id() and (public.current_role_name() in ('director','principal') or public.can_access_class(class_id)));
create policy students_manage on public.students for all to authenticated using(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal')) with check(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal'));
create policy attendance_select on public.attendance for select to authenticated using(academy_id=public.current_academy_id() and (public.current_role_name() in ('director','principal') or public.can_access_class(class_id)));
create policy attendance_insert on public.attendance for insert to authenticated with check(academy_id=public.current_academy_id() and (public.current_role_name() in ('director','principal') or public.can_access_class(class_id)));
create policy attendance_update on public.attendance for update to authenticated using(academy_id=public.current_academy_id() and (public.current_role_name() in ('director','principal') or public.can_access_class(class_id))) with check(academy_id=public.current_academy_id() and (public.current_role_name() in ('director','principal') or public.can_access_class(class_id)));
create policy attendance_delete on public.attendance for delete to authenticated using(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal'));
create policy fees_structure_read on public.fee_structure for select to authenticated using(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal','accountant'));
create policy fees_structure_manage on public.fee_structure for all to authenticated using(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal')) with check(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal'));
create policy fee_payments_read on public.fee_payments for select to authenticated using(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal','accountant'));
create policy fee_payments_insert on public.fee_payments for insert to authenticated with check(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal','accountant'));
create policy notices_read on public.notices for select to authenticated using(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal','teacher'));
create policy notices_manage on public.notices for all to authenticated using(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal')) with check(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal'));
create policy audit_read on public.audit_log for select to authenticated using(academy_id=public.current_academy_id() and public.current_role_name() in ('director','principal'));
create policy app_versions_read on public.app_versions for select to authenticated using(academy_id=public.current_academy_id());
create policy academy_director_update on public.academies for update to authenticated using(id=public.current_academy_id() and public.current_role_name()='director') with check(id=public.current_academy_id() and public.current_role_name()='director');

-- Accountants and teachers may only read their own profile row.
drop policy if exists profile_same_academy_read on public.profiles;
create policy profile_same_academy_read on public.profiles for select to authenticated using(
 academy_id=public.current_academy_id() and (public.current_role_name() in ('director','principal') or id=auth.uid())
);
