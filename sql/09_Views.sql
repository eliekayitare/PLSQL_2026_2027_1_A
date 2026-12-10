create or replace view v_season_rainfall as
select r.district_id,
       d.district_name,
       r.season_code,
       r.season_year,
       round(sum(r.rain_mm), 1) as total_mm,
       count(*) as days_recorded,
       count(*) - count(r.rain_mm) as missing_days,
       rank() over (partition by r.season_code, r.season_year order by sum(r.rain_mm) desc) as wettest_rank,
       rank() over (partition by r.season_code, r.season_year order by sum(r.rain_mm)) as driest_rank
from rainfall_readings r
join districts d on d.district_id = r.district_id
group by r.district_id, d.district_name, r.season_code, r.season_year
having count(*) >= 0.9 * case r.season_code when 'A' then 181 when 'B' then 122 else 62 end;

create or replace view v_crop_recommendations as
select r.district_id,
       d.district_name,
       r.crop_id,
       c.crop_name,
       r.season_code,
       s.season_name,
       r.season_year,
       r.predicted_mm,
       r.rec_level,
       r.reason,
       r.created_at
from crop_recommendations r
join districts d on d.district_id = r.district_id
join crops c on c.crop_id = r.crop_id
join seasons s on s.season_code = r.season_code;

create or replace view v_best_planting_month as
with ranked as (
  select r.district_id,
         r.crop_id,
         r.season_code,
         r.season_year,
         r.predicted_mm,
         r.rec_level,
         r.reason,
         row_number() over (
           partition by r.district_id, r.crop_id, r.season_year
           order by case r.rec_level when 'recommended' then 1 when 'risky' then 2 else 3 end,
                    abs(r.predicted_mm - (n.min_rain_mm + n.max_rain_mm) / 2)
         ) as pick
  from crop_recommendations r
  join crop_season_needs n on n.crop_id = r.crop_id and n.season_code = r.season_code
)
select x.district_id,
       d.district_name,
       c.crop_name,
       x.season_year,
       x.season_code as best_season,
       case
         when x.rec_level = 'not suitable' then 'No safe month without irrigation'
         when x.season_code = 'A' then 'September'
         when x.season_code = 'B' then 'March'
         else 'July'
       end as planting_month,
       x.rec_level,
       x.predicted_mm,
       x.reason
from ranked x
join districts d on d.district_id = x.district_id
join crops c on c.crop_id = x.crop_id
where x.pick = 1;

create or replace view v_alerts_per_year as
select a.district_id,
       d.district_name,
       extract(year from a.alert_date) as alert_year,
       sum(case when a.alert_type = 'drought' then 1 else 0 end) as drought_alerts,
       sum(case when a.alert_type = 'flood' then 1 else 0 end) as flood_alerts,
       sum(case when a.alert_type = 'below_prediction' then 1 else 0 end) as below_prediction_alerts,
       count(*) as total_alerts
from alerts a
join districts d on d.district_id = a.district_id
group by a.district_id, d.district_name, extract(year from a.alert_date);

create or replace view v_yearly_rainfall as
select district_id,
       district_name,
       rain_year,
       round(sum(total_mm), 1) as total_mm,
       sum(missing_days) as missing_days,
       round(sum(total_mm) - lag(sum(total_mm)) over (partition by district_id order by rain_year), 1) as change_from_last_year
from v_monthly_rain
group by district_id, district_name, rain_year
having count(*) = 12;

create or replace view v_rainfall_trend as
select district_id,
       district_name,
       count(*) as years_used,
       min(rain_year) as first_year,
       max(rain_year) as last_year,
       round(avg(total_mm), 1) as average_year_mm,
       round(regr_slope(total_mm, rain_year), 1) as change_mm_per_year,
       case
         when regr_slope(total_mm, rain_year) > 10 then 'getting wetter'
         when regr_slope(total_mm, rain_year) < -10 then 'getting drier'
         else 'about stable'
       end as trend
from v_yearly_rainfall
group by district_id, district_name;

