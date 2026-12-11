create or replace view vw_timewindow_crime_analytics as
select
    i.time_window,
    c.primary_type,
    c.severity_level,
    count(i.incident_id) as incident_count,
    sum(case when i.arrest_made = 'Y' then 1 else 0 end) as arrests_made
from incidents i
join crime_categories c on c.category_id = i.category_id
group by i.time_window, c.primary_type, c.severity_level;