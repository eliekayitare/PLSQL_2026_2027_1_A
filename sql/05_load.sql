create table ext_rainfall (
  location_raw  varchar2(100),
  time_raw      varchar2(100),
  rain_raw      varchar2(100),
  tmax_raw      varchar2(100),
  tmin_raw      varchar2(100)
)
organization external (
  type oracle_loader
  default directory agrirain_dir
  access parameters (
    records delimited by newline
    characterset al32utf8
    badfile agrirain_dir:'agrirain_raw.bad'
    logfile agrirain_dir:'agrirain_raw.log'
    skip 9
    fields terminated by ',' optionally enclosed by '"'
    missing field values are null
    (
      location_raw  char(100),
      time_raw      char(100),
      rain_raw      char(100),
      tmax_raw      char(100),
      tmin_raw      char(100)
    )
  )
  location ('agrirain_raw.csv')
)
reject limit unlimited;

create or replace trigger trg_readings_season
before insert or update of reading_date on rainfall_readings
for each row
declare
  v_month number := extract(month from :new.reading_date);
  v_year  number := extract(year from :new.reading_date);
begin
  if v_month between 3 and 6 then
    :new.season_code := 'B';
    :new.season_year := v_year;
  elsif v_month between 7 and 8 then
    :new.season_code := 'C';
    :new.season_year := v_year;
  elsif v_month >= 9 then
    :new.season_code := 'A';
    :new.season_year := v_year;
  else
    :new.season_code := 'A';
    :new.season_year := v_year - 1;
  end if;
end;
/

create or replace package load_pkg as
  procedure load_rainfall(p_user_id in number);
  procedure print_load_report(p_run_id in number);
  procedure reset_rainfall(p_user_id in number);
end load_pkg;
/

