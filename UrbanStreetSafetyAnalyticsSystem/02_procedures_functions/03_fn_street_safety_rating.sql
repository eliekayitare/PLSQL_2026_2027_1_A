create or replace function fn_street_safety_rating (
    p_district_id in number,
    p_time_window in varchar2
) return varchar2
is
    v_total_incidents number := 0;
    v_alert_status districts.alert_status%type;
    v_high_sev_count number := 0;
    v_rating varchar2(20);
begin
    if p_district_id is null or p_time_window is null then
        return 'MODERATE';
    end if;

    select
        nvl(s.total_incidents, 0),
        nvl(d.alert_status, 'NORMAL')
    into
        v_total_incidents,
        v_alert_status
    from districts d
    left join district_safety_summary s
        on d.district_id = s.district_id
       and upper(trim(s.time_window)) = upper(trim(p_time_window))
    where d.district_id = p_district_id;

    select count(*)
    into v_high_sev_count
    from incidents i
    join crime_categories c
        on i.category_id = c.category_id
    where i.district_id = p_district_id
      and upper(i.time_window) = upper(trim(p_time_window))
      and c.severity_level >= 4;

    if v_alert_status = 'HIGH ALERT' or v_high_sev_count >= 500 or v_total_incidents >= 2500 then
        v_rating := 'CAUTION';
    elsif v_alert_status = 'ELEVATED' or v_high_sev_count >= 150 or v_total_incidents >= 1000 then
        v_rating := 'MODERATE';
    else
        v_rating := 'SAFE';
    end if;

    return v_rating;
exception
    when no_data_found then
        return 'MODERATE';
end;
/