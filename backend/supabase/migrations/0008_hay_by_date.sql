-- Norms, frost and winters are kept with the days from which they act, so every
-- phone can count what was eaten itself and none of them rewrites the stock. For
-- norms the day is a part of the key: {"cow": 10, "cow@2026-12-26": 12}.

alter table public.hay_config
  -- No phone has ever sent these two.
  drop column feeding_from,
  drop column frost_percent,
  -- Days on hay by the first day of a winter, 0 when it was removed.
  add column winters jsonb not null default '{}',
  -- Percent added to the norms by the day from which it acts.
  add column frost jsonb not null default '{}';

grant update (winters, frost) on public.hay_config to authenticated;
