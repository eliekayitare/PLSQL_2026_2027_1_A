create or replace package rules_pkg as
  c_max_daily_rain_mm    constant number := 300;
  c_min_temp_c           constant number := -5;
  c_max_temp_c           constant number := 45;
  c_fahrenheit_above     constant number := 45;
  c_max_missing_days     constant number := 10;
  c_risky_margin_pct     constant number := 15;
  c_below_prediction_pct constant number := 50;

  e_unknown_user      exception;
  e_inactive_user     exception;
  e_not_allowed       exception;
  e_wrong_district    exception;
  e_negative_rain     exception;
  e_future_date       exception;
  e_not_found         exception;
  e_missing_data      exception;
  e_already_loaded    exception;
  e_duplicate_reading exception;
  e_duplicate_crop    exception;
  e_bad_threshold     exception;
  e_bad_value         exception;

  pragma exception_init(e_unknown_user, -20000);
  pragma exception_init(e_inactive_user, -20001);
  pragma exception_init(e_not_allowed, -20002);
  pragma exception_init(e_wrong_district, -20003);
  pragma exception_init(e_negative_rain, -20004);
  pragma exception_init(e_future_date, -20005);
  pragma exception_init(e_not_found, -20006);
  pragma exception_init(e_missing_data, -20007);
  pragma exception_init(e_already_loaded, -20008);
  pragma exception_init(e_duplicate_reading, -20009);
  pragma exception_init(e_duplicate_crop, -20010);
  pragma exception_init(e_bad_threshold, -20011);
  pragma exception_init(e_bad_value, -20012);
end rules_pkg;
/

create or replace package actions_pkg as
  procedure add_reading(p_user_id in number, p_district_id in number, p_reading_date in date, p_rain_mm in number, p_temp_max in number default null, p_temp_min in number default null);
  procedure update_rain(p_user_id in number, p_reading_id in number, p_rain_mm in number);
  procedure delete_reading(p_user_id in number, p_reading_id in number);
  procedure record_crop(p_user_id in number, p_crop_id in number, p_season_code in varchar2, p_season_year in number, p_area_ha in number);
  procedure set_user_active(p_user_id in number, p_target_user_id in number, p_is_active in varchar2);
  procedure update_crop_need(p_user_id in number, p_crop_id in number, p_season_code in varchar2, p_min_rain_mm in number, p_max_rain_mm in number, p_dry_days_limit in number, p_daily_flood_mm in number);
  function get_monthly_rainfall(p_user_id in number, p_district_id in number, p_year in number) return sys_refcursor;
  function compare_districts(p_user_id in number, p_season_code in varchar2, p_season_year in number) return sys_refcursor;
end actions_pkg;
/

