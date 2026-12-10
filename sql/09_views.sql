-- =============================================================================
-- 09_views.sql   (run as CCRS)
-- Reporting views (questions 1-5) and the V_AI_* views: the ONLY objects the
-- AI schema CCRS_AI can read. They hold no narratives and no personal data.
-- =============================================================================

create or replace view v_complaints_full as
select c.complaint_id, c.cfpb_id, c.source,
       c.date_received, trunc(c.date_received, 'MM') month_received,
       extract(year from c.date_received) year_received,
       p.product_name product, sp.sub_product_name sub_product,
       i.issue_name issue, si.sub_issue_name sub_issue,
       co.company_name company, c.state_code, s.state_name, c.zip3,
       ch.channel_name channel, c.status,
       c.consumer_id, cu.username consumer,
       c.assigned_officer_id, o.username officer, c.assigned_at,
       r.response_text company_response, r.closes_case, c.response_date,
       c.timely, c.disputed, c.is_overdue, c.due_date, c.date_sent,
       c.date_sent - c.date_received days_to_company,
       c.closed_at, c.resolution_note, c.reopen_count
  from complaints c
  join products p        on p.product_id = c.product_id
  join issues i          on i.issue_id = c.issue_id
  join companies co      on co.company_id = c.company_id
  left join sub_products sp on sp.sub_product_id = c.sub_product_id
  left join sub_issues si   on si.sub_issue_id = c.sub_issue_id
  left join states s        on s.state_code = c.state_code
  left join channels ch     on ch.channel_id = c.channel_id
  left join company_responses r on r.response_id = c.response_id
  left join app_users o     on o.user_id = c.assigned_officer_id
  left join app_users cu    on cu.user_id = c.consumer_id;

-- Q1 Which products and issues receive the most complaints?
create or replace view v_q1_products as
select product, count(*) complaints,
       round(100 * ratio_to_report(count(*)) over (), 1) pct_of_all,
       rank() over (order by count(*) desc) rnk
  from v_complaints_full
 group by product;

create or replace view v_q1_product_issues as
select product, issue, count(*) complaints,
       rank() over (order by count(*) desc) overall_rank,
       rank() over (partition by product order by count(*) desc) rank_in_product
  from v_complaints_full
 group by product, issue;

-- Q2 Which companies receive the most complaints, and which answer late most often?
create or replace view v_q2_companies as
select company,
       count(*) complaints,
       sum(case when timely = 'N' then 1 else 0 end) late_responses,
       round(100 * sum(case when timely = 'N' then 1 else 0 end) / nullif(count(timely), 0), 1) late_pct,
       round(100 * sum(case when disputed = 'Y' then 1 else 0 end) / nullif(count(disputed), 0), 1) disputed_pct,
       rank() over (order by count(*) desc) rank_by_volume
  from v_complaints_full
 group by company;

-- Q3 Which states have the most complaints?
create or replace view v_q3_states as
select nvl(state_code, '??') state_code, nvl(state_name, 'Unknown') state_name,
       count(*) complaints,
       round(100 * ratio_to_report(count(*)) over (), 1) pct_of_all,
       rank() over (order by count(*) desc) rnk
  from v_complaints_full
 group by state_code, state_name;

-- Q4 How many complaints arrive each month? (forecast: v_forecast_latest)
create or replace view v_q4_monthly as
select month_received month_start, count(*) complaints,
       sum(case when source = 'LIVE' then 1 else 0 end) live_complaints
  from v_complaints_full
 group by month_received;

-- Q5 Which complaints are overdue or unassigned right now?
create or replace view v_q5_attention as
select complaint_id, date_received, product, issue, company, status, officer,
       due_date, trunc(sysdate) - date_received days_open,
       case when officer is null then 'Y' else 'N' end unassigned,
       case when is_overdue = 'Y' or (company_response is null and trunc(sysdate) > due_date)
            then 'Y' else 'N' end overdue
  from v_complaints_full
 where source = 'LIVE'
   and status <> 'CLOSED'
   and (officer is null or is_overdue = 'Y' or (company_response is null and trunc(sysdate) > due_date));

