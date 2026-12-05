-- Statistics foundations: exercise type and per-workout bodyweight snapshot.
--
-- Exercise type controls how a set's effective weight is calculated. Bodyweight
-- is snapshotted onto the workout so later bodyweight changes do not rewrite
-- historical strength and volume statistics.

alter table public.exercise_templates
  add column if not exists exercise_type text not null default 'weighted';

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'exercise_templates_type_check'
  ) then
    alter table public.exercise_templates
      add constraint exercise_templates_type_check
      check (exercise_type in ('weighted', 'bodyweight', 'assisted'));
  end if;
end $$;

alter table public.workouts
  add column if not exists bodyweight double precision;