create or replace package body actions_pkg as

  procedure check_district_exists(p_district_id in number) is
    v_count number;
  begin
    select count(*) into v_count from districts where district_id = p_district_id;
    if v_count = 0 then
      raise_application_error(-20006, 'District ' || p_district_id || ' does not exist.');
    end if;
  end check_district_exists;

  procedure check_rain_value(p_rain_mm in number) is
  begin
    if p_rain_mm is null then
      raise_application_error(-20012, 'Rainfall value is required.');
    elsif p_rain_mm < 0 then
      raise_application_error(-20004, 'Rainfall cannot be negative (' || p_rain_mm || ' mm), rule R4.');
    elsif p_rain_mm > rules_pkg.c_max_daily_rain_mm then
      raise_application_error(-20012, 'Rainfall of ' || p_rain_mm || ' mm is above the daily limit of ' || rules_pkg.c_max_daily_rain_mm || ' mm.');
    end if;
  end check_rain_value;

  procedure add_reading(p_user_id in number, p_district_id in number, p_reading_date in date, p_rain_mm in number, p_temp_max in number default null, p_temp_min in number default null) is
  begin
    security_pkg.check_access(p_user_id, 'add_reading');
    check_district_exists(p_district_id);
    check_rain_value(p_rain_mm);

    if trunc(p_reading_date) > trunc(sysdate) then
      raise_application_error(-20005, 'Reading date ' || to_char(p_reading_date, 'yyyy-mm-dd') || ' cannot be in the future, rule R4.');
    end if;

    insert into rainfall_readings (district_id, reading_date, rain_mm, temp_max_c, temp_min_c, data_status)
    values (p_district_id, trunc(p_reading_date), p_rain_mm, p_temp_max, p_temp_min, 'clean');
    commit;
    dbms_output.put_line('Reading saved: district ' || p_district_id || ', ' || to_char(p_reading_date, 'yyyy-mm-dd') || ', ' || p_rain_mm || ' mm.');
  exception
    when dup_val_on_index then
      raise_application_error(-20009, 'A reading already exists for district ' || p_district_id || ' on ' || to_char(p_reading_date, 'yyyy-mm-dd') || '. Use update_rain instead.');
  end add_reading;

  procedure update_rain(p_user_id in number, p_reading_id in number, p_rain_mm in number) is
  begin
    security_pkg.check_access(p_user_id, 'edit_reading');
    check_rain_value(p_rain_mm);

    update rainfall_readings
    set rain_mm = p_rain_mm,
        data_status = 'fixed'
    where reading_id = p_reading_id;

    if sql%rowcount = 0 then
      raise_application_error(-20006, 'Reading ' || p_reading_id || ' does not exist.');
    end if;
    commit;
    dbms_output.put_line('Reading ' || p_reading_id || ' updated to ' || p_rain_mm || ' mm.');
  end update_rain;

  procedure delete_reading(p_user_id in number, p_reading_id in number) is
  begin
    security_pkg.check_access(p_user_id, 'delete_reading');

    delete from rainfall_readings where reading_id = p_reading_id;

    if sql%rowcount = 0 then
      raise_application_error(-20006, 'Reading ' || p_reading_id || ' does not exist.');
    end if;
    commit;
    dbms_output.put_line('Reading ' || p_reading_id || ' deleted.');
  end delete_reading;

  procedure record_crop(p_user_id in number, p_crop_id in number, p_season_code in varchar2, p_season_year in number, p_area_ha in number) is
    v_active crops.is_active%type;
  begin
    security_pkg.check_access(p_user_id, 'record_crop');

    begin
      select is_active into v_active from crops where crop_id = p_crop_id;
    exception
      when no_data_found then
        raise_application_error(-20006, 'Crop ' || p_crop_id || ' does not exist.');
    end;

    if v_active = 'N' then
      raise_application_error(-20012, 'Crop ' || p_crop_id || ' is no longer active.');
    end if;

    if p_area_ha is null or p_area_ha <= 0 then
      raise_application_error(-20012, 'Area must be greater than zero hectares.');
    end if;

    insert into farmer_crops (user_id, crop_id, season_code, season_year, area_ha)
    values (p_user_id, p_crop_id, upper(p_season_code), p_season_year, p_area_ha);
    commit;
    dbms_output.put_line('Crop recorded for ' || security_pkg.g_current_user || ': crop ' || p_crop_id || ', season ' || upper(p_season_code) || ' ' || p_season_year || ', ' || p_area_ha || ' ha.');
  exception
    when dup_val_on_index then
      raise_application_error(-20010, 'This crop is already recorded for season ' || upper(p_season_code) || ' ' || p_season_year || '.');
  end record_crop;

  procedure set_user_active(p_user_id in number, p_target_user_id in number, p_is_active in varchar2) is
  begin
    security_pkg.check_access(p_user_id, 'manage_users');

    if p_user_id = p_target_user_id then
      raise_application_error(-20012, 'An admin cannot change the status of their own account.');
    end if;

    if upper(p_is_active) not in ('Y', 'N') then
      raise_application_error(-20012, 'Status must be Y or N.');
    end if;

    update app_users set is_active = upper(p_is_active) where user_id = p_target_user_id;

    if sql%rowcount = 0 then
      raise_application_error(-20006, 'User ' || p_target_user_id || ' does not exist.');
    end if;
    commit;
    dbms_output.put_line('User ' || p_target_user_id || ' status set to ' || upper(p_is_active) || '.');
  end set_user_active;

  procedure update_crop_need(p_user_id in number, p_crop_id in number, p_season_code in varchar2, p_min_rain_mm in number, p_max_rain_mm in number, p_dry_days_limit in number, p_daily_flood_mm in number) is
  begin
    security_pkg.check_access(p_user_id, 'manage_thresholds');

    if p_min_rain_mm < 0 or p_min_rain_mm >= p_max_rain_mm then
      raise_application_error(-20011, 'Minimum rain (' || p_min_rain_mm || ') must be zero or more and lower than maximum rain (' || p_max_rain_mm || ').');
    end if;

    if p_dry_days_limit <= 0 or p_daily_flood_mm <= 0 then
      raise_application_error(-20011, 'Dry days limit and flood limit must be greater than zero.');
    end if;

    update crop_season_needs
    set min_rain_mm = p_min_rain_mm,
        max_rain_mm = p_max_rain_mm,
        dry_days_limit = p_dry_days_limit,
        daily_flood_mm = p_daily_flood_mm
    where crop_id = p_crop_id
    and season_code = upper(p_season_code);

    if sql%rowcount = 0 then
      raise_application_error(-20006, 'No threshold found for crop ' || p_crop_id || ' in season ' || upper(p_season_code) || '.');
    end if;
    commit;
    dbms_output.put_line('Thresholds updated for crop ' || p_crop_id || ', season ' || upper(p_season_code) || '.');
  end update_crop_need;

  function get_monthly_rainfall(p_user_id in number, p_district_id in number, p_year in number) return sys_refcursor is
    v_result sys_refcursor;
  begin
    security_pkg.check_access(p_user_id, 'view_rainfall');
    check_district_exists(p_district_id);
    security_pkg.check_district(p_user_id, p_district_id);

    open v_result for
      select d.district_name,
             to_char(r.reading_date, 'yyyy-mm') as month,
             round(sum(r.rain_mm), 1) as total_rain_mm,
             count(r.rain_mm) as days_with_data,
             count(*) - count(r.rain_mm) as missing_days
      from rainfall_readings r
      join districts d on d.district_id = r.district_id
      where r.district_id = p_district_id
      and extract(year from r.reading_date) = p_year
      group by d.district_name, to_char(r.reading_date, 'yyyy-mm')
      order by month;
    return v_result;
  end get_monthly_rainfall;

  function compare_districts(p_user_id in number, p_season_code in varchar2, p_season_year in number) return sys_refcursor is
    v_result sys_refcursor;
  begin
    security_pkg.check_access(p_user_id, 'compare_districts');

    open v_result for
      select rank() over (order by sum(r.rain_mm) desc) as rain_rank,
             d.district_name,
             round(sum(r.rain_mm), 1) as total_rain_mm,
             count(*) - count(r.rain_mm) as missing_days
      from rainfall_readings r
      join districts d on d.district_id = r.district_id
      where r.season_code = upper(p_season_code)
      and r.season_year = p_season_year
      group by d.district_name
      order by rain_rank;
    return v_result;
  end compare_districts;

