-- =============================================================================
-- 12_app_pkg.sql   (run as CCRS)
-- CCRS_APP : Option B user interface. One procedure per user action, run in
-- SQL Developer (View > Dbms Output, or SET SERVEROUTPUT ON). Each procedure
--   1. calls the API package (which checks the role and the rules)
--   2. COMMITs on success and prints a clear, formatted result
--   3. on error: ROLLBACK, prints the rule's message in a box, and stops
--
--   exec ccrs_app.login('admin')
--   exec ccrs_app.help
-- =============================================================================

create or replace package ccrs_app as
  -- everyone
  procedure login(p_username varchar2);
  procedure logout;
  procedure whoami;
  procedure help;
  procedure my_alerts(p_mark_read varchar2 default 'Y');
  procedure complaint_details(p_complaint_id number);
  procedure ask(p_question varchar2);
  procedure list_products;
  procedure list_issues(p_product varchar2);
  procedure list_responses;
  procedure find_company(p_text varchar2);

  -- CONSUMER
  procedure file_complaint(p_product     varchar2,
                           p_issue       varchar2,
                           p_company     varchar2,
                           p_narrative   varchar2,
                           p_state       varchar2 default null,
                           p_zip         varchar2 default null,
                           p_sub_product varchar2 default null,
                           p_sub_issue   varchar2 default null);
  procedure my_complaints;
  procedure reopen_complaint(p_complaint_id number, p_reason varchar2);   -- also ADMIN

  -- OFFICER
  procedure my_queue;
  procedure start_work(p_complaint_id number, p_note varchar2 default null);
  procedure record_response(p_complaint_id number, p_response varchar2);
  procedure close_complaint(p_complaint_id number, p_note varchar2);

  -- ADMIN
  procedure create_user(p_username varchar2, p_full_name varchar2, p_email varchar2,
                        p_role varchar2, p_state varchar2 default null);
  procedure deactivate_user(p_username varchar2, p_reason varchar2 default null);
  procedure reactivate_user(p_username varchar2);
  procedure list_users(p_role varchar2 default null);
  procedure assign_complaint(p_complaint_id number, p_officer varchar2);
  procedure attention_list;                                  -- Q5
  procedure officer_workload;
  procedure run_overdue_check;
  procedure add_product(p_name varchar2);
  procedure add_issue(p_issue varchar2, p_product varchar2);
  procedure set_setting(p_key varchar2, p_value number);
  procedure show_settings;
  procedure load_data(p_bucket number default null);
  procedure load_report(p_run_id number default null);
  procedure reject_report(p_run_id number default null, p_rows number default 10);
  procedure run_forecast;
  procedure forecast_report;
  procedure audit_trail(p_rows number default 20);
  procedure dashboard;

  -- ADMIN and OFFICER: the questions
  procedure report_products(p_top number default 10);        -- Q1
  procedure report_companies(p_top number default 10);       -- Q2
  procedure report_states(p_top number default 10);          -- Q3
  procedure report_monthly(p_last_months number default 18); -- Q4
end ccrs_app;
/

