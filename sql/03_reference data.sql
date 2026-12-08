insert into roles (role_name) values ('farmer');
insert into roles (role_name) values ('officer');
insert into roles (role_name) values ('admin');

insert into districts (district_name, location_id, latitude, longitude, elevation_m) values ('Kigali', 0, -1.933216, 30.071598, 1510);
insert into districts (district_name, location_id, latitude, longitude, elevation_m) values ('Musanze', 1, -1.511424, 29.643707, 1849);
insert into districts (district_name, location_id, latitude, longitude, elevation_m) values ('Huye', 2, -2.636204, 29.735365, 1765);
insert into districts (district_name, location_id, latitude, longitude, elevation_m) values ('Rubavu', 3, -1.652021, 29.191118, 1461);
insert into districts (district_name, location_id, latitude, longitude, elevation_m) values ('Nyagatare', 4, -1.300527, 30.355452, 1352);
insert into districts (district_name, location_id, latitude, longitude, elevation_m) values ('Rwamagana', 5, -1.933216, 30.429594, 1532);

insert into seasons (season_code, season_name, start_month, end_month) values ('A', 'Season A (Sep - Feb)', 9, 2);
insert into seasons (season_code, season_name, start_month, end_month) values ('B', 'Season B (Mar - Jun)', 3, 6);
insert into seasons (season_code, season_name, start_month, end_month) values ('C', 'Season C (Jul - Aug)', 7, 8);

insert into cooperatives (coop_name, district_id) select 'Kigali Urban Farmers Cooperative', district_id from districts where district_name = 'Kigali';
insert into cooperatives (coop_name, district_id) select 'Musanze Potato Growers Cooperative', district_id from districts where district_name = 'Musanze';
insert into cooperatives (coop_name, district_id) select 'Huye Beans Cooperative', district_id from districts where district_name = 'Huye';
insert into cooperatives (coop_name, district_id) select 'Rubavu Hillside Farmers Cooperative', district_id from districts where district_name = 'Rubavu';
insert into cooperatives (coop_name, district_id) select 'Nyagatare Maize Cooperative', district_id from districts where district_name = 'Nyagatare';
insert into cooperatives (coop_name, district_id) select 'Rwamagana Rice Cooperative', district_id from districts where district_name = 'Rwamagana';

insert into crops (crop_name) values ('Maize');
insert into crops (crop_name) values ('Beans');
insert into crops (crop_name) values ('Irish potato');
insert into crops (crop_name) values ('Sorghum');
insert into crops (crop_name) values ('Rice');
insert into crops (crop_name) values ('Soybean');
insert into crops (crop_name) values ('Groundnut');

insert into crop_season_needs (crop_id, season_code, min_rain_mm, max_rain_mm, dry_days_limit, daily_flood_mm)
select c.crop_id, s.season_code,
       case c.crop_name
         when 'Maize' then 500
         when 'Beans' then 300
         when 'Irish potato' then 500
         when 'Sorghum' then 450
         when 'Rice' then 450
         when 'Soybean' then 450
         when 'Groundnut' then 500
       end,
       case c.crop_name
         when 'Maize' then 800
         when 'Beans' then 500
         when 'Irish potato' then 700
         when 'Sorghum' then 650
         when 'Rice' then 700
         when 'Soybean' then 700
         when 'Groundnut' then 700
       end,
       case c.crop_name
         when 'Maize' then 10
         when 'Beans' then 10
         when 'Irish potato' then 10
         when 'Sorghum' then 21
         when 'Rice' then 7
         when 'Soybean' then 12
         when 'Groundnut' then 14
       end,
       case c.crop_name
         when 'Rice' then 80
         else 50
       end
from crops c
cross join seasons s;

insert into app_users (full_name, username, role_id, district_id, coop_id, is_active)
select 'Justine Umutoniwase', 'admin_justine', role_id, null, null, 'Y' from roles where role_name = 'admin';

insert into app_users (full_name, username, role_id, district_id, coop_id, is_active)
select 'Grace Mukamana', 'officer_grace', r.role_id, d.district_id, c.coop_id, 'Y'
from roles r, districts d, cooperatives c
where r.role_name = 'officer' and d.district_name = 'Kigali' and c.coop_name = 'Kigali Urban Farmers Cooperative';

insert into app_users (full_name, username, role_id, district_id, coop_id, is_active)
select 'Eric Habimana', 'officer_eric', r.role_id, d.district_id, c.coop_id, 'Y'
from roles r, districts d, cooperatives c
where r.role_name = 'officer' and d.district_name = 'Musanze' and c.coop_name = 'Musanze Potato Growers Cooperative';

