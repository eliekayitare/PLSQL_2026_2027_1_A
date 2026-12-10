insert into incidents (
    incident_id,
    case_number,
    incident_ts,
    time_window,
    street_block,
    location_type,
    arrest_made,
    category_id,
    district_id
)
select
    incidents_seq.nextval,
    trim(s.case_number),
    to_timestamp(trim(s.incident_date_str), 'MM/DD/YYYY HH:MI:SS AM'),
    'Morning',
    nvl(trim(s.block), 'UNKNOWN'),
    trim(s.location_description),
    case
        when lower(trim(s.arrest_flag)) = 'true' then 'Y'
        else 'N'
    end,
    c.category_id,
    d.district_id
from staging_crimes s
join crime_categories c
    on trim(s.primary_type) = c.primary_type
join districts d
    on trim(s.district_code) = d.district_code
where s.case_number is not null
  and s.incident_date_str is not null
  and s.rowid in (
      select min(s2.rowid)
      from staging_crimes s2
      where s2.case_number is not null
      group by trim(s2.case_number)
  );

commit;