create or replace package body ccrs_app as

  c_width constant pls_integer := 90;

  -- ------------------------------------------------------- formatting -----
  procedure p(s varchar2 default null) is begin dbms_output.put_line(s); end;
  procedure line(c varchar2 default '-') is begin p(rpad(c, c_width, c)); end;
  procedure title(s varchar2) is
  begin
    line('=');
    p(' ' || upper(s) || '   [' || ccrs_sec.current_username ||
      nvl2(ccrs_sec.current_role, ' / ' || ccrs_sec.current_role, '') || ' | ' ||
      to_char(sysdate, 'DD-Mon-YYYY HH24:MI') || ']');
    line('=');
  end;
  procedure ok(s varchar2) is begin p('[OK] ' || s); end;
  function  col(s varchar2, w pls_integer) return varchar2 is
  begin
    return rpad(nvl(substr(s, 1, w - 1), ' '), w);
  end;
  function  num(n number, w pls_integer) return varchar2 is
  begin
    return lpad(nvl(to_char(n, 'fm999,999,990'), '-'), w);
  end;
  function  bar(n number, maxn number, w pls_integer default 25) return varchar2 is
  begin
    if nvl(maxn, 0) = 0 then return null; end if;
    return rpad('#', greatest(round(w * n / maxn), 1), '#');
  end;

  -- error box, rollback, stop
  procedure fail is
    l_code number := sqlcode;
    l_msg  varchar2(4000) := ccrs_err.clean_message(sqlerrm);
  begin
    rollback;
    p;
    p('+' || rpad('-', c_width - 2, '-') || '+');
    p('| ACTION REFUSED' || lpad('ORA' || l_code, c_width - 17) || ' |');
    -- word-wrap the message inside the box
    declare
      l_rest varchar2(4000) := l_msg;
      l_cut  pls_integer;
      w      pls_integer := c_width - 4;
    begin
      while l_rest is not null loop
        if length(l_rest) <= w then
          l_cut := length(l_rest);
        else
          l_cut := instr(substr(l_rest, 1, w + 1), ' ', -1);
          if l_cut <= 1 then l_cut := w; end if;
        end if;
        p('| ' || rpad(rtrim(substr(l_rest, 1, l_cut)), w) || ' |');
        l_rest := ltrim(substr(l_rest, l_cut + 1));
      end loop;
    end;
    p('+' || rpad('-', c_width - 2, '-') || '+');
    if l_code between -20999 and -20000 then
      raise_application_error(l_code, l_msg);
    else
      raise_application_error(-20000, 'ORA' || l_code || ': ' || l_msg);
    end if;
  end fail;

  -- ------------------------------------------------------- everyone -------
  procedure login(p_username varchar2) is
    l_unread pls_integer;
  begin
    ccrs_sec.login(p_username);
    select count(*) into l_unread from alerts
     where is_read = 'N'
       and (recipient_id = ccrs_sec.current_user_id
            or (recipient_id is null and ccrs_sec.current_role = 'ADMIN'));
    title('Welcome');
    ok('Logged in as ' || ccrs_sec.current_username || ' (' || ccrs_sec.current_role || ').');
    if l_unread > 0 then p('     You have ' || l_unread || ' unread alert(s): exec ccrs_app.my_alerts'); end if;
    p('     Type: exec ccrs_app.help   to see what you can do.');
  exception when others then fail;
  end;

  procedure logout is
  begin
    ok('Goodbye ' || ccrs_sec.current_username || '.');
    ccrs_sec.logout;
  end;

  procedure whoami is
    l app_users%rowtype;
  begin
    ccrs_sec.require_role('CONSUMER,OFFICER,ADMIN');
    select * into l from app_users where user_id = ccrs_sec.current_user_id;
    title('Who am I');
    p(' Username : ' || l.username);
    p(' Name     : ' || l.full_name);
    p(' Role     : ' || ccrs_sec.current_role);
    p(' Active   : ' || l.is_active);
    if ccrs_sec.current_role = 'OFFICER' then
      p(' Open complaints: ' || l.open_count || ' of ' || ccrs_sec.setting('MAX_OPEN_PER_OFFICER'));
    end if;
  exception when others then fail;
  end;

  procedure help is
    l_role varchar2(20);
  begin
    l_role := ccrs_sec.current_role;
    title('What you can do');
    p(' exec ccrs_app.login(''username'') / logout / whoami / my_alerts / ask(''question'')');
    p(' exec ccrs_app.complaint_details(id) / list_products / list_issues(''product'') / list_responses');
    if l_role is null or l_role = 'CONSUMER' then
      line; p(' CONSUMER');
      p(' exec ccrs_app.find_company(''part of name'')');
      p(' exec ccrs_app.file_complaint(p_product=>..., p_issue=>..., p_company=>..., p_narrative=>..., p_state=>''CA'')');
      p(' exec ccrs_app.my_complaints');
      p(' exec ccrs_app.reopen_complaint(id, ''reason'')        -- within 30 days of closing');
    end if;
    if l_role is null or l_role = 'OFFICER' then
      line; p(' OFFICER');
      p(' exec ccrs_app.my_queue');
      p(' exec ccrs_app.start_work(id)');
      p(' exec ccrs_app.record_response(id, ''Closed with explanation'')');
      p(' exec ccrs_app.close_complaint(id, ''resolution note'')');
      p(' exec ccrs_app.report_products / report_companies / report_states / report_monthly');
    end if;
    if l_role is null or l_role = 'ADMIN' then
      line; p(' ADMIN');
      p(' exec ccrs_app.dashboard / attention_list / officer_workload / run_overdue_check');
      p(' exec ccrs_app.assign_complaint(id, ''officer'')');
      p(' exec ccrs_app.create_user(''user'', ''Full Name'', ''mail@x.com'', ''OFFICER'')');
      p(' exec ccrs_app.deactivate_user(''user'', ''reason'') / reactivate_user(''user'') / list_users');
      p(' exec ccrs_app.add_product(''name'') / add_issue(''issue'', ''product'') / set_setting(key, value) / show_settings');
      p(' exec ccrs_app.load_data / load_report / reject_report');
      p(' exec ccrs_app.run_forecast / forecast_report / audit_trail');
      p(' exec ccrs_app.report_products / report_companies / report_states / report_monthly');
    end if;
    line('=');
  end help;

  procedure my_alerts(p_mark_read varchar2 default 'Y') is
    l_me    number;
    l_admin char(1);
    l_n     pls_integer := 0;
    cursor c_alerts(p_me number, p_admin char) is
      select alert_type, complaint_id, message, created_at, is_read
        from alerts
       where recipient_id = p_me or (recipient_id is null and p_admin = 'Y')
       order by is_read, created_at desc
       fetch first 25 rows only;
  begin
    ccrs_sec.require_role('CONSUMER,OFFICER,ADMIN');
    l_me := ccrs_sec.current_user_id;
    l_admin := case when ccrs_sec.has_role('ADMIN') then 'Y' else 'N' end;
    title('My alerts (newest 25)');
    p(' ' || col('New', 5) || col('Type', 12) || col('When', 18) || 'Message');
    line;
    for r in c_alerts(l_me, l_admin) loop
      p(' ' || col(case r.is_read when 'N' then '*' end, 5) || col(r.alert_type, 12) ||
        col(to_char(r.created_at, 'DD-Mon-YY HH24:MI'), 18) || substr(r.message, 1, 120));
      l_n := l_n + 1;
    end loop;
    if l_n = 0 then p(' No alerts.'); end if;
    if upper(p_mark_read) = 'Y' then
      ccrs_complaint_api.mark_alerts_read;
      commit;
    end if;
  exception when others then fail;
  end;

  procedure complaint_details(p_complaint_id number) is
    l v_complaints_full%rowtype;
  begin
    ccrs_complaint_api.assert_can_view(p_complaint_id);
    select * into l from v_complaints_full where complaint_id = p_complaint_id;
    title('Complaint ' || p_complaint_id);
    p(' Source      : ' || l.source || nvl2(l.cfpb_id, '  (CFPB id ' || l.cfpb_id || ')', ''));
    p(' Received    : ' || to_char(l.date_received, 'DD-Mon-YYYY') || '     Due: ' || to_char(l.due_date, 'DD-Mon-YYYY'));
    p(' Product     : ' || l.product || nvl2(l.sub_product, ' / ' || l.sub_product, ''));
    p(' Issue       : ' || l.issue || nvl2(l.sub_issue, ' / ' || l.sub_issue, ''));
    p(' Company     : ' || l.company);
    p(' State / ZIP : ' || nvl(l.state_code, '-') || ' / ' || nvl(l.zip3 || 'xx', '-'));
    p(' Status      : ' || l.status || case l.is_overdue when 'Y' then '   ** OVERDUE **' end);
    p(' Officer     : ' || nvl(l.officer, '(not assigned)'));
    p(' Response    : ' || nvl(l.company_response, '(none yet)') ||
      case l.timely when 'Y' then '  (on time)' when 'N' then '  (LATE)' end);
    if l.resolution_note is not null then p(' Resolution  : ' || l.resolution_note); end if;
    if l.closed_at is not null then p(' Closed      : ' || to_char(l.closed_at, 'DD-Mon-YYYY')); end if;
    for n in (select dbms_lob.substr(narrative, 600, 1) txt from complaints where complaint_id = p_complaint_id
                 and narrative is not null) loop
      line; p(' Narrative: '); p(' ' || n.txt || case when length(n.txt) >= 600 then ' ...' end);
    end loop;
    line; p(' History');
    for h in (select * from v_complaint_history where complaint_id = p_complaint_id order by history_id) loop
      p('  ' || to_char(h.changed_at, 'DD-Mon-YY HH24:MI') || '  ' || col(h.action, 18) ||
        col(h.old_status || nvl2(h.old_status, ' -> ', '') || h.new_status, 26) ||
        col(h.changed_by, 14) || substr(h.note, 1, 60));
    end loop;
    line('=');
  exception when others then fail;
  end;

  procedure ask(p_question varchar2) is
    l_sql    varchar2(32767);
    l_answer clob;
  begin
    ccrs_sec.require_role('CONSUMER,OFFICER,ADMIN');
    ccrs_ai.ccrs_ask.ask(p_question, l_sql, l_answer);
    insert into ai_questions (asked_by, question, sql_used, answer)
    values (ccrs_sec.current_username, substr(p_question, 1, 1000), substr(l_sql, 1, 4000), l_answer);
    commit;
    title('Ask the system');
    p(' Question : ' || p_question);
    line;
    p(' Answer   : ' || dbms_lob.substr(l_answer, 3000, 1));
    line;
    p(' Read from the views with: ' || nvl(substr(l_sql, 1, 600), '(no query)'));
    line('=');
  exception when others then fail;
  end;

  procedure list_products is
  begin
    ccrs_sec.require_role('CONSUMER,OFFICER,ADMIN');
    title('Products');
    for r in (select product_name, is_active,
                     (select count(*) from product_issues pi where pi.product_id = p.product_id) n_issues
                from products p order by product_name) loop
      p(' ' || col(r.product_name, 60) || num(r.n_issues, 5) || ' issues' ||
        case r.is_active when 'N' then '   (inactive)' end);
    end loop;
  exception when others then fail;
  end;

  procedure list_issues(p_product varchar2) is
    l_n pls_integer := 0;
  begin
    ccrs_sec.require_role('CONSUMER,OFFICER,ADMIN');
    title('Issues for ' || p_product);
    for r in (select i.issue_name from issues i
                join product_issues pi on pi.issue_id = i.issue_id
                join products p on p.product_id = pi.product_id
               where upper(p.product_name) = upper(trim(p_product)) and i.is_active = 'Y'
               order by i.issue_name) loop
      p(' - ' || r.issue_name); l_n := l_n + 1;
    end loop;
    if l_n = 0 then p(' No issues found. Check the product name with ccrs_app.list_products.'); end if;
  exception when others then fail;
  end;

  procedure list_responses is
  begin
    ccrs_sec.require_role('CONSUMER,OFFICER,ADMIN');
    title('Company responses');
    for r in (select response_text, closes_case from company_responses order by response_text) loop
      p(' - ' || col(r.response_text, 45) ||
        case r.closes_case when 'Y' then '(final answer)' else '(case stays in progress)' end);
    end loop;
  exception when others then fail;
  end;

  procedure find_company(p_text varchar2) is
  begin
    ccrs_sec.require_role('CONSUMER,OFFICER,ADMIN');
    title('Companies matching "' || p_text || '"');
    for r in (select company_name from companies
               where upper(company_name) like '%' || upper(trim(p_text)) || '%'
               order by company_name fetch first 20 rows only) loop
      p(' - ' || r.company_name);
    end loop;
  exception when others then fail;
  end;

  -- ------------------------------------------------------- consumer -------
  procedure file_complaint(p_product     varchar2,
                           p_issue       varchar2,
                           p_company     varchar2,
                           p_narrative   varchar2,
                           p_state       varchar2 default null,
                           p_zip         varchar2 default null,
                           p_sub_product varchar2 default null,
                           p_sub_issue   varchar2 default null) is
    l_id number;
  begin
    l_id := ccrs_complaint_api.file_complaint(p_product, p_issue, p_company, p_narrative,
                                              p_state, p_zip, p_sub_product, p_sub_issue);
    commit;
    title('Complaint filed');
    ok('Your complaint number is ' || l_id || '.');
    p('     The company must respond by ' ||
      to_char(trunc(sysdate) + ccrs_sec.setting('RESPONSE_DAYS'), 'DD-Mon-YYYY') || '.');
    p('     Follow it with: exec ccrs_app.complaint_details(' || l_id || ')');
  exception when others then fail;
  end;

  procedure my_complaints is
    l_n pls_integer := 0;
  begin
    ccrs_sec.require_role('CONSUMER');
    title('My complaints');
    p(' ' || col('ID', 8) || col('Received', 12) || col('Product', 26) || col('Company', 24) ||
      col('Status', 12) || 'Officer');
    line;
    for r in (select * from v_complaints_full where consumer_id = ccrs_sec.current_user_id
               order by complaint_id desc) loop
      p(' ' || col(r.complaint_id, 8) || col(to_char(r.date_received, 'DD-Mon-YY'), 12) ||
        col(r.product, 26) || col(r.company, 24) ||
        col(r.status || case r.is_overdue when 'Y' then '!' end, 12) || nvl(r.officer, '-'));
      l_n := l_n + 1;
    end loop;
    if l_n = 0 then p(' You have not filed any complaints yet.'); end if;
  exception when others then fail;
  end;

  procedure reopen_complaint(p_complaint_id number, p_reason varchar2) is
  begin
    ccrs_complaint_api.reopen_complaint(p_complaint_id, p_reason);
    commit;
    ok('Complaint ' || p_complaint_id || ' reopened. The officer has been alerted.');
  exception when others then fail;
  end;

  -- ------------------------------------------------------- officer --------
  procedure my_queue is
    l_n pls_integer := 0;
  begin
    ccrs_sec.require_role('OFFICER');
    title('My open complaints');
    p(' ' || col('ID', 8) || col('Received', 11) || col('Due', 11) || col('Product', 24) ||
      col('Company', 22) || col('Status', 12) || 'Flag');
    line;
    for r in (select * from v_complaints_full
               where assigned_officer_id = ccrs_sec.current_user_id and status <> 'CLOSED'
               order by due_date) loop
      p(' ' || col(r.complaint_id, 8) || col(to_char(r.date_received, 'DD-Mon-YY'), 11) ||
        col(to_char(r.due_date, 'DD-Mon-YY'), 11) || col(r.product, 24) || col(r.company, 22) ||
        col(r.status, 12) || case r.is_overdue when 'Y' then 'OVERDUE' end);
      l_n := l_n + 1;
    end loop;
    line;
    p(' ' || l_n || ' open of ' || ccrs_sec.setting('MAX_OPEN_PER_OFFICER') || ' allowed.');
  exception when others then fail;
  end;

  procedure start_work(p_complaint_id number, p_note varchar2 default null) is
  begin
    ccrs_complaint_api.start_work(p_complaint_id, p_note);
    commit;
    ok('Complaint ' || p_complaint_id || ' is now IN_PROGRESS.');
  exception when others then fail;
  end;

  procedure record_response(p_complaint_id number, p_response varchar2) is
    l_timely complaints.timely%type;
    l_status complaints.status%type;
  begin
    ccrs_complaint_api.record_response(p_complaint_id, p_response);
    select timely, status into l_timely, l_status from complaints where complaint_id = p_complaint_id;
    commit;
    ok('Response "' || p_response || '" recorded on complaint ' || p_complaint_id ||
       case l_timely when 'Y' then ' (on time).' else ' (LATE).' end || ' Status: ' || l_status);
  exception when others then fail;
  end;

  procedure close_complaint(p_complaint_id number, p_note varchar2) is
  begin
    ccrs_complaint_api.close_complaint(p_complaint_id, p_note);
    commit;
    ok('Complaint ' || p_complaint_id || ' closed. The consumer can reopen it within ' ||
       ccrs_sec.setting('REOPEN_DAYS') || ' days.');
  exception when others then fail;
  end;

  -- ------------------------------------------------------- admin ----------
  procedure create_user(p_username varchar2, p_full_name varchar2, p_email varchar2,
                        p_role varchar2, p_state varchar2 default null) is
  begin
    ccrs_admin_api.create_user(p_username, p_full_name, p_email, p_role, p_state);
    commit;
    ok('Account ' || lower(p_username) || ' created as ' || upper(p_role) || '.');
  exception when others then fail;
  end;

  procedure deactivate_user(p_username varchar2, p_reason varchar2 default null) is
  begin
    ccrs_admin_api.deactivate_user(p_username, p_reason);
    commit;
    ok('Account ' || lower(p_username) || ' deactivated. It can no longer perform any action.');
  exception when others then fail;
  end;

  procedure reactivate_user(p_username varchar2) is
  begin
    ccrs_admin_api.reactivate_user(p_username);
    commit;
    ok('Account ' || lower(p_username) || ' reactivated.');
  exception when others then fail;
  end;

  procedure list_users(p_role varchar2 default null) is
  begin
    ccrs_sec.require_role('ADMIN');
    title('Accounts');
    p(' ' || col('Username', 16) || col('Name', 26) || col('Role', 10) || col('Active', 8) || col('Open', 6) || 'Email');
    line;
    for r in (select u.*, ro.role_name from app_users u join roles ro on ro.role_id = u.role_id
               where p_role is null or ro.role_name = upper(p_role)
               order by ro.role_id desc, u.username) loop
      p(' ' || col(r.username, 16) || col(r.full_name, 26) || col(r.role_name, 10) ||
        col(r.is_active, 8) || col(case r.role_name when 'OFFICER' then to_char(r.open_count) end, 6) || r.email);
    end loop;
  exception when others then fail;
  end;

  procedure assign_complaint(p_complaint_id number, p_officer varchar2) is
  begin
    ccrs_complaint_api.assign_officer(p_complaint_id, p_officer);
    commit;
    ok('Complaint ' || p_complaint_id || ' assigned to ' || lower(p_officer) || '. The officer has been alerted.');
  exception when others then fail;
  end;

  procedure attention_list is
    l_n pls_integer := 0;
  begin
    ccrs_sec.require_role('ADMIN');
    title('Q5  Complaints that are overdue or unassigned right now');
    p(' ' || col('ID', 8) || col('Received', 11) || col('Days', 6) || col('Product', 24) ||
      col('Company', 22) || col('Status', 12) || col('Officer', 12) || 'Problem');
    line;
    for r in (select * from v_q5_attention order by overdue desc, days_open desc) loop
      p(' ' || col(r.complaint_id, 8) || col(to_char(r.date_received, 'DD-Mon-YY'), 11) ||
        col(r.days_open, 6) || col(r.product, 24) || col(r.company, 22) || col(r.status, 12) ||
        col(nvl(r.officer, '-'), 12) ||
        trim(case r.overdue when 'Y' then 'OVERDUE ' end || case r.unassigned when 'Y' then 'UNASSIGNED' end));
      l_n := l_n + 1;
    end loop;
    line;
    p(' ' || l_n || ' complaint(s) need attention.');
  exception when others then fail;
  end;

  procedure officer_workload is
  begin
    ccrs_sec.require_role('ADMIN');
    title('Officer workload');
    p(' ' || col('Officer', 16) || col('Active', 8) || col('Open', 6) || col('Overdue', 9) ||
      col('Closed', 8) || 'Load');
    line;
    for r in (select * from v_officer_workload order by open_count desc, officer) loop
      p(' ' || col(r.officer, 16) || col(r.is_active, 8) || col(r.open_count, 6) ||
        col(r.overdue_open, 9) || col(r.closed_total, 8) ||
        rpad(nvl(bar(r.open_count, r.max_open, 20), '.'), 21) || r.open_count || '/' || r.max_open);
    end loop;
  exception when others then fail;
  end;

  procedure run_overdue_check is
    l_n pls_integer;
  begin
    l_n := ccrs_complaint_api.mark_overdue;
    commit;
    ok(l_n || ' complaint(s) newly marked OVERDUE; alerts were raised for each.');
  exception when others then fail;
  end;

  procedure add_product(p_name varchar2) is
  begin
    ccrs_admin_api.add_product(p_name);
    commit;
    ok('Product "' || p_name || '" added.');
  exception when others then fail;
  end;

  procedure add_issue(p_issue varchar2, p_product varchar2) is
  begin
    ccrs_admin_api.add_issue(p_issue, p_product);
    commit;
    ok('Issue "' || p_issue || '" is now valid for "' || p_product || '".');
  exception when others then fail;
  end;

  procedure set_setting(p_key varchar2, p_value number) is
  begin
    ccrs_admin_api.set_setting(p_key, p_value);
    commit;
    ok('Setting ' || upper(p_key) || ' = ' || p_value);
  exception when others then fail;
  end;

  procedure show_settings is
  begin
    ccrs_sec.require_role('ADMIN');
    title('Settings');
    for r in (select * from settings order by setting_key) loop
      p(' ' || col(r.setting_key, 28) || num(r.setting_value, 6) || '   ' || r.description);
    end loop;
  exception when others then fail;
  end;

  procedure load_data(p_bucket number default null) is
  begin
    ccrs_load.run_load(p_bucket);
  exception when others then fail;
  end;

  procedure load_report(p_run_id number default null) is
  begin
    ccrs_sec.require_role('ADMIN');
    ccrs_load.print_report(p_run_id);
  exception when others then fail;
  end;

  procedure reject_report(p_run_id number default null, p_rows number default 10) is
    l_run number;
  begin
    ccrs_sec.require_role('ADMIN');
    select nvl(p_run_id, max(run_id)) into l_run from load_runs;
    title('Rejected rows - run ' || l_run);
    for s in (select reason_code, count(*) n from load_rejects where run_id = l_run
               group by reason_code order by n desc) loop
      p(' ' || col(s.reason_code, 24) || num(s.n, 8));
    end loop;
    line;
    p(' Examples (first ' || p_rows || '):');
    for r in (select * from load_rejects where run_id = l_run order by reject_id
               fetch first p_rows rows only) loop
      p('  stg ' || col(r.stg_id, 8) || col(r.reason_code, 22) || substr(r.reason_text, 1, 70));
    end loop;
  exception when others then fail;
  end;

  procedure run_forecast is
  begin
    ccrs_forecast.run_forecast;
    commit;
    ccrs_forecast.print_forecast;
  exception when others then fail;
  end;

  procedure forecast_report is
  begin
    ccrs_sec.require_role('ADMIN');
    ccrs_forecast.print_forecast;
  exception when others then fail;
  end;

  procedure audit_trail(p_rows number default 20) is
    cursor c_audit(p_n number) is
      select changed_at, changed_by, 'HISTORY' kind, 'Complaint ' || complaint_id what,
             action || ' ' || old_status || nvl2(old_status, '->', '') || new_status || ' ' || note detail
        from complaint_history
      union all
      select changed_at, changed_by, 'AUDIT', table_name || ' ' || record_id, action || ': ' || change_detail
        from audit_log
       order by 1 desc
       fetch first p_n rows only;
  begin
    ccrs_sec.require_role('ADMIN');
    title('Audit trail - latest ' || p_rows || ' changes');
    p(' ' || col('When', 17) || col('Who', 14) || col('Kind', 8) || col('Record', 22) || 'Change');
    line;
    for r in c_audit(p_rows) loop
      p(' ' || col(to_char(r.changed_at, 'DD-Mon-YY HH24:MI'), 17) || col(r.changed_by, 14) ||
        col(r.kind, 8) || col(r.what, 22) || substr(r.detail, 1, 80));
    end loop;
  exception when others then fail;
  end;

  procedure dashboard is
    l_total  number; l_live number; l_open number; l_unassigned number; l_overdue number;
    l_alerts number; l_officers number;
  begin
    ccrs_sec.require_role('ADMIN');
    select count(*), sum(case when source = 'LIVE' then 1 else 0 end),
           sum(case when source = 'LIVE' and status <> 'CLOSED' then 1 else 0 end),
           sum(case when source = 'LIVE' and status <> 'CLOSED' and assigned_officer_id is null then 1 else 0 end),
           sum(case when source = 'LIVE' and status <> 'CLOSED' and is_overdue = 'Y' then 1 else 0 end)
      into l_total, l_live, l_open, l_unassigned, l_overdue
      from complaints;
    select count(*) into l_alerts from alerts where recipient_id is null and is_read = 'N';
    select count(*) into l_officers from app_users u join roles r on r.role_id = u.role_id
     where r.role_name = 'OFFICER' and u.is_active = 'Y';
    title('Admin dashboard');
    p(' Complaints in database   ' || num(l_total, 10) || '   (historical CFPB sample + live)');
    p(' Live complaints          ' || num(l_live, 10));
    p(' Live and open            ' || num(l_open, 10));
    p(' Unassigned               ' || num(l_unassigned, 10));
    p(' Overdue                  ' || num(l_overdue, 10));
    p(' Active officers          ' || num(l_officers, 10));
    p(' Unread admin alerts      ' || num(l_alerts, 10));
    line;
    for f in (select * from v_forecast_latest where is_chosen = 'Y') loop
      p(' Forecast ' || to_char(f.target_month, 'Mon-YYYY') || ': ' || f.predicted || ' complaints (' ||
        f.method || '), capacity ' || f.capacity ||
        case f.over_capacity when 'Y' then '   ** ABOVE CAPACITY **' else '   (ok)' end);
    end loop;
    line('=');
  exception when others then fail;
  end;

  -- ------------------------------------------------------- questions ------
  procedure report_products(p_top number default 10) is
    l_max number;
  begin
    ccrs_sec.require_role('ADMIN,OFFICER');
    select max(complaints) into l_max from v_q1_products;
    title('Q1  Products with the most complaints');
    for r in (select * from v_q1_products where rnk <= p_top order by rnk) loop
      p(' ' || col(r.product, 32) || num(r.complaints, 8) || lpad(to_char(r.pct_of_all, 'fm990.0') || '%', 7) ||
        '  ' || bar(r.complaints, l_max));
    end loop;
    line;
    p(' Top issues');
    for r in (select * from v_q1_product_issues where overall_rank <= p_top order by overall_rank) loop
      p(' ' || col(r.issue, 52) || col(r.product, 24) || num(r.complaints, 8));
    end loop;
  exception when others then fail;
  end;

  procedure report_companies(p_top number default 10) is
  begin
    ccrs_sec.require_role('ADMIN,OFFICER');
    title('Q2  Companies: most complaints, and most late answers');
    p(' ' || col('Company', 44) || lpad('Complaints', 11) || lpad('Late', 7) || lpad('Late %', 8));
    line;
    for r in (select * from v_q2_companies where rank_by_volume <= p_top order by rank_by_volume) loop
      p(' ' || col(r.company, 44) || num(r.complaints, 11) || num(r.late_responses, 7) ||
        lpad(nvl(to_char(r.late_pct, 'fm990.0'), '-'), 8));
    end loop;
    line;
    p(' Highest late-answer rate (companies with at least 30 complaints)');
    for r in (select * from v_q2_companies where complaints >= 30
               order by late_pct desc nulls last, complaints desc fetch first p_top rows only) loop
      p(' ' || col(r.company, 44) || num(r.complaints, 11) || num(r.late_responses, 7) ||
        lpad(to_char(r.late_pct, 'fm990.0'), 8));
    end loop;
  exception when others then fail;
  end;

  procedure report_states(p_top number default 10) is
    l_max number;
  begin
    ccrs_sec.require_role('ADMIN,OFFICER');
    select max(complaints) into l_max from v_q3_states;
    title('Q3  States with the most complaints');
    for r in (select * from v_q3_states where rnk <= p_top order by rnk) loop
      p(' ' || col(r.state_code || ' ' || r.state_name, 26) || num(r.complaints, 8) ||
        lpad(to_char(r.pct_of_all, 'fm990.0') || '%', 7) || '  ' || bar(r.complaints, l_max));
    end loop;
  exception when others then fail;
  end;

  procedure report_monthly(p_last_months number default 18) is
    l_max number;
  begin
    ccrs_sec.require_role('ADMIN,OFFICER');
    title('Q4  Complaints per month (last ' || p_last_months || ' months of data)');
    select max(complaints) into l_max from v_q4_monthly;
    -- the CFPB history only; complaints filed live in this system are counted below
    for r in (select * from (select * from v_q4_monthly where complaints > live_complaints
                              order by month_start desc fetch first p_last_months rows only)
               order by month_start) loop
      p(' ' || col(to_char(r.month_start, 'Mon-YYYY'), 10) || num(r.complaints, 7) || '  ' || bar(r.complaints, l_max, 40));
    end loop;
    for r in (select sum(live_complaints) n from v_q4_monthly) loop
      p(' + ' || nvl(r.n, 0) || ' complaints filed live in this system.');
    end loop;
    line;
    for f in (select * from v_forecast_latest order by method) loop
      p(' Forecast ' || to_char(f.target_month, 'Mon-YYYY') || '  ' || col(f.method, 14) || num(f.predicted, 7) ||
        '   backtest MAE ' || f.backtest_mae || case f.is_chosen when 'Y' then '  <== chosen' end);
    end loop;
  exception when others then fail;
  end;

end ccrs_app;
/
