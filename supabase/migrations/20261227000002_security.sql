-- Row-level security: every user sees and changes only their own rows.

alter table public.profiles enable row level security;
alter table public.style_profiles enable row level security;
alter table public.closets enable row level security;
alter table public.sets enable row level security;
alter table public.items enable row level security;
alter table public.item_images enable row level security;
alter table public.tag_corrections enable row level security;
alter table public.outfits enable row level security;
alter table public.outfit_items enable row level security;
alter table public.events enable row level security;
alter table public.wear_logs enable row level security;
alter table public.occasions enable row level security;
alter table public.weather_cache enable row level security;

create policy "own profile" on public.profiles
  for all to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy "own style" on public.style_profiles
  for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

do $$
declare t text;
begin
  foreach t in array array['closets', 'sets', 'items', 'item_images', 'tag_corrections', 'outfits',
                           'outfit_items', 'events', 'wear_logs'] loop
    execute format(
      'create policy "own rows" on public.%I for all to authenticated
         using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()))', t);
  end loop;
end $$;

create policy "anyone reads occasions" on public.occasions for select to anon, authenticated using (true);
-- weather_cache: no policies, so only the service role (which bypasses RLS) can touch it.

-- Users can't set their own plan or coin balance, or delete their profile row
-- directly (account deletion goes through auth, which cascades).
revoke insert, update, delete on public.profiles from anon, authenticated;
grant update (display_name, birth_year, country, city, home_lat, home_lon, timezone, units, large_text,
              onboarded_at)
  on public.profiles to authenticated;

-- Storage: one private bucket, each user writes under a folder named by their id.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('closet', 'closet', false, 12582912, array['image/jpeg', 'image/png', 'image/webp', 'image/heic'])
on conflict (id) do nothing;

create policy "own closet files read" on storage.objects for select to authenticated
  using (bucket_id = 'closet' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "own closet files write" on storage.objects for insert to authenticated
  with check (bucket_id = 'closet' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "own closet files update" on storage.objects for update to authenticated
  using (bucket_id = 'closet' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "own closet files delete" on storage.objects for delete to authenticated
  using (bucket_id = 'closet' and (storage.foldername(name))[1] = (select auth.uid())::text);
