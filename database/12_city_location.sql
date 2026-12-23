-- =====================================================================
-- 12_city_location.sql : D8 – charities and branches that sign up from the
-- app give a city but no coordinates, so matching could never find them.
-- Missing coordinates are now filled with the city centre (approximate).
-- =====================================================================
create table if not exists city_location (
  name text primary key, latitude numeric(9,6) not null, longitude numeric(9,6) not null);
alter table city_location enable row level security;
drop policy if exists read_all on city_location;
create policy read_all on city_location for select to authenticated using (true);

insert into city_location (name, latitude, longitude) values
 ('cairo',30.0444,31.2357),('القاهرة',30.0444,31.2357),('القاهره',30.0444,31.2357),('new cairo',30.0300,31.4700),('nasr city',30.0566,31.3300),('مدينة نصر',30.0566,31.3300),
 ('giza',30.0131,31.2089),('الجيزة',30.0131,31.2089),('الجيزه',30.0131,31.2089),('6th of october',29.9722,30.9500),('اكتوبر',29.9722,30.9500),
 ('alexandria',31.2001,29.9187),('alex',31.2001,29.9187),('الإسكندرية',31.2001,29.9187),('الاسكندرية',31.2001,29.9187),('اسكندرية',31.2001,29.9187),('اسكندريه',31.2001,29.9187),
 ('aswan',24.0889,32.8998),('أسوان',24.0889,32.8998),('اسوان',24.0889,32.8998),
 ('luxor',25.6872,32.6396),('الأقصر',25.6872,32.6396),('الاقصر',25.6872,32.6396),
 ('mansoura',31.0409,31.3785),('المنصورة',31.0409,31.3785),('tanta',30.7865,31.0004),('طنطا',30.7865,31.0004),
 ('port said',31.2653,32.3019),('بورسعيد',31.2653,32.3019),('suez',29.9668,32.5498),('السويس',29.9668,32.5498),
 ('ismailia',30.5965,32.2715),('الإسماعيلية',30.5965,32.2715),('الاسماعيلية',30.5965,32.2715),
 ('zagazig',30.5877,31.5020),('الزقازيق',30.5877,31.5020),('asyut',27.1783,31.1859),('assiut',27.1783,31.1859),('أسيوط',27.1783,31.1859),('اسيوط',27.1783,31.1859),
 ('minya',28.0871,30.7618),('المنيا',28.0871,30.7618),('damanhur',31.0341,30.4682),('دمنهور',31.0341,30.4682),
 ('hurghada',27.2579,33.8116),('الغردقة',27.2579,33.8116),('sharm el sheikh',27.9158,34.3300),('شرم الشيخ',27.9158,34.3300),
 ('faiyum',29.3084,30.8428),('fayoum',29.3084,30.8428),('الفيوم',29.3084,30.8428),('beni suef',29.0744,31.0979),('بني سويف',29.0744,31.0979),
 ('sohag',26.5591,31.6957),('سوهاج',26.5591,31.6957),('qena',26.1551,32.7160),('قنا',26.1551,32.7160),
 ('kafr el sheikh',31.1107,30.9388),('كفر الشيخ',31.1107,30.9388),('damietta',31.4165,31.8133),('دمياط',31.4165,31.8133),
 ('banha',30.4660,31.1858),('بنها',30.4660,31.1858),('shibin el kom',30.5503,31.0106),('شبين الكوم',30.5503,31.0106)
on conflict (name) do nothing;

create or replace function public.fill_city_location()
returns trigger language plpgsql security definer set search_path = public as $$
declare c record;
begin
  if new.latitude is null and new.city is not null then
    select * into c from city_location where name = lower(trim(new.city));
    if found then new.latitude := c.latitude; new.longitude := c.longitude; end if;
  end if;
  return new;
end $$;

drop trigger if exists trg_charity_city_location on charity_profile;
create trigger trg_charity_city_location before insert or update of city, latitude on charity_profile
  for each row execute function public.fill_city_location();
drop trigger if exists trg_branch_city_location on branch;
create trigger trg_branch_city_location before insert or update of city, latitude on branch
  for each row execute function public.fill_city_location();

-- fill the rows that already exist
update charity_profile cp set latitude = c.latitude, longitude = c.longitude
from city_location c where cp.latitude is null and c.name = lower(trim(cp.city));
update branch b set latitude = c.latitude, longitude = c.longitude
from city_location c where b.latitude is null and c.name = lower(trim(b.city));