create or replace view v_next_month_forecast as
with next_month as (
  select add_months(trunc(sysdate, 'mm'), 1) as month_start from dual
),
season_of_month as (
  select month_start,
         extract(year from month_start) as pred_year,
         extract(month from month_start) as pred_month,
         case
           when extract(month from month_start) between 3 and 6 then 'B'
           when extract(month from month_start) between 7 and 8 then 'C'
           else 'A'
         end as season_code,
         case
           when extract(month from month_start) <= 2 then extract(year from month_start) - 1
           else extract(year from month_start)
         end as season_year
  from next_month
)
select x.*,
       case
         when x.crops_recommended = 0 then 'high'
         when x.crops_recommended = 1 then 'medium'
         else 'low'
       end as risk_level
from (
  select p.district_id,
         d.district_name,
         to_char(s.month_start, 'yyyy-mm') as forecast_month,
         p.predicted_mm,
         (select v.total_mm
          from v_monthly_rain v
          where v.district_id = p.district_id
          and v.rain_month = s.pred_month
          and v.rain_year = (select max(v2.rain_year) from v_monthly_rain v2
                             where v2.district_id = p.district_id and v2.rain_month = s.pred_month)) as last_actual_same_month_mm,
         s.season_code,
         s.season_year,
         (select count(*)
          from crop_recommendations r
          where r.district_id = p.district_id
          and r.season_code = s.season_code
          and r.season_year = s.season_year
          and r.rec_level = 'recommended') as crops_recommended
  from season_of_month s
  join predictions p on p.pred_year = s.pred_year and p.pred_month = s.pred_month
  join districts d on d.district_id = p.district_id
) x;

create or replace view v_dry_spell_risk as
with drought_alerts as (
  select a.district_id,
         a.crop_id,
         case
           when extract(month from a.alert_date) between 3 and 6 then 'B'
           when extract(month from a.alert_date) between 7 and 8 then 'C'
           else 'A'
         end as season_code
  from alerts a
  where a.alert_type = 'drought'
),
seasons_counted as (
  select district_id, season_code, count(distinct season_year) as seasons_counted
  from rainfall_readings
  group by district_id, season_code
)
select da.district_id,
       d.district_name,
       c.crop_name,
       da.season_code,
       count(*) as drought_alerts,
       sc.seasons_counted,
       round(count(*) / sc.seasons_counted, 2) as alerts_per_season,
       rank() over (partition by da.season_code order by count(*) / sc.seasons_counted desc) as risk_rank
from drought_alerts da
join seasons_counted sc on sc.district_id = da.district_id and sc.season_code = da.season_code
join districts d on d.district_id = da.district_id
join crops c on c.crop_id = da.crop_id
group by da.district_id, d.district_name, c.crop_name, da.season_code, sc.seasons_counted;

create or replace view v_prediction_tests as
select t.district_id,
       d.district_name,
       t.test_year,
       t.test_month,
       t.actual_mm,
       t.seasonal_avg_mm,
       t.linear_reg_mm,
       abs(t.actual_mm - t.seasonal_avg_mm) as seasonal_avg_error,
       abs(t.actual_mm - t.linear_reg_mm) as linear_reg_error
from prediction_tests t
join districts d on d.district_id = t.district_id;

select view_name from user_views order by view_name;

select season_code, season_year,
       max(case when wettest_rank = 1 then district_name || ' (' || total_mm || ' mm)' end) as wettest,
       max(case when driest_rank = 1 then district_name || ' (' || total_mm || ' mm)' end) as driest
from v_season_rainfall
where season_year between 2022 and 2024
group by season_code, season_year
order by season_year, season_code;

select district_name, crop_name, best_season, planting_month, rec_level
from v_best_planting_month
where district_name = 'Musanze' and season_year = 2026
order by crop_name;

select district_name, alert_year, drought_alerts, flood_alerts, total_alerts
from v_alerts_per_year
where alert_year between 2023 and 2025
order by alert_year, drought_alerts desc;

select district_name, average_year_mm, change_mm_per_year, trend
from v_rainfall_trend
order by change_mm_per_year desc;

select district_name, forecast_month, predicted_mm, last_actual_same_month_mm, season_code, season_year, crops_recommended, risk_level
from v_next_month_forecast
order by crops_recommended, district_name;

select risk_rank, district_name, crop_name, season_code, drought_alerts, seasons_counted, alerts_per_season
from v_dry_spell_risk
where season_code = 'A' and risk_rank <= 10
order by risk_rank;