insert into app_users (full_name, username, role_id, district_id, coop_id, is_active)
select 'Paul Nkurunziza', 'officer_paul', r.role_id, d.district_id, c.coop_id, 'N'
from roles r, districts d, cooperatives c
where r.role_name = 'officer' and d.district_name = 'Huye' and c.coop_name = 'Huye Beans Cooperative';

insert into app_users (full_name, username, role_id, district_id, coop_id, is_active)
select 'Jean Bosco Niyonzima', 'farmer_jean', r.role_id, d.district_id, c.coop_id, 'Y'
from roles r, districts d, cooperatives c
where r.role_name = 'farmer' and d.district_name = 'Musanze' and c.coop_name = 'Musanze Potato Growers Cooperative';

insert into app_users (full_name, username, role_id, district_id, coop_id, is_active)
select 'Aline Uwase', 'farmer_aline', r.role_id, d.district_id, c.coop_id, 'Y'
from roles r, districts d, cooperatives c
where r.role_name = 'farmer' and d.district_name = 'Nyagatare' and c.coop_name = 'Nyagatare Maize Cooperative';

insert into app_users (full_name, username, role_id, district_id, coop_id, is_active)
select 'Claude Mugabo', 'farmer_claude', r.role_id, d.district_id, c.coop_id, 'Y'
from roles r, districts d, cooperatives c
where r.role_name = 'farmer' and d.district_name = 'Kigali' and c.coop_name = 'Kigali Urban Farmers Cooperative';

insert into app_users (full_name, username, role_id, district_id, coop_id, is_active)
select 'Divine Ingabire', 'farmer_divine', r.role_id, d.district_id, c.coop_id, 'Y'
from roles r, districts d, cooperatives c
where r.role_name = 'farmer' and d.district_name = 'Rubavu' and c.coop_name = 'Rubavu Hillside Farmers Cooperative';

insert into app_users (full_name, username, role_id, district_id, coop_id, is_active)
select 'Patrick Mugisha', 'farmer_patrick', r.role_id, d.district_id, c.coop_id, 'Y'
from roles r, districts d, cooperatives c
where r.role_name = 'farmer' and d.district_name = 'Huye' and c.coop_name = 'Huye Beans Cooperative';

insert into app_users (full_name, username, role_id, district_id, coop_id, is_active)
select 'Alice Mukeshimana', 'farmer_alice', r.role_id, d.district_id, c.coop_id, 'Y'
from roles r, districts d, cooperatives c
where r.role_name = 'farmer' and d.district_name = 'Rwamagana' and c.coop_name = 'Rwamagana Rice Cooperative';

insert into app_users (full_name, username, role_id, district_id, coop_id, is_active)
select 'Samuel Hakizimana', 'farmer_samuel', r.role_id, d.district_id, c.coop_id, 'N'
from roles r, districts d, cooperatives c
where r.role_name = 'farmer' and d.district_name = 'Nyagatare' and c.coop_name = 'Nyagatare Maize Cooperative';

insert into farmer_crops (user_id, crop_id, season_code, season_year, area_ha)
select u.user_id, c.crop_id, 'A', 2025, 0.50 from app_users u, crops c where u.username = 'farmer_jean' and c.crop_name = 'Irish potato';

insert into farmer_crops (user_id, crop_id, season_code, season_year, area_ha)
select u.user_id, c.crop_id, 'A', 2025, 1.20 from app_users u, crops c where u.username = 'farmer_aline' and c.crop_name = 'Maize';

insert into farmer_crops (user_id, crop_id, season_code, season_year, area_ha)
select u.user_id, c.crop_id, 'B', 2025, 0.75 from app_users u, crops c where u.username = 'farmer_patrick' and c.crop_name = 'Beans';

insert into farmer_crops (user_id, crop_id, season_code, season_year, area_ha)
select u.user_id, c.crop_id, 'B', 2025, 2.00 from app_users u, crops c where u.username = 'farmer_alice' and c.crop_name = 'Rice';

commit;

select u.user_id, u.username, r.role_name, d.district_name, u.is_active
from app_users u
join roles r on r.role_id = u.role_id
left join districts d on d.district_id = u.district_id
order by u.user_id;

select c.crop_name, n.season_code, n.min_rain_mm, n.max_rain_mm, n.dry_days_limit, n.daily_flood_mm
from crop_season_needs n
join crops c on c.crop_id = n.crop_id
order by c.crop_name, n.season_code;

select 'roles' as table_name, count(*) as row_count from roles
union all select 'districts', count(*) from districts
union all select 'seasons', count(*) from seasons
union all select 'cooperatives', count(*) from cooperatives
union all select 'crops', count(*) from crops
union all select 'crop_season_needs', count(*) from crop_season_needs
union all select 'app_users', count(*) from app_users
union all select 'farmer_crops', count(*) from farmer_crops;