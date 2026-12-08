-- =============================================================================
-- 07_complaint_api.sql   (run as CCRS)
-- CCRS_COMPLAINT_API : every complaint action, with the role check and the
-- business rules. Rules are checked here first (clear message), and the
-- triggers check rules 2, 5 and 6 again as a safety net.
--
--  Rule 1  valid product and issue                     file_complaint
--  Rule 2  close needs response + resolution note      close_complaint (+ trigger T2)
--  Rule 3  only the assigned officer updates/closes     assert_assigned
--  Rule 4  inactive account cannot act                  ccrs_sec.require_role
--  Rule 5  officer max 20 open complaints               assign_officer (+ trigger T4)
--  Rule 6  no reopen more than 30 days after closing    reopen_complaint (+ trigger T2)
--  Rule 7  no response after 15 days -> overdue + alert mark_overdue (+ trigger T5)
-- =============================================================================

create or replace package ccrs_complaint_api as
  -- CONSUMER
  function  file_complaint(p_product     varchar2,
                           p_issue       varchar2,
                           p_company     varchar2,
                           p_narrative   varchar2,
                           p_state       varchar2 default null,
                           p_zip         varchar2 default null,
                           p_sub_product varchar2 default null,
                           p_sub_issue   varchar2 default null) return number;
  -- CONSUMER (own complaint) or ADMIN
  procedure reopen_complaint(p_complaint_id number, p_reason varchar2);
  -- ADMIN
  procedure assign_officer(p_complaint_id number, p_officer varchar2);
  -- OFFICER (assigned one only)
  procedure record_response(p_complaint_id number, p_response varchar2);
  procedure start_work(p_complaint_id number, p_note varchar2 default null);
  procedure close_complaint(p_complaint_id number, p_note varchar2);
  -- ADMIN, or the scheduler job. Returns how many complaints became overdue.
  function  mark_overdue return pls_integer;
  -- anyone: may the logged-in person see this complaint? raises if not
  procedure assert_can_view(p_complaint_id number);
  -- mark the logged-in person's alerts as read
  procedure mark_alerts_read;
end ccrs_complaint_api;
/

