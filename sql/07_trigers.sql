

create or replace package rules_pkg as
  c_max_daily_rain_mm    constant number := 300;
  c_min_temp_c           constant number := -5;
  c_max_temp_c           constant number := 45;
  c_fahrenheit_above     constant number := 45;
  c_dry_day_mm           constant number := 1;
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

create or replace package audit_pkg as
  procedure log_change(p_table in varchar2, p_action in varchar2, p_record_id in number, p_old in varchar2, p_new in varchar2);
end audit_pkg;
/

create or replace package body audit_pkg as
  procedure log_change(p_table in varchar2, p_action in varchar2, p_record_id in number, p_old in varchar2, p_new in varchar2) is
  begin
    insert into audit_log (table_name, action, record_id, old_value, new_value, changed_by)
    values (p_table, p_action, p_record_id, substr(p_old, 1, 400), substr(p_new, 1, 400), nvl(security_pkg.g_current_user, user));
  end log_change;
end audit_pkg;
/

create or replace trigger trg_readings_flood
after insert or update of rain_mm on rainfall_readings
for each row
declare
  v_limit    number;
  v_district districts.district_name%type;
begin
  if :new.rain_mm is not null then
    select min(daily_flood_mm) into v_limit
    from crop_season_needs
    where season_code = :new.season_code;

    if :new.rain_mm > v_limit then
      select district_name into v_district from districts where district_id = :new.district_id;

      insert into alerts (district_id, crop_id, alert_type, alert_date, value_mm, message)
      values (:new.district_id, null, 'flood', :new.reading_date, :new.rain_mm,
              'Heavy rain of ' || :new.rain_mm || ' mm in ' || v_district || ' on ' || to_char(:new.reading_date, 'yyyy-mm-dd')
              || ', above the flood limit of ' || v_limit || ' mm, rule R6.');
    end if;
  end if;
end;
/

create or replace trigger trg_readings_drought
for insert or update of rain_mm on rainfall_readings
compound trigger

  type t_key is record (
    district_id  number,
    reading_date date,
    season_code  char(1)
  );
  type t_key_tab is table of t_key index by pls_integer;
  g_keys t_key_tab;

  after each row is
    v_n pls_integer;
  begin
    if :new.rain_mm is not null
       and :new.rain_mm < rules_pkg.c_dry_day_mm
       and :new.season_code in ('A', 'B') then
      v_n := g_keys.count + 1;
      g_keys(v_n).district_id := :new.district_id;
      g_keys(v_n).reading_date := :new.reading_date;
      g_keys(v_n).season_code := :new.season_code;
    end if;
  end after each row;

  after statement is
    v_last_wet date;
    v_streak   number;
  begin
    for i in 1 .. g_keys.count loop
      select max(reading_date) into v_last_wet
      from rainfall_readings
      where district_id = g_keys(i).district_id
      and reading_date < g_keys(i).reading_date
      and (rain_mm is null or rain_mm >= rules_pkg.c_dry_day_mm);

      select count(*) into v_streak
      from rainfall_readings
      where district_id = g_keys(i).district_id
      and reading_date > nvl(v_last_wet, date '1900-01-01')
      and reading_date <= g_keys(i).reading_date;

      insert into alerts (district_id, crop_id, alert_type, alert_date, value_mm, message)
      select g_keys(i).district_id, n.crop_id, 'drought', g_keys(i).reading_date, v_streak,
             'Dry spell of ' || v_streak || ' days in ' || d.district_name || ' reached the ' || c.crop_name
             || ' limit on ' || to_char(g_keys(i).reading_date, 'yyyy-mm-dd') || ', rule R5.'
      from crop_season_needs n
      join crops c on c.crop_id = n.crop_id
      join districts d on d.district_id = g_keys(i).district_id
      where n.season_code = g_keys(i).season_code
      and n.dry_days_limit = v_streak;
    end loop;
    g_keys.delete;
  end after statement;

end trg_readings_drought;
/

create or replace trigger trg_audit_readings
after update or delete on rainfall_readings
for each row
begin
  if updating then
    audit_pkg.log_change('rainfall_readings', 'update', :old.reading_id,
      'rain=' || :old.rain_mm || ', status=' || :old.data_status,
      'rain=' || :new.rain_mm || ', status=' || :new.data_status);
  else
    audit_pkg.log_change('rainfall_readings', 'delete', :old.reading_id,
      'district=' || :old.district_id || ', date=' || to_char(:old.reading_date, 'yyyy-mm-dd') || ', rain=' || :old.rain_mm,
      null);
  end if;
end;
/

