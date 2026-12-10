create or replace package pkg_safety_admin as
    procedure update_district_alert (
        p_district_id in number,
        p_alert_status in varchar2
    );

    procedure update_crime_severity (
        p_category_id in number,
        p_severity_level in number
    );

    procedure delete_closed_incident (
        p_incident_id in number
    );

    procedure refresh_safety_summary;
end;
/

create or replace package body pkg_safety_admin as
    procedure update_district_alert (
        p_district_id in number,
        p_alert_status in varchar2
    ) is
        v_status varchar2(20);
    begin
        if p_district_id is null then
            raise_application_error(-20020, 'district id is required');
        end if;

        v_status := upper(trim(p_alert_status));

        if v_status not in ('NORMAL', 'ELEVATED', 'HIGH ALERT') then
            raise_application_error(-20021, 'invalid alert status');
        end if;

        update districts
        set alert_status = v_status
        where district_id = p_district_id;

        if sql%rowcount = 0 then
            raise_application_error(-20022, 'district id not found');
        end if;

        commit;
    end;

    procedure update_crime_severity (
        p_category_id in number,
        p_severity_level in number
    ) is
    begin
        if p_category_id is null then
            raise_application_error(-20023, 'category id is required');
        end if;

        if p_severity_level is null or p_severity_level not between 1 and 5 then
            raise_application_error(-20024, 'severity level must be between 1 and 5');
        end if;

        update crime_categories
        set severity_level = p_severity_level
        where category_id = p_category_id;

        if sql%rowcount = 0 then
            raise_application_error(-20025, 'category id not found');
        end if;

        commit;
    end;

    procedure delete_closed_incident (
        p_incident_id in number
    ) is
    begin
        if p_incident_id is null then
            raise_application_error(-20026, 'incident id is required');
        end if;

        delete from incidents
        where incident_id = p_incident_id;

        if sql%rowcount = 0 then
            raise_application_error(-20027, 'incident id not found');
        end if;

        commit;
    end;

    procedure refresh_safety_summary is
    begin
        delete from district_safety_summary;

        insert into district_safety_summary (
            summary_id,
            district_id,
            time_window,
            total_incidents,
            arrest_rate_pct,
            last_updated
        )
        select
            rownum,
            i.district_id,
            i.time_window,
            count(*),
            fn_arrest_rate_pct(i.district_id),
            systimestamp
        from incidents i
        group by i.district_id, i.time_window;

        commit;
    end;
end;
/