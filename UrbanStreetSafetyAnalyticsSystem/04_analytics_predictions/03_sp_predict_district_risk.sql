create or replace procedure sp_predict_district_risk (
    p_recent_days in number default 7
) is
    v_recent number;
    v_prior number;
    v_outlook varchar2(20);
begin
    for r in (select district_id, district_name from districts order by district_id) loop
        select count(*)
        into v_recent
        from incidents
        where district_id = r.district_id
          and incident_ts >= systimestamp - p_recent_days;

        select count(*)
        into v_prior
        from incidents
        where district_id = r.district_id
          and incident_ts < systimestamp - p_recent_days
          and incident_ts >= systimestamp - (p_recent_days * 2);

        if v_recent > v_prior and v_recent >= 3 then
            v_outlook := 'HIGH';
        elsif v_recent >= v_prior and v_recent > 0 then
            v_outlook := 'MODERATE';
        else
            v_outlook := 'LOW';
        end if;

        dbms_output.put_line(
            r.district_name || ' | recent: ' || v_recent ||
            ' | prior: ' || v_prior || ' | outlook: ' || v_outlook
        );
    end loop;
end;
/