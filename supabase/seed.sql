-- Explicitly run only after reviewing the test academy details.
-- Test accounts are created separately through Supabase Auth; never store passwords in SQL.
insert into public.academies(id,code,name,is_active)
values ('a0000000-0000-4000-8000-000000000001','SKYTEST','SkyPro Test Academy',true)
on conflict (code) do update set name=excluded.name,is_active=true;

insert into public.classes(academy_id,grade,section)
select a.id, g.grade, 'A'
from public.academies a cross join (values ('6th'),('7th'),('8th'),('9th'),('10th')) as g(grade)
where a.code='SKYTEST'
on conflict (academy_id,grade,section) do nothing;