create or replace package body ccrs_complaint_api as

  function get_complaint(p_id number) return complaints%rowtype is
    l complaints%rowtype;
  begin
    select * into l from complaints where complaint_id = p_id;
    return l;
  exception
    when no_data_found then
      ccrs_err.raise_err(ccrs_err.c_not_found, 'Complaint ' || nvl(to_char(p_id), '(none)') || ' does not exist.');
  end;

  -- Rule 3
  procedure assert_assigned(p_c complaints%rowtype) is
  begin
    if p_c.assigned_officer_id is null then
      ccrs_err.raise_err(ccrs_err.c_not_assigned,
        'Complaint ' || p_c.complaint_id || ' is not assigned to any officer yet.');
    end if;
    if p_c.assigned_officer_id <> ccrs_sec.current_user_id then
      ccrs_err.raise_err(ccrs_err.c_not_assigned,
        'Only the assigned officer can update or close complaint ' || p_c.complaint_id || '.');
    end if;
  end;

  procedure assert_open(p_c complaints%rowtype) is
  begin
    if p_c.status = 'CLOSED' then
      ccrs_err.raise_err(ccrs_err.c_bad_transition,
        'Complaint ' || p_c.complaint_id || ' is closed. It must be reopened first.');
    end if;
    if p_c.source = 'HISTORICAL' then
      ccrs_err.raise_err(ccrs_err.c_bad_transition,
        'Complaint ' || p_c.complaint_id || ' is a historical record and cannot be changed.');
    end if;
  end;

  procedure assert_can_view(p_complaint_id number) is
    l complaints%rowtype;
  begin
    ccrs_sec.require_role('CONSUMER,OFFICER,ADMIN');
    l := get_complaint(p_complaint_id);
    if ccrs_sec.has_role('CONSUMER') and nvl(l.consumer_id, -1) <> ccrs_sec.current_user_id then
      ccrs_err.raise_err(ccrs_err.c_not_owner,
        'Consumers can only see their own complaints. Complaint ' || p_complaint_id || ' is not yours.');
    end if;
    if ccrs_sec.has_role('OFFICER') and nvl(l.assigned_officer_id, -1) <> ccrs_sec.current_user_id then
      ccrs_err.raise_err(ccrs_err.c_not_assigned,
        'Officers can only see complaints assigned to them. Complaint ' || p_complaint_id || ' is not.');
    end if;
  end;

  -- ------------------------------------------------------------------------
  function file_complaint(p_product     varchar2,
                          p_issue       varchar2,
                          p_company     varchar2,
                          p_narrative   varchar2,
                          p_state       varchar2 default null,
                          p_zip         varchar2 default null,
                          p_sub_product varchar2 default null,
                          p_sub_issue   varchar2 default null) return number is
    l_product_id  products.product_id%type;
    l_prod_active products.is_active%type;
    l_issue_id    issues.issue_id%type;
    l_iss_active  issues.is_active%type;
    l_company_id  companies.company_id%type;
    l_sub_prod    sub_products.sub_product_id%type;
    l_sub_iss     sub_issues.sub_issue_id%type;
    l_state       states.state_code%type;
    l_linked      pls_integer;
    l_new_id      complaints.complaint_id%type;
  begin
    ccrs_sec.require_role('CONSUMER');

    -- Rule 1: product
    begin
      select product_id, is_active into l_product_id, l_prod_active
        from products where upper(product_name) = upper(trim(p_product));
    exception when no_data_found then
      ccrs_err.raise_err(ccrs_err.c_bad_category,
        'Invalid product "' || p_product || '". Run ccrs_app.list_products to see valid products.');
    end;
    if l_prod_active = 'N' then
      ccrs_err.raise_err(ccrs_err.c_bad_category, 'Product "' || p_product || '" is no longer accepted.');
    end if;

    -- Rule 1: issue, and it must belong to that product
    begin
      select issue_id, is_active into l_issue_id, l_iss_active
        from issues where upper(issue_name) = upper(trim(p_issue));
    exception when no_data_found then
      ccrs_err.raise_err(ccrs_err.c_bad_category,
        'Invalid issue "' || p_issue || '". Run ccrs_app.list_issues(''' || p_product || ''') to see valid issues.');
    end;
    select count(*) into l_linked from product_issues
     where product_id = l_product_id and issue_id = l_issue_id;
    if l_linked = 0 or l_iss_active = 'N' then
      ccrs_err.raise_err(ccrs_err.c_bad_category,
        'Issue "' || p_issue || '" is not a valid issue for product "' || p_product || '".');
    end if;

    begin
      select company_id into l_company_id from companies
       where upper(company_name) = upper(trim(p_company));
    exception when no_data_found then
      ccrs_err.raise_err(ccrs_err.c_bad_input,
        'Unknown company "' || p_company || '". Run ccrs_app.find_company(''part of name'').');
    end;

    if trim(p_narrative) is null or length(trim(p_narrative)) < 20 then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Please describe the problem in at least 20 characters.');
    end if;

    if p_state is not null then
      begin
        select state_code into l_state from states where state_code = upper(trim(p_state));
      exception when no_data_found then
        ccrs_err.raise_err(ccrs_err.c_bad_input, 'Unknown state code "' || p_state || '". Use 2 letters, e.g. CA.');
      end;
    end if;
    if p_zip is not null and ccrs_load.clean_zip3(p_zip) is null then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'ZIP code "' || p_zip || '" is not valid (5 digits).');
    end if;

    if p_sub_product is not null then
      begin
        select sub_product_id into l_sub_prod from sub_products
         where product_id = l_product_id and upper(sub_product_name) = upper(trim(p_sub_product));
      exception when no_data_found then
        ccrs_err.raise_err(ccrs_err.c_bad_category, 'Sub-product "' || p_sub_product || '" does not belong to "' || p_product || '".');
      end;
    end if;
    if p_sub_issue is not null then
      begin
        select sub_issue_id into l_sub_iss from sub_issues
         where issue_id = l_issue_id and upper(sub_issue_name) = upper(trim(p_sub_issue));
      exception when no_data_found then
        ccrs_err.raise_err(ccrs_err.c_bad_category, 'Sub-issue "' || p_sub_issue || '" does not belong to "' || p_issue || '".');
      end;
    end if;

    ccrs_sec.api_on;
    insert into complaints (source, consumer_id, product_id, sub_product_id, issue_id, sub_issue_id,
                            company_id, channel_id, state_code, zip3, narrative, date_received, status)
    values ('LIVE', ccrs_sec.current_user_id, l_product_id, l_sub_prod, l_issue_id, l_sub_iss,
            l_company_id, (select channel_id from channels where upper(channel_name) = 'WEB'),
            l_state, ccrs_load.clean_zip3(p_zip), trim(p_narrative), trunc(sysdate), 'NEW')
    returning complaint_id into l_new_id;
    ccrs_sec.api_off;
    return l_new_id;
  exception
    when others then ccrs_sec.api_off; raise;
  end file_complaint;

  -- ------------------------------------------------------------------------
  procedure assign_officer(p_complaint_id number, p_officer varchar2) is
    l        complaints%rowtype;
    l_off_id app_users.user_id%type;
    l_role   roles.role_name%type;
    l_active app_users.is_active%type;
    l_open   app_users.open_count%type;
    l_max    number := ccrs_sec.setting('MAX_OPEN_PER_OFFICER');
  begin
    ccrs_sec.require_role('ADMIN');
    l := get_complaint(p_complaint_id);
    assert_open(l);

    begin
      select u.user_id, r.role_name, u.is_active, u.open_count
        into l_off_id, l_role, l_active, l_open
        from app_users u join roles r on r.role_id = u.role_id
       where u.username = lower(trim(p_officer));
    exception when no_data_found then
      ccrs_err.raise_err(ccrs_err.c_not_found, 'No account named "' || p_officer || '".');
    end;
    if l_role <> 'OFFICER' then
      ccrs_err.raise_err(ccrs_err.c_bad_input, '"' || p_officer || '" is ' || l_role || ', not an OFFICER.');
    end if;
    if l_active = 'N' then
      ccrs_err.raise_err(ccrs_err.c_inactive, 'Officer "' || p_officer || '" is inactive and cannot receive complaints.');
    end if;
    if l.assigned_officer_id = l_off_id then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Complaint ' || p_complaint_id || ' is already assigned to ' || p_officer || '.');
    end if;
    -- Rule 5
    if l_open >= l_max then
      ccrs_err.raise_err(ccrs_err.c_capacity,
        'Officer "' || p_officer || '" already holds ' || l_open || ' open complaints (limit ' || l_max ||
        '). Assign it to another officer.');
    end if;

    ccrs_sec.api_on;
    update complaints
       set assigned_officer_id = l_off_id,
           status = case when status in ('NEW') then 'ASSIGNED' else status end
     where complaint_id = p_complaint_id;
    ccrs_sec.api_off;
  exception
    when others then ccrs_sec.api_off; raise;
  end assign_officer;

  -- ------------------------------------------------------------------------
  procedure start_work(p_complaint_id number, p_note varchar2 default null) is
    l complaints%rowtype;
  begin
    ccrs_sec.require_role('OFFICER');
    l := get_complaint(p_complaint_id);
    assert_assigned(l);
    assert_open(l);
    if l.status not in ('ASSIGNED', 'REOPENED') then
      ccrs_err.raise_err(ccrs_err.c_bad_transition,
        'Complaint ' || p_complaint_id || ' is ' || l.status || '; work can only start on ASSIGNED or REOPENED complaints.');
    end if;
    ccrs_sec.api_on;
    ccrs_sec.set_note(nvl(p_note, 'Officer started work'));
    update complaints set status = 'IN_PROGRESS' where complaint_id = p_complaint_id;
    ccrs_sec.set_note(null);
    ccrs_sec.api_off;
  exception
    when others then ccrs_sec.set_note(null); ccrs_sec.api_off; raise;
  end start_work;

  -- ------------------------------------------------------------------------
  procedure record_response(p_complaint_id number, p_response varchar2) is
    l        complaints%rowtype;
    l_resp   company_responses%rowtype;
  begin
    ccrs_sec.require_role('OFFICER');
    l := get_complaint(p_complaint_id);
    assert_assigned(l);                                    -- rule 3
    assert_open(l);
    begin
      select * into l_resp from company_responses where upper(response_text) = upper(trim(p_response));
    exception when no_data_found then
      ccrs_err.raise_err(ccrs_err.c_bad_input,
        'Unknown company response "' || p_response || '". Run ccrs_app.list_responses to see valid ones.');
    end;
    ccrs_sec.api_on;
    update complaints
       set response_id = l_resp.response_id,
           status      = case l_resp.closes_case when 'Y' then 'RESPONDED' else 'IN_PROGRESS' end
     where complaint_id = p_complaint_id;
    ccrs_sec.api_off;
  exception
    when others then ccrs_sec.api_off; raise;
  end record_response;

  -- ------------------------------------------------------------------------
  procedure close_complaint(p_complaint_id number, p_note varchar2) is
    l complaints%rowtype;
  begin
    ccrs_sec.require_role('OFFICER');
    l := get_complaint(p_complaint_id);
    assert_assigned(l);                                    -- rule 3
    assert_open(l);
    -- rule 2
    if l.response_id is null then
      ccrs_err.raise_err(ccrs_err.c_cannot_close,
        'Complaint ' || p_complaint_id || ' cannot be closed: record the company response first.');
    end if;
    if trim(p_note) is null then
      ccrs_err.raise_err(ccrs_err.c_cannot_close,
        'Complaint ' || p_complaint_id || ' cannot be closed without a resolution note.');
    end if;
    ccrs_sec.api_on;
    update complaints
       set status = 'CLOSED', resolution_note = trim(p_note)
     where complaint_id = p_complaint_id;
    ccrs_sec.api_off;
  exception
    when others then ccrs_sec.api_off; raise;
  end close_complaint;

  -- ------------------------------------------------------------------------
  procedure reopen_complaint(p_complaint_id number, p_reason varchar2) is
    l      complaints%rowtype;
    l_days number := ccrs_sec.setting('REOPEN_DAYS');
  begin
    ccrs_sec.require_role('CONSUMER,ADMIN');
    l := get_complaint(p_complaint_id);
    if ccrs_sec.has_role('CONSUMER') and nvl(l.consumer_id, -1) <> ccrs_sec.current_user_id then
      ccrs_err.raise_err(ccrs_err.c_not_owner, 'You can only reopen your own complaints.');
    end if;
    if l.status <> 'CLOSED' then
      ccrs_err.raise_err(ccrs_err.c_bad_transition, 'Complaint ' || p_complaint_id || ' is not closed (status ' || l.status || ').');
    end if;
    if l.source = 'HISTORICAL' then
      ccrs_err.raise_err(ccrs_err.c_reopen_expired, 'Complaint ' || p_complaint_id || ' is a historical record and cannot be reopened.');
    end if;
    -- rule 6
    if l.closed_at < sysdate - l_days then
      ccrs_err.raise_err(ccrs_err.c_reopen_expired,
        'Complaint ' || p_complaint_id || ' was closed on ' || to_char(l.closed_at, 'DD-Mon-YYYY') ||
        '. It can only be reopened within ' || l_days || ' days of closing.');
    end if;
    if trim(p_reason) is null then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Please give a reason for reopening.');
    end if;
    ccrs_sec.api_on;
    ccrs_sec.set_note(trim(p_reason));
    update complaints set status = 'REOPENED' where complaint_id = p_complaint_id;
    ccrs_sec.set_note(null);
    ccrs_sec.api_off;
  exception
    when others then ccrs_sec.set_note(null); ccrs_sec.api_off; raise;
  end reopen_complaint;

  -- ------------------------------------------------------------------------
  -- Rule 7. BULK COLLECT the late ones, FORALL update; trigger T5 raises alerts.
  function mark_overdue return pls_integer is
    type t_ids is table of complaints.complaint_id%type;
    l_ids t_ids;
  begin
    -- the nightly scheduler job runs as the system; a person must be ADMIN
    if sys_context('USERENV', 'BG_JOB_ID') is null then
      ccrs_sec.require_role('ADMIN');
    end if;

    select complaint_id bulk collect into l_ids
      from complaints
     where source = 'LIVE'
       and status <> 'CLOSED'
       and response_id is null
       and is_overdue = 'N'
       and trunc(sysdate) > due_date;

    ccrs_sec.api_on;
    forall i in 1 .. l_ids.count
      update complaints set is_overdue = 'Y' where complaint_id = l_ids(i);
    ccrs_sec.api_off;
    return l_ids.count;
  exception
    when others then ccrs_sec.api_off; raise;
  end mark_overdue;

  procedure mark_alerts_read is
    l_admin char(1);
    l_me    number;
  begin
    ccrs_sec.require_role('CONSUMER,OFFICER,ADMIN');
    l_admin := case when ccrs_sec.has_role('ADMIN') then 'Y' else 'N' end;
    l_me    := ccrs_sec.current_user_id;
    update alerts set is_read = 'Y'
     where is_read = 'N'
       and (recipient_id = l_me or (recipient_id is null and l_admin = 'Y'));
  end;

end ccrs_complaint_api;
/