create or replace trigger trg_audit_users
after insert or update or delete on app_users
for each row
begin
  if inserting then
    audit_pkg.log_change('app_users', 'insert', :new.user_id, null,
      'username=' || :new.username || ', role=' || :new.role_id || ', active=' || :new.is_active);
  elsif updating then
    audit_pkg.log_change('app_users', 'update', :new.user_id,
      'username=' || :old.username || ', role=' || :old.role_id || ', active=' || :old.is_active,
      'username=' || :new.username || ', role=' || :new.role_id || ', active=' || :new.is_active);
  else
    audit_pkg.log_change('app_users', 'delete', :old.user_id,
      'username=' || :old.username || ', role=' || :old.role_id || ', active=' || :old.is_active, null);
  end if;
end;
/

create or replace trigger trg_audit_crop_needs
after update on crop_season_needs
for each row
begin
  audit_pkg.log_change('crop_season_needs', 'update', :new.need_id,
    'min=' || :old.min_rain_mm || ', max=' || :old.max_rain_mm || ', dry_days=' || :old.dry_days_limit || ', flood=' || :old.daily_flood_mm,
    'min=' || :new.min_rain_mm || ', max=' || :new.max_rain_mm || ', dry_days=' || :new.dry_days_limit || ', flood=' || :new.daily_flood_mm);
end;
/

create or replace trigger trg_audit_farmer_crops
after insert or delete on farmer_crops
for each row
begin
  if inserting then
    audit_pkg.log_change('farmer_crops', 'insert', :new.farmer_crop_id, null,
      'user=' || :new.user_id || ', crop=' || :new.crop_id || ', season=' || :new.season_code || ' ' || :new.season_year || ', area=' || :new.area_ha);
  else
    audit_pkg.log_change('farmer_crops', 'delete', :old.farmer_crop_id,
      'user=' || :old.user_id || ', crop=' || :old.crop_id || ', season=' || :old.season_code || ' ' || :old.season_year, null);
  end if;
end;
/

create or replace trigger trg_audit_load_runs
after update of finished_at on load_runs
for each row
begin
  audit_pkg.log_change('load_runs', 'update', :new.run_id, null,
    'load finished: read=' || :new.rows_read || ', loaded=' || :new.rows_loaded
    || ', fixed=' || :new.rows_fixed || ', rejected=' || :new.rows_rejected);
end;
/

create or replace package alerts_pkg as
  procedure scan_history(p_user_id in number);
  function get_alerts(p_user_id in number, p_district_id in number, p_alert_type in varchar2 default null) return sys_refcursor;
end alerts_pkg;
/

create or replace package body alerts_pkg as

  procedure scan_history(p_user_id in number) is
    v_floods   number;
    v_droughts number;
  begin
    security_pkg.check_access(p_user_id, 'scan_alerts');

    insert into alerts (district_id, crop_id, alert_type, alert_date, value_mm, message)
    select r.district_id, null, 'flood', r.reading_date, r.rain_mm,
           'Heavy rain of ' || r.rain_mm || ' mm in ' || d.district_name || ' on ' || to_char(r.reading_date, 'yyyy-mm-dd')
           || ', above the flood limit of ' || l.flood_limit || ' mm, rule R6.'
    from rainfall_readings r
    join districts d on d.district_id = r.district_id
    join (select season_code, min(daily_flood_mm) as flood_limit
          from crop_season_needs
          group by season_code) l on l.season_code = r.season_code
    where r.rain_mm > l.flood_limit
    and not exists (select 1 from alerts a
                    where a.district_id = r.district_id
                    and a.alert_date = r.reading_date
                    and a.alert_type = 'flood');
    v_floods := sql%rowcount;

    insert into alerts (district_id, crop_id, alert_type, alert_date, value_mm, message)
    with days as (
      select district_id, reading_date, season_code,
             case when rain_mm < rules_pkg.c_dry_day_mm then 1 else 0 end as is_dry
      from rainfall_readings
    ),
    groups as (
      select days.*,
             row_number() over (partition by district_id order by reading_date)
             - row_number() over (partition by district_id, is_dry order by reading_date) as grp
      from days
    ),
    spells as (
      select groups.*,
             row_number() over (partition by district_id, is_dry, grp order by reading_date) as day_in_spell
      from groups
      where is_dry = 1
    )
    select s.district_id, n.crop_id, 'drought', s.reading_date, s.day_in_spell,
           'Dry spell of ' || s.day_in_spell || ' days in ' || d.district_name || ' reached the ' || c.crop_name
           || ' limit on ' || to_char(s.reading_date, 'yyyy-mm-dd') || ', rule R5.'
    from spells s
    join crop_season_needs n on n.season_code = s.season_code and n.dry_days_limit = s.day_in_spell
    join crops c on c.crop_id = n.crop_id
    join districts d on d.district_id = s.district_id
    where s.season_code in ('A', 'B')
    and not exists (select 1 from alerts a
                    where a.district_id = s.district_id
                    and a.crop_id = n.crop_id
                    and a.alert_date = s.reading_date
                    and a.alert_type = 'drought');
    v_droughts := sql%rowcount;

    commit;
    dbms_output.put_line('History scan by ' || security_pkg.g_current_user || ': ' || v_floods || ' flood alerts and ' || v_droughts || ' drought alerts created.');
  end scan_history;

  function get_alerts(p_user_id in number, p_district_id in number, p_alert_type in varchar2 default null) return sys_refcursor is
    v_result sys_refcursor;
  begin
    security_pkg.check_access(p_user_id, 'view_alerts');
    security_pkg.check_district(p_user_id, p_district_id);

    open v_result for
      select a.alert_date, a.alert_type, c.crop_name, a.value_mm, a.message
      from alerts a
      left join crops c on c.crop_id = a.crop_id
      where a.district_id = p_district_id
      and (p_alert_type is null or a.alert_type = p_alert_type)
      order by a.alert_date desc, c.crop_name;
    return v_result;
  end get_alerts;

