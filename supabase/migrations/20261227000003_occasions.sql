-- Occasions per country. Hijri dates are computed in the app (Dart hijri
-- package) and users can move them by a day for their local moon sighting.

insert into public.occasions (country, id, name, date_rule, month, day, rule, default_formality, desi) values
  -- Shared by every country: Islamic dates and the wedding events users add themselves.
  ('*', 'ramadan_start', 'Ramadan begins', 'hijri', 9, 1, null, 2, true),
  ('*', 'chaand_raat', 'Chaand Raat', 'hijri', 9, 29, 'eve of eid_ul_fitr', 3, true),
  ('*', 'eid_ul_fitr', 'Eid ul Fitr', 'hijri', 10, 1, null, 4, true),
  ('*', 'eid_ul_adha', 'Eid ul Adha', 'hijri', 12, 10, null, 4, true),
  ('*', 'dholki', 'Dholki', 'personal', null, null, null, 2, true),
  ('*', 'mehndi', 'Mehndi', 'personal', null, null, null, 4, true),
  ('*', 'nikah', 'Nikah', 'personal', null, null, null, 5, true),
  ('*', 'baraat', 'Baraat', 'personal', null, null, null, 5, true),
  ('*', 'walima', 'Walima', 'personal', null, null, null, 5, true),
  ('*', 'funeral', 'Funeral', 'personal', null, null, null, 2, false),
  ('*', 'wedding', 'Wedding', 'personal', null, null, null, 5, false),
  ('*', 'party', 'Party', 'personal', null, null, null, 3, false),
  -- Pakistan
  ('PK', 'independence_day', 'Independence Day (14 August)', 'fixed', 8, 14, null, 2, true),
  ('PK', 'pakistan_day', 'Pakistan Day', 'fixed', 3, 23, null, 2, true),
  ('PK', 'basant', 'Basant', 'movable', null, null, 'spring, set by city', 2, true),
  -- United Kingdom
  ('GB', 'christmas', 'Christmas', 'fixed', 12, 25, null, 3, false),
  ('GB', 'new_year', 'New Year''s Eve', 'fixed', 12, 31, null, 4, false),
  ('GB', 'bonfire_night', 'Bonfire Night', 'fixed', 11, 5, null, 1, false),
  ('GB', 'diwali', 'Diwali', 'movable', null, null, 'lunisolar', 4, true),
  ('GB', 'royal_ascot', 'Races and garden parties', 'movable', null, null, 'june', 4, false),
  -- United States
  ('US', 'christmas', 'Christmas', 'fixed', 12, 25, null, 3, false),
  ('US', 'new_year', 'New Year''s Eve', 'fixed', 12, 31, null, 4, false),
  ('US', 'thanksgiving', 'Thanksgiving', 'movable', null, null, '4th thu nov', 3, false),
  ('US', 'halloween', 'Halloween', 'fixed', 10, 31, null, 1, false),
  ('US', 'independence_day', 'Fourth of July', 'fixed', 7, 4, null, 1, false),
  ('US', 'prom', 'Prom', 'personal', null, null, null, 5, false),
  ('US', 'diwali', 'Diwali', 'movable', null, null, 'lunisolar', 4, true),
  -- Canada
  ('CA', 'christmas', 'Christmas', 'fixed', 12, 25, null, 3, false),
  ('CA', 'new_year', 'New Year''s Eve', 'fixed', 12, 31, null, 4, false),
  ('CA', 'thanksgiving', 'Thanksgiving', 'movable', null, null, '2nd mon oct', 3, false),
  ('CA', 'halloween', 'Halloween', 'fixed', 10, 31, null, 1, false),
  ('CA', 'canada_day', 'Canada Day', 'fixed', 7, 1, null, 1, false),
  ('CA', 'prom', 'Prom', 'personal', null, null, null, 5, false),
  ('CA', 'diwali', 'Diwali', 'movable', null, null, 'lunisolar', 4, true),
  -- Australia (Christmas is in summer: the weather logic handles that)
  ('AU', 'christmas', 'Christmas', 'fixed', 12, 25, null, 3, false),
  ('AU', 'new_year', 'New Year''s Eve', 'fixed', 12, 31, null, 4, false),
  ('AU', 'australia_day', 'Australia Day', 'fixed', 1, 26, null, 1, false),
  ('AU', 'melbourne_cup', 'Melbourne Cup', 'movable', null, null, '1st tue nov', 4, false),
  ('AU', 'diwali', 'Diwali', 'movable', null, null, 'lunisolar', 4, true);
