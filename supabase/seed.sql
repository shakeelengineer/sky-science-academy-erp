-- Add starter sections only to the existing Sky Science Academy.
insert into public.classes(academy_id,grade,section)
select a.id, g.grade, 'A'
from public.academies a cross join (values ('1st'),('2nd'),('3rd'),('4th'),('5th'),('6th'),('7th'),('8th'),('9th'),('10th'),('11th'),('12th')) as g(grade)
where a.code='SKYSCI'
on conflict (academy_id,grade,section) do nothing;
