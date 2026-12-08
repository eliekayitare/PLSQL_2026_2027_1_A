-- =============================================================================
-- 10_forecast_pkg.sql   (run as CCRS)
-- CCRS_FORECAST : predicts next month's complaint volume two ways and compares
-- them on the last 6 real months (backtest).
--
--   Method A  MOVING_AVG    mean of the last 3 months
--   Method B  LINEAR_TREND  least-squares line over the last 24 months
--
-- The method with the smaller mean absolute error (MAE) on the backtest is
-- "chosen". Its prediction is compared with what the active officers can
-- handle; trigger T6 (trg_forecasts_alert) warns the admins when it is too much.
-- The series uses the HISTORICAL data only (Dec 2011 - 2017), so "next month"
-- is the month after the data ends. In a live desk the same code predicts the
-- coming month.
-- =============================================================================

create or replace package ccrs_forecast as
  procedure run_forecast;                       -- ADMIN
  procedure print_forecast(p_run_id number default null);
  -- the two methods, usable on their own (p_end = last month index they may see)
  function moving_avg(p_end pls_integer)   return number;
  function linear_trend(p_end pls_integer) return number;
end ccrs_forecast;
/

create or replace package body ccrs_forecast as
  type t_num  is table of number index by pls_integer;
  type t_date is table of date   index by pls_integer;
  g_month t_date;
  g_cnt   t_num;

  procedure load_series is
    cursor c_series is
      with bounds as (
        select min(trunc(date_received, 'MM')) first_m,
               max(trunc(date_received, 'MM')) last_m,
               max(date_received) last_day_seen
          from complaints where source = 'HISTORICAL'),
      months as (
        select add_months(first_m, level - 1) m
          from bounds
        connect by level <= months_between(last_m, first_m) + 1),
      counts as (
        select trunc(date_received, 'MM') m, count(*) n
          from complaints where source = 'HISTORICAL'
         group by trunc(date_received, 'MM'))
      select mo.m, nvl(co.n, 0)
        from months mo cross join bounds b
        left join counts co on co.m = mo.m
       -- drop the last month if the data stops before its end (partial month)
       where not (mo.m = b.last_m and b.last_day_seen < last_day(b.last_m) - 1)
       order by mo.m;
  begin
    g_month.delete; g_cnt.delete;
    open c_series;
    fetch c_series bulk collect into g_month, g_cnt;
    close c_series;
  end;

  function moving_avg(p_end pls_integer) return number is
    k pls_integer := ccrs_sec.setting('FORECAST_MA_WINDOW');
    s number := 0;
  begin
    if p_end < k then return null; end if;
    for i in p_end - k + 1 .. p_end loop s := s + g_cnt(i); end loop;
    return s / k;
  end;

  -- y = a + b*x fitted on months (p_end-n+1 .. p_end), predicted at x = p_end+1
  function linear_trend(p_end pls_integer) return number is
    n  pls_integer := least(ccrs_sec.setting('FORECAST_TREND_MONTHS'), p_end);
    sx number := 0; sy number := 0; sxy number := 0; sxx number := 0;
    a  number; b number;
  begin
    if n < 3 then return null; end if;
    for x in p_end - n + 1 .. p_end loop
      sx := sx + x; sy := sy + g_cnt(x); sxy := sxy + x * g_cnt(x); sxx := sxx + x * x;
    end loop;
    b := (n * sxy - sx * sy) / nullif(n * sxx - sx * sx, 0);
    a := (sy - b * sx) / n;
    return greatest(a + b * (p_end + 1), 0);
  end;

  procedure run_forecast is
    l_n        pls_integer;
    l_back     pls_integer := ccrs_sec.setting('FORECAST_BACKTEST');
    l_run      forecast_runs.run_id%type;
    l_ma       number; l_lt number;
    l_ma_err   number := 0; l_lt_err number := 0; l_tests pls_integer := 0;
    l_chosen   varchar2(12);
    l_officers number;
    l_capacity number;
    l_target   date;
  begin
    ccrs_sec.require_role('ADMIN');
    load_series;
    l_n := g_cnt.count;
    if l_n < 12 then
      ccrs_err.raise_err(ccrs_err.c_bad_input,
        'Need at least 12 months of data to forecast; found ' || l_n || '. Load the data first.');
    end if;
    l_target := add_months(g_month(l_n), 1);

    select count(*) into l_officers
      from app_users u join roles r on r.role_id = u.role_id
     where r.role_name = 'OFFICER' and u.is_active = 'Y';
    l_capacity := l_officers * ccrs_sec.setting('OFFICER_MONTHLY_CAPACITY');

    insert into forecast_runs (run_by, last_actual_month, target_month, capacity)
    values (ccrs_sec.current_username, g_month(l_n), l_target, l_capacity)
    returning run_id into l_run;

    -- backtest: predict each of the last l_back months using only earlier months
    for t in l_n - l_back + 1 .. l_n loop
      l_ma := moving_avg(t - 1);
      l_lt := linear_trend(t - 1);
      insert into forecasts (run_id, method, target_month, predicted, actual, is_backtest)
      values (l_run, 'MOVING_AVG', g_month(t), l_ma, g_cnt(t), 'Y');
      insert into forecasts (run_id, method, target_month, predicted, actual, is_backtest)
      values (l_run, 'LINEAR_TREND', g_month(t), l_lt, g_cnt(t), 'Y');
      l_ma_err := l_ma_err + abs(l_ma - g_cnt(t));
      l_lt_err := l_lt_err + abs(l_lt - g_cnt(t));
      l_tests  := l_tests + 1;
    end loop;
    l_ma_err := round(l_ma_err / l_tests, 2);
    l_lt_err := round(l_lt_err / l_tests, 2);
    l_chosen := case when l_lt_err < l_ma_err then 'LINEAR_TREND' else 'MOVING_AVG' end;

    update forecast_runs set ma_mae = l_ma_err, lt_mae = l_lt_err, chosen_method = l_chosen
     where run_id = l_run;

    -- the real prediction for next month (trigger T6 checks the chosen one)
    insert into forecasts (run_id, method, target_month, predicted, is_chosen)
    values (l_run, 'MOVING_AVG', l_target, round(moving_avg(l_n), 1),
            case l_chosen when 'MOVING_AVG' then 'Y' else 'N' end);
    insert into forecasts (run_id, method, target_month, predicted, is_chosen)
    values (l_run, 'LINEAR_TREND', l_target, round(linear_trend(l_n), 1),
            case l_chosen when 'LINEAR_TREND' then 'Y' else 'N' end);
  end run_forecast;

  procedure print_forecast(p_run_id number default null) is
    l_run forecast_runs%rowtype;
    procedure p(s varchar2) is begin dbms_output.put_line(s); end;
  begin
    select * into l_run from forecast_runs
     where run_id = nvl(p_run_id, (select max(run_id) from forecast_runs));
    p(rpad('=', 70, '='));
    p(' COMPLAINT VOLUME FORECAST  (run ' || l_run.run_id || ', last real month ' ||
      to_char(l_run.last_actual_month, 'Mon-YYYY') || ')');
    p(rpad('=', 70, '='));
    p(' Backtest on the last months (predicted vs actual):');
    p('   ' || rpad('Month', 10) || lpad('Actual', 8) || lpad('Moving avg', 12) || lpad('Lin. trend', 12));
    for r in (select target_month,
                     max(actual) actual,
                     max(case method when 'MOVING_AVG'   then predicted end) ma,
                     max(case method when 'LINEAR_TREND' then predicted end) lt
                from forecasts where run_id = l_run.run_id and is_backtest = 'Y'
               group by target_month order by target_month) loop
      p('   ' || rpad(to_char(r.target_month, 'Mon-YYYY'), 10) || lpad(r.actual, 8) ||
        lpad(round(r.ma), 12) || lpad(round(r.lt), 12));
    end loop;
    p('   ' || rpad('MAE', 18) || lpad(l_run.ma_mae, 12) || lpad(l_run.lt_mae, 12));
    p(rpad('-', 70, '-'));
    for r in (select method, predicted, is_chosen from forecasts
               where run_id = l_run.run_id and is_backtest = 'N' order by method) loop
      p(' ' || rpad(r.method, 14) || 'predicts ' || lpad(round(r.predicted), 6) || ' complaints for ' ||
        to_char(l_run.target_month, 'Mon-YYYY') || case r.is_chosen when 'Y' then '   <== chosen (lower MAE)' end);
    end loop;
    p(' Officer capacity per month: ' || l_run.capacity);
    for r in (select predicted from forecasts
               where run_id = l_run.run_id and is_backtest = 'N' and is_chosen = 'Y') loop
      if r.predicted > l_run.capacity then
        p(' WARNING: expected volume is above capacity. About ' ||
          ceil(r.predicted / ccrs_sec.setting('OFFICER_MONTHLY_CAPACITY')) ||
          ' active officers are needed. An alert was sent to the admins.');
      else
        p(' OK: current officers can handle the expected volume.');
      end if;
    end loop;
    p(rpad('=', 70, '='));
  exception
    when no_data_found then p('No forecast yet. Run: exec ccrs_app.run_forecast');
  end print_forecast;
end ccrs_forecast;
/