end alerts_pkg;
/

insert into role_permissions (role_id, action_name)
select role_id, 'scan_alerts' from roles where role_name = 'admin';

commit;

set serveroutput on size unlimited

declare
  v_admin   number;
  v_grace   number;
  v_jean    number;
  v_kigali  number;
  v_musanze number;
  v_nyagat  number;
  v_cur     sys_refcursor;
  v_date    date;
  v_type    varchar2(20);
  v_crop    varchar2(50);
  v_value   number;
  v_msg     varchar2(300);
  v_count   number := 0;

  procedure title(p_text in varchar2) is
  begin
    dbms_output.put_line('');
    dbms_output.put_line('--- ' || p_text || ' ---');
  end;
begin
  select user_id into v_admin from app_users where username = 'admin_justine';
  select user_id into v_grace from app_users where username = 'officer_grace';
  select user_id into v_jean from app_users where username = 'farmer_jean';
  select district_id into v_kigali from districts where district_name = 'Kigali';
  select district_id into v_musanze from districts where district_name = 'Musanze';
  select district_id into v_nyagat from districts where district_name = 'Nyagatare';

  title('Role check: officer tries to scan history');
  begin
    alerts_pkg.scan_history(v_grace);
  exception
    when others then dbms_output.put_line('BLOCKED : ' || sqlerrm);
  end;

  title('Admin scans 10 years of history for R5 and R6');
  alerts_pkg.scan_history(v_admin);

  title('Live trigger R6: admin enters 85 mm in Kigali');
  actions_pkg.add_reading(v_admin, v_kigali, date '2026-01-06', 85);
  select message into v_msg from alerts where district_id = v_kigali and alert_date = date '2026-01-06' and alert_type = 'flood';
  dbms_output.put_line('TRIGGER : ' || v_msg);

  title('Live trigger R5: admin enters 1 wet day then 10 dry days in Kigali');
  actions_pkg.add_reading(v_admin, v_kigali, date '2026-03-01', 5);
  for i in 1 .. 10 loop
    actions_pkg.add_reading(v_admin, v_kigali, date '2026-03-01' + i, 0);
  end loop;
  for a in (select message from alerts
            where district_id = v_kigali
            and alert_type = 'drought'
            and alert_date between date '2026-03-02' and date '2026-03-11'
            order by alert_date, message) loop
    dbms_output.put_line('TRIGGER : ' || a.message);
  end loop;

  title('Cleaning up the test readings (each delete is audited)');
  for r in (select reading_id from rainfall_readings
            where district_id = v_kigali
            and reading_date >= date '2026-01-01') loop
    actions_pkg.delete_reading(v_admin, r.reading_id);
  end loop;
  delete from alerts where alert_date >= date '2026-01-01';
  commit;

  title('R3: farmer Jean asks for Nyagatare alerts');
  begin
    v_cur := alerts_pkg.get_alerts(v_jean, v_nyagat);
  exception
    when others then dbms_output.put_line('BLOCKED : ' || sqlerrm);
  end;

  title('Valid: farmer Jean sees the 5 latest Musanze drought alerts');
  v_cur := alerts_pkg.get_alerts(v_jean, v_musanze, 'drought');
  loop
    fetch v_cur into v_date, v_type, v_crop, v_value, v_msg;
    exit when v_cur%notfound or v_count = 5;
    v_count := v_count + 1;
    dbms_output.put_line(v_msg);
  end loop;
  close v_cur;
end;
/

select alert_type, count(*) as alerts from alerts group by alert_type order by alert_type;

select d.district_name,
       extract(year from a.alert_date) as year,
       sum(case when a.alert_type = 'drought' then 1 else 0 end) as drought_alerts,
       sum(case when a.alert_type = 'flood' then 1 else 0 end) as flood_alerts
from alerts a
join districts d on d.district_id = a.district_id
where extract(year from a.alert_date) = 2024
group by d.district_name, extract(year from a.alert_date)
order by drought_alerts desc;

select audit_id, table_name, action, record_id, old_value, new_value, changed_by,
       to_char(changed_at, 'yyyy-mm-dd hh24:mi:ss') as changed_at
from audit_log
order by audit_id desc
fetch first 15 rows only;
