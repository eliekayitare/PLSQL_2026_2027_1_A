insert into district_safety_summary (
    summary_id,
    district_id,
    time_window,
    total_incidents,
    arrest_rate_pct,
    last_updated
)
select
    district_safety_summary_seq.nextval,
    district_id,
    time_window,
    total_incidents,
    arrest_rate_pct,
    systimestamp
from (
    select
        d.district_id,
        i.time_window,
        count(i.incident_id) as total_incidents,
        round(
            (sum(case when i.arrest_made = 'Y' then 1 else 0 end) * 100.0) / nullif(count(i.incident_id), 0),
            2
        ) as arrest_rate_pct
    from incidents i
    join districts d
        on i.district_id = d.district_id
    group by
        d.district_id,
        i.time_window
);

commit;