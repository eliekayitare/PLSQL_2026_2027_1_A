-- =============================================================================
-- 05_triggers.sql   (run as CCRS)
--
-- AUTOMATIC ACTIONS (each reacts to a real event)
--  T1 trg_complaints_guard     BLOCK   direct INSERT/UPDATE/DELETE on COMPLAINTS that
--                                      does not come through a CCRS package (role check
--                                      can't be skipped from SQL Developer)
--  T2 trg_complaints_rules     FILL + BLOCK  due date from date received; timely flag from
--                                      response date; closed_at; reopen counter;
--                                      blocks closing without response+note (rule 2) and
--                                      reopening after 30 days (rule 6)
--  T3 trg_complaints_workload  TOTAL   keeps APP_USERS.OPEN_COUNT = officer's open cases
--  T4 trg_users_capacity       BLOCK + ALERT  refuses the 21st open case (rule 5) and
--                                      raises a CAPACITY alert at 90 % of the limit
--  T5 trg_complaints_alerts    ALERT   assignment, overdue (rule 7) and reopen alerts
--  T6 trg_forecasts_alert      ALERT   forecast above officers' capacity -> admin alert
--  T7 trg_users_account_alert  ALERT   account deactivated / reactivated -> admin alert
--
-- HISTORY
--  H1 trg_complaints_history   every status / officer / response / overdue change
--  H2 trg_audit_*              users, products, issues, product_issues, settings
-- =============================================================================

-- ---------------------------------------------------------------- T1 -------
create or replace trigger trg_complaints_guard
before insert or update or delete on complaints
begin
  if not ccrs_sec.api_active then
    ccrs_err.raise_err(ccrs_err.c_direct_dml,
      'Direct changes to COMPLAINTS are not allowed. Use the CCRS_APP procedures so your role is checked.');
  end if;
end;
/

-- ---------------------------------------------------------------- T2 -------
create or replace trigger trg_complaints_rules
before insert or update on complaints
for each row
begin
  -- fill: due date is RESPONSE_DAYS after the complaint was received
  if inserting or :new.date_received <> :old.date_received then
    :new.due_date := :new.date_received + ccrs_sec.setting('RESPONSE_DAYS');
  end if;

  -- fill: assignment time
  if :new.assigned_officer_id is not null
     and (inserting or :old.assigned_officer_id is null
          or :old.assigned_officer_id <> :new.assigned_officer_id) then
    :new.assigned_at := sysdate;
  end if;

  -- fill: response date and "timely" flag for live complaints
  if :new.source = 'LIVE' and :new.response_id is not null
     and (inserting or :old.response_id is null or :old.response_id <> :new.response_id) then
    :new.response_date := sysdate;
    :new.timely := case when :new.response_date <= :new.due_date then 'Y' else 'N' end;
  end if;

  -- block / fill: closing (rule 2)
  if :new.status = 'CLOSED' and (inserting or :old.status <> 'CLOSED') and :new.source = 'LIVE' then
    if :new.response_id is null then
      ccrs_err.raise_err(ccrs_err.c_cannot_close,
        'Complaint ' || :new.complaint_id || ' cannot be closed: no company response has been recorded.');
    end if;
    if trim(:new.resolution_note) is null then
      ccrs_err.raise_err(ccrs_err.c_cannot_close,
        'Complaint ' || :new.complaint_id || ' cannot be closed without a resolution note.');
    end if;
    :new.closed_at := sysdate;
  end if;

  -- block / fill: reopening (rule 6)
  if updating and :old.status = 'CLOSED' and :new.status <> 'CLOSED' then
    if :old.source = 'HISTORICAL' then
      ccrs_err.raise_err(ccrs_err.c_reopen_expired,
        'Complaint ' || :old.complaint_id || ' is a historical record and cannot be reopened.');
    end if;
    if :old.closed_at < sysdate - ccrs_sec.setting('REOPEN_DAYS') then
      ccrs_err.raise_err(ccrs_err.c_reopen_expired,
        'Complaint ' || :old.complaint_id || ' was closed on ' || to_char(:old.closed_at, 'DD-Mon-YYYY') ||
        ', more than ' || ccrs_sec.setting('REOPEN_DAYS') || ' days ago, and cannot be reopened.');
    end if;
    :new.reopen_count    := :old.reopen_count + 1;
    :new.closed_at       := null;
    :new.resolution_note := null;     -- a new resolution note is needed to close again
  end if;
end;
/

-- ---------------------------------------------------------------- T3 -------
create or replace trigger trg_complaints_workload
after insert or delete or update of status, assigned_officer_id on complaints
for each row
declare
  l_old_open boolean := :old.assigned_officer_id is not null and nvl(:old.status, 'CLOSED') <> 'CLOSED';
  l_new_open boolean := :new.assigned_officer_id is not null and nvl(:new.status, 'CLOSED') <> 'CLOSED';
  l_same     boolean := nvl(:old.assigned_officer_id, -1) = nvl(:new.assigned_officer_id, -1);
begin
  if l_old_open and not (l_new_open and l_same) then
    update app_users set open_count = open_count - 1 where user_id = :old.assigned_officer_id;
  end if;
  if l_new_open and not (l_old_open and l_same) then
    update app_users set open_count = open_count + 1 where user_id = :new.assigned_officer_id;
  end if;
end;
/

-- ---------------------------------------------------------------- T4 -------
create or replace trigger trg_users_capacity
before update of open_count on app_users
for each row
when (new.open_count > old.open_count)
declare
  l_max  number := ccrs_sec.setting('MAX_OPEN_PER_OFFICER');
  l_warn number := ceil(l_max * ccrs_sec.setting('CAPACITY_WARN_PCT') / 100);
begin
  if :new.open_count > l_max then
    ccrs_err.raise_err(ccrs_err.c_capacity,
      'Officer "' || :new.username || '" already holds ' || :old.open_count ||
      ' open complaints; the limit is ' || l_max || '. Assign to another officer.');
  end if;
  if :old.open_count < l_warn and :new.open_count >= l_warn then
    insert into alerts (alert_type, recipient_id, message)
    values ('CAPACITY', null,
            'Officer ' || :new.username || ' now holds ' || :new.open_count || ' of ' || l_max ||
            ' allowed open complaints.');
  end if;
end;
/

-- ---------------------------------------------------------------- T5 -------
create or replace trigger trg_complaints_alerts
after update of assigned_officer_id, is_overdue, status on complaints
for each row
begin
  if :new.assigned_officer_id is not null
     and nvl(:old.assigned_officer_id, -1) <> :new.assigned_officer_id then
    insert into alerts (alert_type, complaint_id, recipient_id, message)
    values ('ASSIGNMENT', :new.complaint_id, :new.assigned_officer_id,
            'Complaint ' || :new.complaint_id || ' was assigned to you. Respond by ' ||
            to_char(:new.due_date, 'DD-Mon-YYYY') || '.');
  end if;

  if :old.is_overdue = 'N' and :new.is_overdue = 'Y' then
    insert into alerts (alert_type, complaint_id, recipient_id, message)
    values ('OVERDUE', :new.complaint_id, null,
            'Complaint ' || :new.complaint_id || ' has no company response after ' ||
            ccrs_sec.setting('RESPONSE_DAYS') || ' days (due ' || to_char(:new.due_date, 'DD-Mon-YYYY') || ').');
    if :new.assigned_officer_id is not null then
      insert into alerts (alert_type, complaint_id, recipient_id, message)
      values ('OVERDUE', :new.complaint_id, :new.assigned_officer_id,
              'Your complaint ' || :new.complaint_id || ' is overdue. Record the company response now.');
    end if;
  end if;

  if :old.status = 'CLOSED' and :new.status = 'REOPENED' then
    insert into alerts (alert_type, complaint_id, recipient_id, message)
    values ('REOPENED', :new.complaint_id, :new.assigned_officer_id,
            'Complaint ' || :new.complaint_id || ' was reopened.');
  end if;
end;
/

-- ---------------------------------------------------------------- T6 -------
create or replace trigger trg_forecasts_alert
after insert on forecasts
for each row
when (new.is_chosen = 'Y' and new.is_backtest = 'N')
declare
  l_officers number;
  l_per      number := ccrs_sec.setting('OFFICER_MONTHLY_CAPACITY');
  l_capacity number;
begin
  select count(*) into l_officers
    from app_users u join roles r on r.role_id = u.role_id
   where r.role_name = 'OFFICER' and u.is_active = 'Y';
  l_capacity := l_officers * l_per;
  if :new.predicted > l_capacity then
    insert into alerts (alert_type, recipient_id, message)
    values ('FORECAST', null,
            'Expected ' || round(:new.predicted) || ' complaints in ' || to_char(:new.target_month, 'Mon-YYYY') ||
            ' but ' || l_officers || ' active officers can handle about ' || l_capacity ||
            '. About ' || ceil(:new.predicted / l_per) || ' officers are needed.');
  end if;
end;
/

-- ---------------------------------------------------------------- T7 -------
create or replace trigger trg_users_account_alert
after update of is_active on app_users
for each row
when (new.is_active <> old.is_active)
begin
  insert into alerts (alert_type, recipient_id, message)
  values ('ACCOUNT', null,
          'Account ' || :new.username || ' was ' ||
          case :new.is_active when 'N' then 'deactivated' else 'reactivated' end ||
          ' by ' || ccrs_sec.current_username || '.');
end;
/

-- ---------------------------------------------------------------- H1 -------
create or replace trigger trg_complaints_history
after insert or update on complaints
for each row
declare
  l_by     varchar2(40) := ccrs_sec.current_username;
  l_logged boolean := false;      -- one row per change; status move is shown on it
  procedure log(p_action varchar2, p_note varchar2 default null) is
  begin
    l_logged := true;
    insert into complaint_history (complaint_id, action, old_status, new_status,
                                   old_officer_id, new_officer_id, note, changed_by)
    values (:new.complaint_id, p_action, :old.status, :new.status,
            :old.assigned_officer_id, :new.assigned_officer_id, p_note, l_by);
  end;
begin
  if inserting then
    if :new.source = 'LIVE' then           -- 20 000 historical rows need no history
      log('FILED', 'Complaint filed');
    end if;
    return;
  end if;

  if nvl(:old.assigned_officer_id, -1) <> nvl(:new.assigned_officer_id, -1) then
    log(case when :old.assigned_officer_id is null then 'ASSIGNED'
             when :new.assigned_officer_id is null then 'UNASSIGNED'
             else 'REASSIGNED' end, ccrs_sec.get_note);
  end if;
  if nvl(:old.response_id, -1) <> nvl(:new.response_id, -1) then
    log('RESPONSE_RECORDED', 'Response id ' || :new.response_id ||
        case :new.timely when 'N' then ' (late)' else ' (on time)' end);
  end if;
  if :old.is_overdue = 'N' and :new.is_overdue = 'Y' then
    log('MARKED_OVERDUE', 'No response by ' || to_char(:new.due_date, 'DD-Mon-YYYY'));
  end if;
  if :old.status <> :new.status and (not l_logged or :new.status in ('CLOSED', 'REOPENED')) then
    log(case :new.status when 'CLOSED' then 'CLOSED' when 'REOPENED' then 'REOPENED' else 'STATUS_CHANGE' end,
        case :new.status when 'CLOSED' then :new.resolution_note else ccrs_sec.get_note end);
  end if;
end;
/

-- ---------------------------------------------------------------- H2 -------
create or replace trigger trg_audit_users
after insert or update or delete on app_users
for each row
declare
  l_action varchar2(6) := case when inserting then 'INSERT' when updating then 'UPDATE' else 'DELETE' end;
  l_detail varchar2(4000);
  procedure add(p_col varchar2, p_old varchar2, p_new varchar2) is
  begin
    if nvl(p_old, '~') <> nvl(p_new, '~') then
      l_detail := l_detail || p_col || ': ' || nvl(p_old, 'null') || ' -> ' || nvl(p_new, 'null') || '; ';
    end if;
  end;
begin
  add('username',  :old.username,  :new.username);
  add('full_name', :old.full_name, :new.full_name);
  add('email',     :old.email,     :new.email);
  add('role_id',   :old.role_id,   :new.role_id);
  add('state',     :old.state_code,:new.state_code);
  add('is_active', :old.is_active, :new.is_active);
  if l_detail is null then return; end if;      -- only open_count changed: that's not a decision
  insert into audit_log (table_name, record_id, action, change_detail, changed_by)
  values ('APP_USERS', nvl(:new.user_id, :old.user_id),
          l_action,
          l_detail, ccrs_sec.current_username);
end;
/

create or replace trigger trg_audit_products
after insert or update or delete on products
for each row
declare
  l_action varchar2(6) := case when inserting then 'INSERT' when updating then 'UPDATE' else 'DELETE' end;
begin
  insert into audit_log (table_name, record_id, action, change_detail, changed_by)
  values ('PRODUCTS', nvl(:new.product_id, :old.product_id),
          l_action,
          'name: ' || nvl(:old.product_name, 'null') || ' -> ' || nvl(:new.product_name, 'null') ||
          '; active: ' || nvl(:old.is_active, 'null') || ' -> ' || nvl(:new.is_active, 'null'),
          ccrs_sec.current_username);
end;
/

create or replace trigger trg_audit_issues
after insert or update or delete on issues
for each row
declare
  l_action varchar2(6) := case when inserting then 'INSERT' when updating then 'UPDATE' else 'DELETE' end;
begin
  insert into audit_log (table_name, record_id, action, change_detail, changed_by)
  values ('ISSUES', nvl(:new.issue_id, :old.issue_id),
          l_action,
          'name: ' || nvl(:old.issue_name, 'null') || ' -> ' || nvl(:new.issue_name, 'null') ||
          '; active: ' || nvl(:old.is_active, 'null') || ' -> ' || nvl(:new.is_active, 'null'),
          ccrs_sec.current_username);
end;
/

create or replace trigger trg_audit_product_issues
after insert or delete on product_issues
for each row
declare
  l_action varchar2(6) := case when inserting then 'INSERT' when updating then 'UPDATE' else 'DELETE' end;
begin
  insert into audit_log (table_name, record_id, action, change_detail, changed_by)
  values ('PRODUCT_ISSUES', nvl(:new.product_id, :old.product_id) || '/' || nvl(:new.issue_id, :old.issue_id),
          l_action,
          case l_action when 'INSERT' then 'issue linked to product' else 'issue unlinked from product' end,
          ccrs_sec.current_username);
end;
/

create or replace trigger trg_audit_settings
after insert or update or delete on settings
for each row
declare
  l_action varchar2(6) := case when inserting then 'INSERT' when updating then 'UPDATE' else 'DELETE' end;
begin
  insert into audit_log (table_name, record_id, action, change_detail, changed_by)
  values ('SETTINGS', nvl(:new.setting_key, :old.setting_key),
          l_action,
          'value: ' || nvl(to_char(:old.setting_value), 'null') || ' -> ' || nvl(to_char(:new.setting_value), 'null'),
          ccrs_sec.current_username);
end;
/
