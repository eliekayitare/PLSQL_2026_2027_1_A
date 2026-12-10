create or replace package pkg_incident_intake as
    procedure log_incident (
        p_case_number in varchar2,
        p_incident_ts in timestamp,
        p_street_block in varchar2,
        p_location_type in varchar2,
        p_arrest_made in char,
        p_category_id in number,
        p_district_id in number
    );

    procedure update_arrest_status (
        p_incident_id in number,
        p_arrest_made in char
    );
end;
/
-- body 
create or replace package body pkg_incident_intake as
    procedure validate_incident_inputs (
        p_case_number in varchar2,
        p_incident_ts in timestamp,
        p_street_block in varchar2,
        p_arrest_made in char,
        p_category_id in number,
        p_district_id in number
    ) is
        v_cat_exists number := 0;
        v_dist_exists number := 0;
        v_case_exists number := 0;
    begin
        if p_case_number is null or trim(p_case_number) is null then
            raise_application_error(-20001, 'case number is required');
        end if;

        if p_incident_ts is null then
            raise_application_error(-20002, 'incident timestamp is required');
        end if;

        if p_incident_ts > systimestamp then
            raise_application_error(-20003, 'incident timestamp cannot be in the future');
        end if;

        if p_street_block is null or trim(p_street_block) is null then
            raise_application_error(-20004, 'street block is required');
        end if;

        if p_arrest_made is null or upper(trim(p_arrest_made)) not in ('Y', 'N') then
            raise_application_error(-20005, 'arrest flag must be y or n');
        end if;

        select count(*)
        into v_cat_exists
        from crime_categories
        where category_id = p_category_id;

        if v_cat_exists = 0 then
            raise_application_error(-20006, 'invalid crime category id');
        end if;

        select count(*)
        into v_dist_exists
        from districts
        where district_id = p_district_id;

        if v_dist_exists = 0 then
            raise_application_error(-20007, 'invalid district id');
        end if;

        select count(*)
        into v_case_exists
        from incidents
        where upper(trim(case_number)) = upper(trim(p_case_number));

        if v_case_exists > 0 then
            raise_application_error(-20008, 'duplicate case number is not allowed');
        end if;
    end;

    procedure log_incident (
        p_case_number in varchar2,
        p_incident_ts in timestamp,
        p_street_block in varchar2,
        p_location_type in varchar2,
        p_arrest_made in char,
        p_category_id in number,
        p_district_id in number
    ) is
        v_time_window varchar2(20);
        v_arrest_flag char(1);
    begin
        validate_incident_inputs(
            p_case_number => p_case_number,
            p_incident_ts => p_incident_ts,
            p_street_block => p_street_block,
            p_arrest_made => p_arrest_made,
            p_category_id => p_category_id,
            p_district_id => p_district_id
        );

        v_time_window := fn_classify_time_window(p_incident_ts);
        v_arrest_flag := upper(trim(p_arrest_made));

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
        ) values (
            incidents_seq.nextval,
            upper(trim(p_case_number)),
            p_incident_ts,
            v_time_window,
            upper(trim(p_street_block)),
            trim(p_location_type),
            v_arrest_flag,
            p_category_id,
            p_district_id
        );

        commit;
    end;

    procedure update_arrest_status (
        p_incident_id in number,
        p_arrest_made in char
    ) is
        v_arrest_flag char(1);
    begin
        if p_incident_id is null then
            raise_application_error(-20009, 'incident id is required');
        end if;

        if p_arrest_made is null or upper(trim(p_arrest_made)) not in ('Y', 'N') then
            raise_application_error(-20005, 'arrest flag must be y or n');
        end if;

        v_arrest_flag := upper(trim(p_arrest_made));

        update incidents
        set arrest_made = v_arrest_flag
        where incident_id = p_incident_id;

        if sql%rowcount = 0 then
            raise_application_error(-20010, 'incident id not found');
        end if;

        commit;
    end;
end;
/