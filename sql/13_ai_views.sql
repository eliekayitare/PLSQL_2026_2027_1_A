create or replace view v_alert_list as
select d.district_name,
       a.alert_date,
       extract(year from a.alert_date) as alert_year,
       extract(month from a.alert_date) as alert_month,
       a.alert_type,
       c.crop_name,
       a.value_mm,
       a.message
from alerts a
join districts d on d.district_id = a.district_id
left join crops c on c.crop_id = a.crop_id;

create or replace view v_daily_rain as
select d.district_name,
       r.reading_date,
       extract(year from r.reading_date) as rain_year,
       extract(month from r.reading_date) as rain_month,
       r.rain_mm,
       r.temp_max_c,
       r.temp_min_c,
       r.season_code,
       r.season_year,
       r.data_status
from rainfall_readings r
join districts d on d.district_id = r.district_id;

create or replace view v_monthly_predictions as
select d.district_name,
       p.pred_year,
       p.pred_month,
       to_char(to_date(to_char(p.pred_month), 'mm'), 'fmMonth') as month_name,
       p.predicted_mm,
       p.method
from predictions p
join districts d on d.district_id = p.district_id;

create or replace view v_crop_water_needs as
select c.crop_name,
       n.season_code,
       s.season_name,
       n.min_rain_mm,
       n.max_rain_mm,
       n.dry_days_limit,
       n.daily_flood_mm
from crop_season_needs n
join crops c on c.crop_id = n.crop_id
join seasons s on s.season_code = n.season_code;

create or replace view v_district_info as
select d.district_name,
       d.latitude,
       d.longitude,
       d.elevation_m,
       listagg(co.coop_name, ', ') within group (order by co.coop_name) as cooperatives
from districts d
left join cooperatives co on co.district_id = d.district_id
group by d.district_name, d.latitude, d.longitude, d.elevation_m;

grant select on v_alert_list to agrirain_ai;
grant select on v_daily_rain to agrirain_ai;
grant select on v_monthly_predictions to agrirain_ai;
grant select on v_crop_water_needs to agrirain_ai;
grant select on v_district_info to agrirain_ai;

select table_name, privilege
from user_tab_privs_made
where grantee = 'AGRIRAIN_AI'
order by table_name;
