create or replace function fn_arrest_rate_pct (
    p_district_id in number
) return number
is
    v_total_count number := 0;
    v_arrest_count number := 0;
    v_rate_pct number(5,2) := 0;
begin
    if p_district_id is null then
        return 0;
    end if;

    select
        count(*),
        sum(case when arrest_made = 'Y' then 1 else 0 end)
    into
        v_total_count,
        v_arrest_count
    from incidents
    where district_id = p_district_id;

    if v_total_count = 0 or v_arrest_count is null then
        return 0;
    end if;

    v_rate_pct := round((v_arrest_count * 100.0) / v_total_count, 2);

    return v_rate_pct;
exception
    when no_data_found then
        return 0;
end;
/