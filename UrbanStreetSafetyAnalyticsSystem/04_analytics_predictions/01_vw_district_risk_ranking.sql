create or replace view vw_district_risk_ranking as
select
    d.district_id,
    d.district_name,
    d.alert_status,
    count(i.incident_id) as total_incidents,
    fn_arrest_rate_pct(d.district_id) as arrest_rate_pct,
    fn_district_spike_count(d.district_id, 7) as recent_spike_count,
    rank() over (order by count(i.incident_id) desc) as risk_rank
from districts d
left join incidents i on i.district_id = d.district_id
group by 
d.district_id, d.district_name, 
d.alert_status, fn_arrest_rate_pct(d.district_id), 
fn_district_spike_count(d.district_id, 7);