create or replace function fn_current_alert_level (
    p_district_id in number
) return varchar2
is
    v_alert_status districts.alert_status%type;
begin
    if p_district_id is null then
        return 'NORMAL';
    end if;

    select alert_status
    into v_alert_status
    from districts
    where district_id = p_district_id;

    return nvl(v_alert_status, 'NORMAL');
exception
    when no_data_found then
        return 'NORMAL';
end;
/