-- Manual PRs are stored in exercise_prs; the old per-template rep target
-- column is no longer used by the app.
alter table public.exercise_templates
  drop column if exists pr_rep_count;
