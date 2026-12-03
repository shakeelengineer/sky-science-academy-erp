-- SkyPro multi-tenant foundation. Apply through Supabase CLI after linking SkyPro.
create extension if not exists pgcrypto;

create table if not exists public.academies (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code ~ '^[A-Z0-9]{3,12}$'),
  name text not null, logo_url text, settings jsonb not null default '{}'::jsonb,
  is_active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  academy_id uuid not null references public.academies(id) on delete restrict,
  role text not null check (role in ('director','principal','accountant','teacher')),
  full_name text not null, phone text, is_active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists profiles_academy_idx on public.profiles(academy_id);

create or replace function public.set_updated_at() returns trigger language plpgsql set search_path=public as $$ begin new.updated_at=now(); return new; end $$;
drop trigger if exists profiles_updated_at on public.profiles;
create trigger profiles_updated_at before update on public.profiles for each row execute function public.set_updated_at();

create or replace function public.current_academy_id() returns uuid language sql stable security definer set search_path=public as $$
  select p.academy_id from public.profiles p join public.academies a on a.id=p.academy_id
  where p.id=(select auth.uid()) and p.is_active and a.is_active limit 1
$$;
create or replace function public.current_role_name() returns text language sql stable security definer set search_path=public as $$
  select p.role from public.profiles p where p.id=(select auth.uid()) and p.is_active limit 1
$$;
create or replace function public.is_role(variadic roles text[]) returns boolean language sql stable security definer set search_path=public as $$
  select coalesce(public.current_role_name() = any(roles),false)
$$;
create or replace function public.get_academy_by_code(p_code text) returns table(id uuid,name text,logo_url text)
language sql stable security definer set search_path=public as $$ select a.id,a.name,a.logo_url from public.academies a where a.code=upper(p_code) and a.is_active limit 1 $$;
revoke all on function public.current_academy_id(), public.current_role_name(), public.is_role(text[]) from public, anon;
grant execute on function public.current_academy_id(), public.current_role_name(), public.is_role(text[]) to authenticated;
revoke all on function public.get_academy_by_code(text) from public;
grant execute on function public.get_academy_by_code(text) to anon, authenticated;

-- Account discovery functions return no tenant data beyond a public active academy name.
alter table public.academies enable row level security;
alter table public.profiles enable row level security;
drop policy if exists academy_member_read on public.academies;
create policy academy_member_read on public.academies for select to authenticated
 using (id=(select public.current_academy_id()));
drop policy if exists profile_same_academy_read on public.profiles;
create policy profile_same_academy_read on public.profiles for select to authenticated
 using (academy_id=(select public.current_academy_id()));
drop policy if exists profile_director_insert on public.profiles;
create policy profile_director_insert on public.profiles for insert to authenticated
 with check (academy_id=(select public.current_academy_id()) and (select public.is_role('director')));
drop policy if exists profile_director_update on public.profiles;
create policy profile_director_update on public.profiles for update to authenticated
 using (academy_id=(select public.current_academy_id()) and (select public.is_role('director')))
 with check (academy_id=(select public.current_academy_id()) and (select public.is_role('director')));
drop policy if exists profile_self_update on public.profiles;
create policy profile_self_update on public.profiles for update to authenticated
 using (id=(select auth.uid()) and academy_id=(select public.current_academy_id()))
 with check (id=(select auth.uid()) and academy_id=(select public.current_academy_id()));
grant select on public.academies, public.profiles to authenticated;
grant update (name,logo_url,settings) on public.academies to authenticated;
grant insert, update on public.profiles to authenticated;
grant select on public.academies to anon;

create or replace function public.guard_profile_identity() returns trigger language plpgsql set search_path=public as $$
begin
 if tg_op='UPDATE' and (new.academy_id<>old.academy_id or (old.id=(select auth.uid()) and new.role<>old.role)) then
   raise exception 'profile tenant and self role are immutable';
 end if;
 return new;
end $$;
drop trigger if exists profiles_guard_identity on public.profiles;
create trigger profiles_guard_identity before update on public.profiles for each row execute function public.guard_profile_identity();
