-- Dripd core schema: users, closets, items, outfits, wear logs, events.
-- Every user-owned row carries owner_id so row-level security is one check.

create extension if not exists vector with schema extensions;

-- Users ---------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  -- Minimum age 13 is checked by profiles_min_age below (a CHECK can't use now()).
  birth_year int check (birth_year >= 1900),
  country text not null default 'PK' check (country in ('PK', 'GB', 'US', 'CA', 'AU')),
  city text,
  home_lat double precision,
  home_lon double precision,
  timezone text not null default 'Asia/Karachi',
  units text not null default 'metric' check (units in ('metric', 'imperial')),
  large_text boolean not null default false,
  -- Set only by the server (store receipts, coin purchases); see column grants below.
  plan text not null default 'free' check (plan in ('free', 'basic', 'premium', 'expert')),
  coin_balance int not null default 0 check (coin_balance >= 0),
  onboarded_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.style_profiles (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  wardrobes text[] not null default '{}' check (wardrobes <@ array['menswear', 'womenswear']),
  min_sleeve text not null default 'sleeveless'
    check (min_sleeve in ('sleeveless', 'short', 'elbow', 'three_quarter', 'full')),
  dupatta text not null default 'optional' check (dupatta in ('always', 'optional', 'never')),
  allow_shorts boolean not null default true,
  hijab_always boolean not null default false,
  quiz jsonb not null default '{}',
  -- {"mon": "office", "tue": "office", ..., "fri": "jummah", "sat": "casual"}
  weekday_dress_codes jsonb not null default '{}',
  repeat_days int not null default 3 check (repeat_days between 0 and 60),
  reminder_time time default '07:30',
  updated_at timestamptz not null default now()
);

-- Closets and items -----------------------------------------------------------

create table public.closets (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  name text not null,
  kind text not null default 'main' check (kind in ('main', 'office', 'travel', 'family')),
  -- For family closets: whose clothes these are ("Ammi", "Zara").
  member_name text,
  created_at timestamptz not null default now()
);
create index on public.closets (owner_id);

create table public.sets (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  name text,
  piece_count int not null default 2 check (piece_count between 2 and 3),
  created_at timestamptz not null default now()
);

create table public.items (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  closet_id uuid not null references public.closets (id) on delete cascade,
  -- Category ids come from the tag set (ai-service/dripd_ai/taxonomy.py); the
  -- service validates them, so adding a category needs no migration.
  category text not null,
  role text not null check (role in ('top', 'bottom', 'one_piece', 'layer', 'drape', 'shoes', 'extra')),
  colours text[] not null default '{}',
  pattern text,
  fabric text,
  embroidery text not null default 'none' check (embroidery in ('none', 'light', 'heavy')),
  formality int check (formality between 1 and 5),
  seasons text[] not null default '{}',
  fit text,
  sleeve text check (sleeve in ('sleeveless', 'short', 'elbow', 'three_quarter', 'full')),
  brand text,
  price numeric(12, 2) check (price >= 0),
  currency text,
  bought_on date,
  notes text,
  status text not null default 'clean' check (status in ('clean', 'laundry', 'archived')),
  set_id uuid references public.sets (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on public.items (owner_id, status);
create index on public.items (closet_id);

create table public.item_images (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  item_id uuid not null references public.items (id) on delete cascade,
  -- Paths inside the private "closet" storage bucket: <owner_id>/...
  original_path text,
  cutout_path text,
  embedding extensions.vector(512),
  model_versions jsonb not null default '{}',
  created_at timestamptz not null default now()
);
create index on public.item_images (item_id);
create index on public.item_images using hnsw (embedding extensions.vector_cosine_ops);

-- What the AI guessed versus what the user chose: our labelled desi dataset.
create table public.tag_corrections (
  id bigint generated always as identity primary key,
  owner_id uuid not null references public.profiles (id) on delete cascade,
  item_id uuid not null references public.items (id) on delete cascade,
  field text not null,
  ai_guess text,
  ai_score real,
  user_value text,
  model_versions jsonb not null default '{}',
  created_at timestamptz not null default now()
);

-- Outfits and wearing -------------------------------------------------------------

create table public.outfits (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  name text,
  source text not null default 'user' check (source in ('user', 'daily', 'weekly', 'trip', 'chat')),
  occasion text,
  formality int check (formality between 1 and 5),
  -- Canvas layout from the outfit builder: {"<item_id>": {"x":..,"y":..,"scale":..}}
  layout jsonb not null default '{}',
  created_at timestamptz not null default now()
);
create index on public.outfits (owner_id, created_at desc);

create table public.outfit_items (
  outfit_id uuid not null references public.outfits (id) on delete cascade,
  item_id uuid not null references public.items (id) on delete cascade,
  owner_id uuid not null references public.profiles (id) on delete cascade,
  layer_order int not null default 0,
  primary key (outfit_id, item_id)
);
create index on public.outfit_items (item_id);

create table public.events (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  date date not null,
  title text not null,
  occasion text,
  dress_code text,
  -- Groups a wedding's dholki, mehndi, baraat and walima.
  series_id uuid,
  -- Phone calendar event id, so a re-sync updates instead of duplicating.
  device_event_id text,
  created_at timestamptz not null default now(),
  unique (owner_id, device_event_id)
);
create index on public.events (owner_id, date);

create table public.wear_logs (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  outfit_id uuid not null references public.outfits (id) on delete cascade,
  date date not null,
  -- Planned outfits are logged ahead with worn = false and flipped on the day.
  worn boolean not null default true,
  event_id uuid references public.events (id) on delete set null,
  liked boolean,
  created_at timestamptz not null default now(),
  unique (owner_id, outfit_id, date)
);
create index on public.wear_logs (owner_id, date);

-- Reference data ---------------------------------------------------------------------

create table public.occasions (
  id text not null,
  country text not null check (country in ('PK', 'GB', 'US', 'CA', 'AU', '*')),
  name text not null,
  -- fixed: month/day. hijri: Hijri month/day, users may shift by a day.
  -- movable: a rule such as "4th thu nov". personal: a user's own event (weddings).
  date_rule text not null check (date_rule in ('fixed', 'hijri', 'movable', 'personal')),
  month int,
  day int,
  rule text,
  default_formality int not null check (default_formality between 1 and 5),
  desi boolean not null default false,
  primary key (country, id)
);

-- Written only by the AI service (service role). Coordinates rounded to 2 decimals.
create table public.weather_cache (
  lat numeric(6, 2) not null,
  lon numeric(6, 2) not null,
  fetched_at timestamptz not null default now(),
  expires_at timestamptz not null,
  last_modified text,
  forecast jsonb not null,
  primary key (lat, lon)
);

-- Helpers ------------------------------------------------------------------------------

create or replace function public.touch_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

create or replace function public.check_min_age() returns trigger
language plpgsql as $$
begin
  if new.birth_year is not null and new.birth_year > extract(year from now())::int - 13 then
    raise exception 'Dripd is for ages 13 and up' using errcode = '23514';
  end if;
  return new;
end $$;

create trigger profiles_min_age before insert or update of birth_year on public.profiles
  for each row execute function public.check_min_age();

create trigger items_touch before update on public.items
  for each row execute function public.touch_updated_at();
create trigger style_profiles_touch before update on public.style_profiles
  for each row execute function public.touch_updated_at();

-- New sign-up: a profile, a style profile and a main closet.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name)
    values (new.id, coalesce(new.raw_user_meta_data ->> 'name', split_part(new.email, '@', 1)));
  insert into public.style_profiles (user_id) values (new.id);
  insert into public.closets (owner_id, name, kind) values (new.id, 'My closet', 'main');
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- A row may only point at the owner's own closet, set, item or outfit.
create or replace function public.check_same_owner() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  bad boolean := false;
begin
  if tg_table_name = 'items' then
    bad := not exists (select 1 from public.closets c where c.id = new.closet_id and c.owner_id = new.owner_id)
      or (new.set_id is not null
          and not exists (select 1 from public.sets s where s.id = new.set_id and s.owner_id = new.owner_id));
  elsif tg_table_name in ('item_images', 'tag_corrections') then
    bad := not exists (select 1 from public.items i where i.id = new.item_id and i.owner_id = new.owner_id);
  elsif tg_table_name = 'outfit_items' then
    bad := not exists (select 1 from public.items i where i.id = new.item_id and i.owner_id = new.owner_id)
      or not exists (select 1 from public.outfits o where o.id = new.outfit_id and o.owner_id = new.owner_id);
  elsif tg_table_name = 'wear_logs' then
    bad := not exists (select 1 from public.outfits o where o.id = new.outfit_id and o.owner_id = new.owner_id)
      or (new.event_id is not null
          and not exists (select 1 from public.events e where e.id = new.event_id and e.owner_id = new.owner_id));
  end if;
  if bad then
    raise exception 'referenced row belongs to another user' using errcode = '42501';
  end if;
  return new;
end $$;

create trigger items_owner before insert or update on public.items
  for each row execute function public.check_same_owner();
create trigger item_images_owner before insert or update on public.item_images
  for each row execute function public.check_same_owner();
create trigger tag_corrections_owner before insert or update on public.tag_corrections
  for each row execute function public.check_same_owner();
create trigger outfit_items_owner before insert or update on public.outfit_items
  for each row execute function public.check_same_owner();
create trigger wear_logs_owner before insert or update on public.wear_logs
  for each row execute function public.check_same_owner();

-- Wear stats: times worn, last worn, cost per wear.
create view public.item_wear_stats with (security_invoker = true) as
select
  i.id as item_id,
  i.owner_id,
  count(w.id) filter (where w.worn) as times_worn,
  max(w.date) filter (where w.worn) as last_worn,
  case when count(w.id) filter (where w.worn) > 0 and i.price is not null
       then round(i.price / count(w.id) filter (where w.worn), 2) end as cost_per_wear
from public.items i
left join public.outfit_items oi on oi.item_id = i.id
left join public.wear_logs w on w.outfit_id = oi.outfit_id
group by i.id;
