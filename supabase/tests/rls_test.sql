-- Run after bootstrap.sql and the migrations. Fails loudly on the first broken expectation.
\set ON_ERROR_STOP on

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000a', 'ayesha@example.org', '{"name": "Ayesha"}'),
  ('00000000-0000-0000-0000-00000000000b', 'bilal@example.org', '{}');

-- Sign-up trigger made a profile, style profile and closet for each.
do $$ begin
  assert (select count(*) from public.profiles) = 2, 'profiles';
  assert (select display_name from public.profiles where id = '00000000-0000-0000-0000-00000000000a') = 'Ayesha';
  assert (select count(*) from public.closets where kind = 'main') = 2, 'closets';
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000a';

insert into public.items (owner_id, closet_id, category, role, colours, price)
select auth.uid(), id, 'kameez', 'top', '{pink}', 4500 from public.closets where owner_id = auth.uid();
insert into public.outfits (id, owner_id, name) values ('10000000-0000-0000-0000-000000000001', auth.uid(), 'Eid');
insert into public.outfit_items (outfit_id, item_id, owner_id)
select '10000000-0000-0000-0000-000000000001', id, auth.uid() from public.items;
insert into public.wear_logs (owner_id, outfit_id, date) values
  (auth.uid(), '10000000-0000-0000-0000-000000000001', '2026-03-20'),
  (auth.uid(), '10000000-0000-0000-0000-000000000001', '2026-04-01');

do $$ begin
  assert (select times_worn from public.item_wear_stats) = 2, 'times worn';
  assert (select cost_per_wear from public.item_wear_stats) = 2250, 'cost per wear';
end $$;

-- Users may edit their own name but not their plan.
update public.profiles set display_name = 'Ayesha K' where id = auth.uid();
do $$ begin
  begin
    update public.profiles set plan = 'expert' where id = auth.uid();
    raise exception 'plan update should be refused';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.profiles set birth_year = extract(year from now())::int - 10 where id = auth.uid();
    raise exception 'under-13 should be refused';
  exception when check_violation then null;
  end;
end $$;

-- Storage: own folder only.
insert into storage.objects (bucket_id, name) values ('closet', '00000000-0000-0000-0000-00000000000a/items/1.jpg');
do $$ begin
  begin
    insert into storage.objects (bucket_id, name) values ('closet', '00000000-0000-0000-0000-00000000000b/x.jpg');
    raise exception 'writing into another user folder should be refused';
  exception when insufficient_privilege then null;
  end;
end $$;

-- Bilal sees none of Ayesha's rows and cannot attach to them.
set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000b';
do $$
declare a_closet uuid;
begin
  assert (select count(*) from public.items) = 0, 'items leak';
  assert (select count(*) from public.outfits) = 0, 'outfits leak';
  assert (select count(*) from public.profiles) = 1, 'profiles leak';
  assert (select count(*) from public.closets) = 1, 'closets leak';
  assert (select count(*) from storage.objects) = 0, 'files leak';
  assert (select count(*) from public.occasions where country in ('PK', '*')) > 10, 'occasions readable';
  -- Pretend Bilal learned Ayesha's closet id: inserting into it must fail.
  reset role;
  select id into a_closet from public.closets where owner_id = '00000000-0000-0000-0000-00000000000a';
  set role authenticated;
  begin
    insert into public.items (owner_id, closet_id, category, role) values (auth.uid(), a_closet, 'kurta', 'top');
    raise exception 'cross-owner closet insert should be refused';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.items (owner_id, closet_id, category, role)
      values ('00000000-0000-0000-0000-00000000000a', a_closet, 'kurta', 'top');
    raise exception 'insert as another owner should be refused';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.weather_cache (lat, lon, expires_at, forecast) values (1, 1, now(), '{}');
    raise exception 'weather cache should be service-only';
  exception when insufficient_privilege then null;
  end;
end $$;

reset role;
\echo 'RLS tests passed'
