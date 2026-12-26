-- Calving, leaving the herd, replaced tags and hay that decreases by itself.

create type public.left_reason as enum ('sold', 'slaughtered', 'died', 'lost');

alter table public.animals
  -- Nothing used it: left_date and left_reason say the same and more.
  drop column sale_date,
  -- The animal has no official tag yet, the number is temporary.
  add column tag_temp boolean not null default false,
  -- Earlier numbers, without temporary ones.
  add column old_tags text[] not null default '{}',
  add column sire_tag text,
  add column sire_no text,
  add column registered_date date,
  add column ibspr_no text,
  -- Only the month matters, the first day of it is stored.
  add column due_date date,
  add column left_date date,
  add column left_reason public.left_reason,
  -- Tenge per head. There is no check against left_reason: fields are merged one
  -- by one, and it would refuse a change that is right by itself.
  add column sale_price integer check (sale_price >= 0),
  -- Phones always send the two together, so merging cannot separate them.
  add constraint animals_left check ((left_date is null) = (left_reason is null));

-- The number of an animal that left can be given to another one.
drop index public.animals_tag;
create index animals_tag on public.animals (farm_id, tag)
  where deleted_at is null and left_date is null;

alter table public.hay_config
  -- To a kilogram: one decimal would turn a bale of 250 kg into 300.
  alter column stock_t type numeric(9, 3),
  -- The day stock_t was entered for.
  add column stock_date date,
  -- While it is null the stock does not decrease.
  add column feeding_from date,
  add column bale_kg integer check (bale_kg between 1 and 2000),
  add column frost_percent integer not null default 0 check (frost_percent between 0 and 100);

-- Workers may mark that an animal left: they are the first to see a dead one.
-- Only the owner deletes, see 0002_access.sql.
grant update (
  tag_temp, old_tags, sire_tag, sire_no, registered_date, ibspr_no, due_date, left_date,
  left_reason, sale_price
) on public.animals to authenticated;
grant update (stock_date, feeding_from, bale_kg, frost_percent) on public.hay_config to authenticated;