create or replace view v_officer_workload as
select u.user_id, u.username officer, u.full_name, u.is_active, u.open_count,
       (select setting_value from settings where setting_key = 'MAX_OPEN_PER_OFFICER') max_open,
       (select count(*) from complaints c where c.assigned_officer_id = u.user_id
           and c.status <> 'CLOSED' and c.is_overdue = 'Y') overdue_open,
       (select count(*) from complaints c where c.assigned_officer_id = u.user_id
           and c.status = 'CLOSED') closed_total
  from app_users u join roles r on r.role_id = u.role_id
 where r.role_name = 'OFFICER';

create or replace view v_alerts as
select a.alert_id, a.alert_type, a.complaint_id, a.recipient_id,
       nvl(u.username, 'ALL ADMINS') recipient, a.message, a.created_at, a.is_read
  from alerts a left join app_users u on u.user_id = a.recipient_id;

create or replace view v_complaint_history as
select h.history_id, h.complaint_id, h.action, h.old_status, h.new_status,
       oo.username old_officer, no.username new_officer, h.note, h.changed_by, h.changed_at
  from complaint_history h
  left join app_users oo on oo.user_id = h.old_officer_id
  left join app_users no on no.user_id = h.new_officer_id;

create or replace view v_load_rejects_summary as
select run_id, reason_code, count(*) rows_rejected, min(reason_text) example
  from load_rejects group by run_id, reason_code;

create or replace view v_forecast_latest as
select r.run_id, r.last_actual_month, r.target_month, f.method, round(f.predicted) predicted,
       case f.method when 'MOVING_AVG' then r.ma_mae else r.lt_mae end backtest_mae,
       f.is_chosen, r.capacity,
       case when f.predicted > r.capacity then 'Y' else 'N' end over_capacity
  from forecast_runs r
  join forecasts f on f.run_id = r.run_id and f.is_backtest = 'N'
 where r.run_id = (select max(run_id) from forecast_runs);

-- --------------------------------------------------------------------------
-- AI views: aggregated, no narratives, no names of consumers.
-- --------------------------------------------------------------------------
create or replace view v_ai_product_counts as
select product, complaints, pct_of_all from v_q1_products;

create or replace view v_ai_product_issue_counts as
select product, issue, complaints from v_q1_product_issues;

create or replace view v_ai_company_stats as
select company, complaints, late_responses, late_pct, disputed_pct from v_q2_companies;

create or replace view v_ai_state_counts as
select state_code, state_name, complaints from v_q3_states;

create or replace view v_ai_monthly_volume as
select month_start, extract(year from month_start) year, extract(month from month_start) month,
       complaints from v_q4_monthly;

create or replace view v_ai_yearly_product_counts as
select year_received year, product, count(*) complaints
  from v_complaints_full group by year_received, product;

create or replace view v_ai_response_types as
select company_response, count(*) complaints,
       sum(case when timely = 'N' then 1 else 0 end) late_responses
  from v_complaints_full where company_response is not null
 group by company_response;

create or replace view v_ai_forecast as
select target_month, method, predicted, backtest_mae, is_chosen, capacity, over_capacity
  from v_forecast_latest;

create or replace view v_ai_open_cases as
select complaint_id, product, issue, company, status, nvl(officer, 'UNASSIGNED') officer,
       days_open, unassigned, overdue
  from v_q5_attention;

create or replace view v_ai_officer_workload as
select officer, is_active, open_count, max_open, overdue_open, closed_total from v_officer_workload;

begin
  for v in (select view_name from user_views where view_name like 'V\_AI\_%' escape '\') loop
    execute immediate 'grant select on ' || v.view_name || ' to ccrs_ai';
  end loop;
end;
/