create or replace package body load_pkg as

  type t_id_map is table of number index by varchar2(100);
  g_district_map t_id_map;

  function is_missing(p_text in varchar2) return boolean is
  begin
    return p_text is null or lower(p_text) in ('na', 'null', '-', 'n/a');
  end is_missing;

  function to_num(p_text in varchar2) return number is
  begin
    return to_number(p_text);
  exception
    when others then
      return null;
  end to_num;

  function to_dt(p_text in varchar2, p_mask in varchar2) return date is
  begin
    return to_date(p_text, p_mask);
  exception
    when others then
      return null;
  end to_dt;

  procedure load_district_map is
  begin
    g_district_map.delete;
    for d in (select district_id, district_name, location_id from districts) loop
      g_district_map(to_char(d.location_id)) := d.district_id;
      g_district_map(lower(d.district_name)) := d.district_id;
    end loop;
  end load_district_map;

  function find_district(p_text in varchar2) return number is
    v_key varchar2(100) := lower(trim(p_text));
  begin
    if v_key is not null and g_district_map.exists(v_key) then
      return g_district_map(v_key);
    end if;
    return null;
  end find_district;

  function parse_date(p_text in varchar2, p_fixed in out boolean) return date is
    v_text varchar2(100) := trim(p_text);
  begin
    if regexp_like(v_text, '^\d{4}-\d{2}-\d{2}$') then
      return to_dt(v_text, 'yyyy-mm-dd');
    elsif regexp_like(v_text, '^\d{4}/\d{2}/\d{2}$') then
      p_fixed := true;
      return to_dt(v_text, 'yyyy/mm/dd');
    elsif regexp_like(v_text, '^\d{2}/\d{2}/\d{4}$') then
      p_fixed := true;
      return to_dt(v_text, 'dd/mm/yyyy');
    elsif regexp_like(v_text, '^\d{2}-\d{2}-\d{4}$') then
      p_fixed := true;
      return to_dt(v_text, 'dd-mm-yyyy');
    end if;
    return null;
  end parse_date;

  procedure clean_rain(p_text in varchar2, p_rain out number, p_fixed in out boolean, p_reason out varchar2) is
    v_text   varchar2(100) := lower(trim(p_text));
    v_factor number := 1;
  begin
    p_rain := null;
    p_reason := null;
    if is_missing(v_text) then
      return;
    end if;

    if v_text like '%in' then
      v_text := trim(replace(v_text, 'in'));
      v_factor := 25.4;
      p_fixed := true;
    elsif v_text like '%cm' then
      v_text := trim(replace(v_text, 'cm'));
      v_factor := 10;
      p_fixed := true;
    elsif v_text like '%mm' then
      v_text := trim(replace(v_text, 'mm'));
      p_fixed := true;
    end if;

    if instr(v_text, ',') > 0 then
      v_text := replace(v_text, ',', '.');
      p_fixed := true;
    end if;

    p_rain := to_num(v_text);
    if p_rain is null then
      p_reason := 'Rainfall is not a number';
      return;
    end if;

    p_rain := round(p_rain * v_factor, 1);
    if p_rain < 0 then
      p_reason := 'Negative rainfall, rule R4';
    elsif p_rain > rules_pkg.c_max_daily_rain_mm then
      p_reason := 'Rainfall outlier above ' || rules_pkg.c_max_daily_rain_mm || ' mm';
    end if;
  end clean_rain;

  procedure clean_temp(p_text in varchar2, p_temp out number, p_fixed in out boolean, p_reason out varchar2) is
    v_text varchar2(100) := trim(p_text);
  begin
    p_temp := null;
    p_reason := null;
    if is_missing(v_text) then
      return;
    end if;

    p_temp := to_num(replace(v_text, ',', '.'));
    if p_temp is null then
      p_reason := 'Temperature is not a number';
      return;
    end if;

    if p_temp > rules_pkg.c_fahrenheit_above then
      p_temp := round((p_temp - 32) * 5 / 9, 1);
      p_fixed := true;
    end if;

    if p_temp < rules_pkg.c_min_temp_c or p_temp > rules_pkg.c_max_temp_c then
      p_reason := 'Temperature out of range';
    end if;
  end clean_temp;

  procedure print_load_report(p_run_id in number) is
    v_run load_runs%rowtype;
  begin
    select * into v_run from load_runs where run_id = p_run_id;

    dbms_output.put_line('========== LOAD REPORT, RUN ' || p_run_id || ' ==========');
    dbms_output.put_line('Rows read     : ' || v_run.rows_read);
    dbms_output.put_line('Rows loaded   : ' || v_run.rows_loaded);
    for s in (select data_status, count(*) as cnt
              from rainfall_readings
              where run_id = p_run_id
              group by data_status
              order by data_status) loop
      dbms_output.put_line('   ' || rpad(s.data_status, 12) || ': ' || s.cnt);
    end loop;
    dbms_output.put_line('Rows rejected : ' || v_run.rows_rejected);
    for r in (select reason, count(*) as cnt
              from rejected_rows
              where run_id = p_run_id
              group by reason
              order by cnt desc) loop
      dbms_output.put_line('   ' || rpad(r.reason, 35) || ': ' || r.cnt);
    end loop;
    dbms_output.put_line('Check         : ' || v_run.rows_read || ' = ' || v_run.rows_loaded || ' + ' || v_run.rows_rejected);
  end print_load_report;

  procedure load_rainfall(p_user_id in number) is
    cursor c_stg(p_run in number) is
      select * from stg_rainfall where run_id = p_run order by stg_id;

    type t_stg_tab is table of stg_rainfall%rowtype;
    type t_num_tab is table of number index by pls_integer;
    type t_date_tab is table of date index by pls_integer;
    type t_text_tab is table of varchar2(200) index by pls_integer;
    type t_seen_tab is table of boolean index by varchar2(30);

    l_stg       t_stg_tab;
    l_seen      t_seen_tab;

    g_district  t_num_tab;
    g_date      t_date_tab;
    g_rain      t_num_tab;
    g_tmax      t_num_tab;
    g_tmin      t_num_tab;
    g_status    t_text_tab;

    b_stg       t_num_tab;
    b_loc       t_text_tab;
    b_time      t_text_tab;
    b_rain      t_text_tab;
    b_tmax      t_text_tab;
    b_tmin      t_text_tab;
    b_reason    t_text_tab;

    v_run_id    number;
    v_existing  number;
    v_read      number := 0;
    v_loaded    number := 0;
    v_fixed_cnt number := 0;
    v_rejected  number := 0;
    n_good      pls_integer;
    n_bad       pls_integer;

    v_district  number;
    v_date      date;
    v_rain      number;
    v_tmax      number;
    v_tmin      number;
    v_swap      number;
    v_fixed     boolean;
    v_reason    varchar2(200);
    v_key       varchar2(30);
  begin
    security_pkg.check_access(p_user_id, 'load_data');

    select count(*) into v_existing from rainfall_readings;
    if v_existing > 0 then
      raise_application_error(-20008, 'Rainfall data is already loaded (' || v_existing || ' rows). Run load_pkg.reset_rainfall first.');
    end if;

    execute immediate q'[alter session set nls_numeric_characters = '.,']';
    load_district_map;

    insert into load_runs (run_by) values (p_user_id) returning run_id into v_run_id;

    insert into stg_rainfall (run_id, location_raw, time_raw, rain_raw, tmax_raw, tmin_raw)
    select v_run_id,
           trim(location_raw),
           trim(time_raw),
           trim(rain_raw),
           trim(tmax_raw),
           trim(replace(tmin_raw, chr(13)))
    from ext_rainfall;
    v_read := sql%rowcount;

    open c_stg(v_run_id);
    loop
      fetch c_stg bulk collect into l_stg limit 1000;
      exit when l_stg.count = 0;

      g_district.delete; g_date.delete; g_rain.delete; g_tmax.delete; g_tmin.delete; g_status.delete;
      b_stg.delete; b_loc.delete; b_time.delete; b_rain.delete; b_tmax.delete; b_tmin.delete; b_reason.delete;
      n_good := 0;
      n_bad := 0;

      for i in 1 .. l_stg.count loop
        v_reason := null;
        v_fixed := false;
        v_date := null;
        v_rain := null;
        v_tmax := null;
        v_tmin := null;

        v_district := find_district(l_stg(i).location_raw);
        if l_stg(i).location_raw is null then
          v_reason := 'Missing district';
        elsif v_district is null then
          v_reason := 'Unknown district';
        elsif not regexp_like(l_stg(i).location_raw, '^\d+$') then
          v_fixed := true;
        end if;

        if v_reason is null then
          if l_stg(i).time_raw is null then
            v_reason := 'Missing date';
          else
            v_date := parse_date(l_stg(i).time_raw, v_fixed);
            if v_date is null then
              v_reason := 'Bad date format';
            elsif v_date > trunc(sysdate) then
              v_reason := 'Future date, rule R4';
            end if;
          end if;
        end if;

        if v_reason is null then
          clean_rain(l_stg(i).rain_raw, v_rain, v_fixed, v_reason);
        end if;
        if v_reason is null then
          clean_temp(l_stg(i).tmax_raw, v_tmax, v_fixed, v_reason);
        end if;
        if v_reason is null then
          clean_temp(l_stg(i).tmin_raw, v_tmin, v_fixed, v_reason);
        end if;

        if v_reason is null and v_tmax is not null and v_tmin is not null and v_tmin > v_tmax then
          v_swap := v_tmax;
          v_tmax := v_tmin;
          v_tmin := v_swap;
          v_fixed := true;
        end if;

        if v_reason is null then
          v_key := v_district || '|' || to_char(v_date, 'yyyymmdd');
          if l_seen.exists(v_key) then
            v_reason := 'Duplicate district and date';
          else
            l_seen(v_key) := true;
          end if;
        end if;

        if v_reason is null then
          n_good := n_good + 1;
          g_district(n_good) := v_district;
          g_date(n_good) := v_date;
          g_rain(n_good) := v_rain;
          g_tmax(n_good) := v_tmax;
          g_tmin(n_good) := v_tmin;
          if v_rain is null then
            g_status(n_good) := 'missing';
          elsif v_fixed then
            g_status(n_good) := 'fixed';
            v_fixed_cnt := v_fixed_cnt + 1;
          else
            g_status(n_good) := 'clean';
          end if;
        else
          n_bad := n_bad + 1;
          b_stg(n_bad) := l_stg(i).stg_id;
          b_loc(n_bad) := l_stg(i).location_raw;
          b_time(n_bad) := l_stg(i).time_raw;
          b_rain(n_bad) := l_stg(i).rain_raw;
          b_tmax(n_bad) := l_stg(i).tmax_raw;
          b_tmin(n_bad) := l_stg(i).tmin_raw;
          b_reason(n_bad) := v_reason;
        end if;
      end loop;

      forall j in 1 .. n_good
        insert into rainfall_readings (district_id, reading_date, rain_mm, temp_max_c, temp_min_c, data_status, run_id)
        values (g_district(j), g_date(j), g_rain(j), g_tmax(j), g_tmin(j), g_status(j), v_run_id);

      forall j in 1 .. n_bad
        insert into rejected_rows (run_id, stg_id, location_raw, time_raw, rain_raw, tmax_raw, tmin_raw, reason)
        values (v_run_id, b_stg(j), b_loc(j), b_time(j), b_rain(j), b_tmax(j), b_tmin(j), b_reason(j));

      v_loaded := v_loaded + n_good;
      v_rejected := v_rejected + n_bad;
    end loop;
    close c_stg;

    update load_runs
    set finished_at = sysdate,
        rows_read = v_read,
        rows_loaded = v_loaded,
        rows_fixed = v_fixed_cnt,
        rows_rejected = v_rejected
    where run_id = v_run_id;

    commit;
    print_load_report(v_run_id);
  exception
    when others then
      if c_stg%isopen then
        close c_stg;
      end if;
      rollback;
      raise;
  end load_rainfall;

  procedure reset_rainfall(p_user_id in number) is
  begin
    security_pkg.check_access(p_user_id, 'delete_reading');
    delete from rejected_rows;
    delete from rainfall_readings;
    delete from stg_rainfall;
    commit;
    dbms_output.put_line('Rainfall data, staging and rejected rows were cleared by ' || security_pkg.g_current_user || '.');
  end reset_rainfall;

end load_pkg;
/

set serveroutput on size unlimited

select count(*) as rows_in_file from ext_rainfall;

declare
  v_admin number;
begin
  select user_id into v_admin from app_users where username = 'admin_justine';
  load_pkg.load_rainfall(v_admin);
end;
/

select reason, location_raw, time_raw, rain_raw, tmax_raw, tmin_raw
from rejected_rows
order by reason, reject_id
fetch first 20 rows only;

select d.district_name, r.season_code, count(*) as days, round(sum(r.rain_mm), 1) as total_rain_mm
from rainfall_readings r
join districts d on d.district_id = r.district_id
where r.season_year = 2024
group by d.district_name, r.season_code
order by d.district_name, r.season_code;