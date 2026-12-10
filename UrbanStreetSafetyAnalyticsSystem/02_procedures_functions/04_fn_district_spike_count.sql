create or replace function fn_district_spike_count (
    p_district_id in number,
    p_days in number
) return number
is
    v_days number := nvl(p_days, 7);
    v_anchor_ts timestamp;
    v_spike_count number := 0;
begin
    if p_district_id is null or v_days <= 0 then
        return 0;
    end if;

    select max(incident_ts)
    into v_anchor_ts
    from incidents;

    if v_anchor_ts is null then
        return 0;
    end if;

    select count(*)
    into v_spike_count
    from incidents
    where district_id = p_district_id
      and incident_ts >= v_anchor_ts - numtodsinterval(v_days, 'day');

    return nvl(v_spike_count, 0);
exception
    when no_data_found then
        return 0;
end;
/