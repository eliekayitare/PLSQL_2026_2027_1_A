create or replace procedure sp_process_staging_crimes is
    v_loaded_count   number := 0;
    v_rejected_count number := 0;
    v_parsed_date    timestamp;
    v_time_window    varchar2(20);
    v_district_id    number;
    v_category_id    number;
    v_reason         varchar2(255);

    cursor c_staging is
        select rowid as rid,
               raw_id,
               case_number,
               incident_date_str,
               block,
               primary_type,
               location_description,
               arrest_flag,
               district_code
        from staging_crimes
        where load_status is null;
begin
    for r in c_staging loop
        v_reason := null;
        v_parsed_date := null;
        v_time_window := null;
        v_district_id := null;
        v_category_id := null;

        if r.case_number is null or trim(r.case_number) is null then
            v_reason := 'Missing case_number';
        end if;

        if v_reason is null then
            begin
                v_parsed_date := to_timestamp(
                    trim(r.incident_date_str),
                    'MM/DD/YYYY HH12:MI:SS AM',
                    'NLS_DATE_LANGUAGE = AMERICAN'
                );
            exception
                when others then
                    begin
                        v_parsed_date := to_timestamp(trim(r.incident_date_str), 'YYYY-MM-DD HH24:MI:SS');
                    exception
                        when others then
                            v_reason := 'Invalid incident_date_str format';
                    end;
            end;
        end if;

        if v_reason is null then
            if extract(hour from v_parsed_date) between 6 and 11 then
                v_time_window := 'Morning';
            elsif extract(hour from v_parsed_date) between 12 and 17 then
                v_time_window := 'Afternoon';
            elsif extract(hour from v_parsed_date) between 18 and 21 then
                v_time_window := 'Evening';
            else
                v_time_window := 'Night';
            end if;
        end if;

        if v_reason is null then
            begin
                select district_id
                into v_district_id
                from districts
                where upper(trim(district_code)) = upper(trim(r.district_code));
            exception
                when no_data_found then
                    v_reason := 'Unknown district_code';
            end;
        end if;

        if v_reason is null then
            begin
                select category_id
                into v_category_id
                from crime_categories
                where upper(trim(primary_type)) = upper(trim(r.primary_type));
            exception
                when no_data_found then
                    v_reason := 'Unknown primary_type';
            end;
        end if;

        if v_reason is null then
            begin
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
                    trim(r.case_number),
                    v_parsed_date,
                    v_time_window,
                    trim(r.block),
                    trim(r.location_description),
                    substr(upper(trim(r.arrest_flag)), 1, 1),
                    v_category_id,
                    v_district_id
                );
            exception
                when dup_val_on_index then
                    v_reason := 'Duplicate case_number';
            end;
        end if;

        if v_reason is null then
            update staging_crimes
            set load_status = 'LOADED',
                rejection_reason = null
            where rowid = r.rid;

            v_loaded_count := v_loaded_count + 1;
        else
            update staging_crimes
            set load_status = 'REJECTED',
                rejection_reason = v_reason
            where rowid = r.rid;

            v_rejected_count := v_rejected_count + 1;
        end if;
    end loop;

    commit;

    dbms_output.put_line('ETL Summary -> Loaded: ' || v_loaded_count || ' | Rejected: ' || v_rejected_count);
end;
/