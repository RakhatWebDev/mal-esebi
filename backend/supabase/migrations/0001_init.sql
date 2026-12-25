-- Tables of Mal esebi. Column names and values are the same as in
-- contracts/sync.schema.json and in the phone database.
--
-- Row level security is on and there are no policies yet (task T04), so only
-- the service role can read or write until they are added.

create type public.species as enum ('cattle', 'sheep');
create type public.sex as enum ('f', 'm');
create type public.weighing_source as enum ('scale', 'photo', 'manual_estimate');
create type public.photo_kind as enum ('side', 'back', 'depth');
create type public.member_role as enum ('owner', 'worker');

create table public.farms (
  id uuid primary key,
  name text not null,
  region text not null default 'ЗКО, Казталовский р-н',
  join_code text not null unique check (join_code ~ '^[A-Z0-9]{6}$'),
  settings jsonb not null default '{"calf_until_months": 12, "steer_until_months": 24, "heifer_until_months": 30}',
  field_ts jsonb not null default '{}',
  created_at timestamptz not null default now()
);

create table public.farm_members (
  farm_id uuid not null references public.farms (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role public.member_role not null,
  display_name text,
  created_at timestamptz not null default now(),
  primary key (farm_id, user_id)
);
create index farm_members_user on public.farm_members (user_id);

create table public.animals (
  id uuid primary key,
  farm_id uuid not null references public.farms (id) on delete cascade,
  tag text not null check (tag = btrim(tag) and char_length(tag) between 1 and 40),
  species public.species not null,
  sex public.sex not null,
  breed text,
  birth_date date,
  birth_approx boolean not null default false,
  mother_tag text,
  inzh text,
  purchase_date date,
  sale_date date,
  breeding_status text,
  -- No foreign key: the photo row can arrive later.
  photo_id uuid,
  -- 20 KB of image is about 27 KB of base64.
  avatar text check (octet_length(avatar) <= 28000),
  notes text,
  is_example boolean not null default false,
  tag_conflict boolean not null default false,
  deleted_at timestamptz,
  field_ts jsonb not null default '{}',
  updated_at timestamptz not null default now(),
  updated_by uuid,
  server_seq bigint not null,
  unique (farm_id, id)
);
create index animals_pull on public.animals (farm_id, server_seq);
-- Not unique: two phones can give the same tag offline. Both rows are kept and
-- marked with tag_conflict.
create index animals_tag on public.animals (farm_id, tag) where deleted_at is null;

create table public.weighings (
  id uuid primary key,
  farm_id uuid not null references public.farms (id) on delete cascade,
  animal_id uuid not null,
  date date not null,
  kg numeric(6, 1) not null check (kg > 0 and kg < 1500),
  kg_low numeric(6, 1) check (kg_low <= kg),
  kg_high numeric(6, 1) check (kg_high >= kg),
  source public.weighing_source not null,
  photo_id uuid,
  measurements jsonb,
  model_version text,
  deleted_at timestamptz,
  created_at timestamptz not null,
  created_by uuid,
  server_seq bigint not null,
  -- The pair keeps a row from pointing to an animal of another farm.
  foreign key (farm_id, animal_id) references public.animals (farm_id, id) on delete cascade,
  -- A weight from a photo is never shown without its range.
  constraint weighings_photo_range
    check (source <> 'photo' or (kg_low is not null and kg_high is not null))
);
create index weighings_pull on public.weighings (farm_id, server_seq);
create index weighings_animal on public.weighings (farm_id, animal_id, date desc);

create table public.photos (
  id uuid primary key,
  farm_id uuid not null references public.farms (id) on delete cascade,
  animal_id uuid not null,
  storage_path text,
  taken_at timestamptz not null,
  kind public.photo_kind not null,
  width integer not null check (width > 0),
  height integer not null check (height > 0),
  deleted_at timestamptz,
  server_seq bigint not null,
  foreign key (farm_id, animal_id) references public.animals (farm_id, id) on delete cascade
);
create index photos_pull on public.photos (farm_id, server_seq);
create index photos_animal on public.photos (farm_id, animal_id);

create table public.hay_config (
  farm_id uuid primary key references public.farms (id) on delete cascade,
  days_on_hay integer not null default 180 check (days_on_hay between 0 and 366),
  stock_t numeric(8, 1) not null default 0 check (stock_t >= 0),
  norms jsonb not null default '{"cow": 10, "bull": 16, "heifer": 7, "steer": 6, "calf": 3, "sheep": 1.5}',
  field_ts jsonb not null default '{}',
  server_seq bigint not null
);

-- Every applied operation. Makes a repeated push harmless and keeps the history
-- of who changed what. Rejected operations are not stored, so they can be tried
-- again under the same id.
create table public.op_log (
  op_id uuid primary key,
  farm_id uuid not null references public.farms (id) on delete cascade,
  user_id uuid,
  device_id uuid not null,
  entity text not null check (entity in ('farms', 'animals', 'weighings', 'photos', 'hay_config')),
  entity_id uuid not null,
  patch jsonb not null,
  client_ts timestamptz not null,
  received_at timestamptz not null default now()
);
create index op_log_entity on public.op_log (entity_id, client_ts);
create index op_log_farm on public.op_log (farm_id);

-- The last server_seq given out in each farm.
--
-- The row stays locked until the transaction ends, so numbers of one farm become
-- visible in order and a pull cannot skip a row that was committed late. A push
-- must lock this row first, before it touches other rows, or two pushes can
-- deadlock.
create table public.farm_seq (
  farm_id uuid primary key references public.farms (id) on delete cascade,
  last_seq bigint not null default 0
);

create function public.create_farm_seq() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.farm_seq (farm_id) values (new.id);
  return new;
end
$$;

create trigger farms_create_seq after insert on public.farms
  for each row execute function public.create_farm_seq();

create function public.assign_server_seq() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.farm_seq set last_seq = last_seq + 1
    where farm_id = new.farm_id
    returning last_seq into new.server_seq;
  return new;
end
$$;

create trigger animals_seq before insert or update on public.animals
  for each row execute function public.assign_server_seq();
create trigger weighings_seq before insert or update on public.weighings
  for each row execute function public.assign_server_seq();
create trigger photos_seq before insert or update on public.photos
  for each row execute function public.assign_server_seq();
create trigger hay_config_seq before insert or update on public.hay_config
  for each row execute function public.assign_server_seq();

-- Weighings and photos are never edited: a wrong one is deleted and entered
-- again. Arguments are the columns that may still change.
create function public.allow_changes_only_in() returns trigger
language plpgsql set search_path = '' as $$
declare
  free text[] := tg_argv || array['server_seq'];
begin
  if to_jsonb(new) - free is distinct from to_jsonb(old) - free then
    raise exception 'A row of % cannot be edited: delete it and add a new one', tg_table_name
      using errcode = 'check_violation';
  end if;
  return new;
end
$$;

create trigger weighings_no_edit before update on public.weighings
  for each row execute function public.allow_changes_only_in('deleted_at');
create trigger photos_no_edit before update on public.photos
  for each row execute function public.allow_changes_only_in('deleted_at', 'storage_path');

alter table public.farms enable row level security;
alter table public.farm_members enable row level security;
alter table public.animals enable row level security;
alter table public.weighings enable row level security;
alter table public.photos enable row level security;
alter table public.hay_config enable row level security;
alter table public.op_log enable row level security;
alter table public.farm_seq enable row level security;