end actions_pkg;
/

insert into role_permissions (role_id, action_name)
select role_id, 'add_reading' from roles where role_name = 'admin';

commit;

set serveroutput on size unlimited

declare
  v_admin    number;
  v_grace    number;
  v_paul     number;
  v_jean     number;
  v_aline    number;
  v_kigali   number;
  v_musanze  number;
  v_nyagat   number;
  v_beans    number;
  v_maize    number;
  v_reading  number;
  v_new_id   number;
  v_cur      sys_refcursor;
  v_rank     number;
  v_name     varchar2(50);
  v_month    varchar2(7);
  v_total    number;
  v_days     number;
  v_missing  number;

  procedure title(p_text in varchar2) is
  begin
    dbms_output.put_line('');
    dbms_output.put_line('--- ' || p_text || ' ---');
  end;

  procedure blocked(p_message in varchar2) is
  begin
    dbms_output.put_line('BLOCKED : ' || p_message);
  end;
begin
  select user_id into v_admin from app_users where username = 'admin_justine';
  select user_id into v_grace from app_users where username = 'officer_grace';
  select user_id into v_paul from app_users where username = 'officer_paul';
  select user_id into v_jean from app_users where username = 'farmer_jean';
  select user_id into v_aline from app_users where username = 'farmer_aline';
  select district_id into v_kigali from districts where district_name = 'Kigali';
  select district_id into v_musanze from districts where district_name = 'Musanze';
  select district_id into v_nyagat from districts where district_name = 'Nyagatare';
  select crop_id into v_beans from crops where crop_name = 'Beans';
  select crop_id into v_maize from crops where crop_name = 'Maize';

  title('R2: a farmer tries to add a reading');
  begin actions_pkg.add_reading(v_aline, v_kigali, date '2025-12-01', 10); exception when others then blocked(sqlerrm); end;

  title('R4: admin enters -500 mm');
  begin actions_pkg.add_reading(v_admin, v_kigali, date '2025-12-01', -500); exception when others then blocked(sqlerrm); end;

  title('R4: admin enters a future date');
  begin actions_pkg.add_reading(v_admin, v_kigali, date '2030-01-01', 12); exception when others then blocked(sqlerrm); end;

  title('Duplicate: admin adds a day that already exists');
  begin actions_pkg.add_reading(v_admin, v_kigali, date '2024-01-01', 12); exception when others then blocked(sqlerrm); end;

  title('Valid: admin adds a new reading, then deletes it');
  actions_pkg.add_reading(v_admin, v_kigali, date '2026-01-05', 12.4, 26.1, 15.2);
  select reading_id into v_new_id from rainfall_readings where district_id = v_kigali and reading_date = date '2026-01-05';
  actions_pkg.delete_reading(v_admin, v_new_id);

  title('R4 and valid: admin fixes a missing rain value');
  select min(reading_id) into v_reading from rainfall_readings where data_status = 'missing';
  begin actions_pkg.update_rain(v_admin, v_reading, -3); exception when others then blocked(sqlerrm); end;
  actions_pkg.update_rain(v_admin, v_reading, 0);

  title('R1: inactive officer compares districts');
  begin v_cur := actions_pkg.compare_districts(v_paul, 'A', 2024); exception when others then blocked(sqlerrm); end;

  title('Valid: officer Grace compares districts, Season A 2024');
  v_cur := actions_pkg.compare_districts(v_grace, 'A', 2024);
  loop
    fetch v_cur into v_rank, v_name, v_total, v_missing;
    exit when v_cur%notfound;
    dbms_output.put_line(v_rank || '. ' || rpad(v_name, 12) || lpad(v_total, 8) || ' mm   missing days: ' || v_missing);
  end loop;
  close v_cur;

  title('R3: farmer Jean (Musanze) asks for Nyagatare');
  begin v_cur := actions_pkg.get_monthly_rainfall(v_jean, v_nyagat, 2024); exception when others then blocked(sqlerrm); end;

  title('Valid: farmer Jean asks for Musanze 2024');
  v_cur := actions_pkg.get_monthly_rainfall(v_jean, v_musanze, 2024);
  loop
    fetch v_cur into v_name, v_month, v_total, v_days, v_missing;
    exit when v_cur%notfound;
    dbms_output.put_line(v_month || '  ' || lpad(v_total, 7) || ' mm   days: ' || v_days || '   missing: ' || v_missing);
  end loop;
  close v_cur;

  title('Valid and duplicate: farmer Jean records beans for Season B 2026');
  actions_pkg.record_crop(v_jean, v_beans, 'B', 2026, 0.4);
  begin actions_pkg.record_crop(v_jean, v_beans, 'B', 2026, 0.4); exception when others then blocked(sqlerrm); end;

  title('Threshold check: admin sets min rain above max rain');
  begin actions_pkg.update_crop_need(v_admin, v_maize, 'A', 900, 800, 10, 50); exception when others then blocked(sqlerrm); end;

  title('Role check: officer tries to deactivate a user');
  begin actions_pkg.set_user_active(v_grace, v_jean, 'N'); exception when others then blocked(sqlerrm); end;
end;
/