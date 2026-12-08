-- =============================================================================
-- 14_demo.sql   (run as CCRS in SQL Developer with F5, or in SQL*Plus)
-- Walks through every role and every business rule. Lines marked [MUST FAIL]
-- show a rule stopping a wrong action with a clear message.
-- Run AFTER the data is loaded:  exec ccrs_app.login('admin'); exec ccrs_app.load_data;
-- =============================================================================
set serveroutput on size unlimited
set linesize 200 feedback off verify off define off
whenever sqlerror continue

prompt
prompt ######## 1. ADMIN creates accounts ########################################
exec ccrs_app.login('admin')
exec ccrs_app.create_user('officer1', 'Aline Uwase',      'aline@ccrs.local',  'OFFICER')
exec ccrs_app.create_user('officer2', 'Eric Mugisha',     'eric@ccrs.local',   'OFFICER')
exec ccrs_app.create_user('officer3', 'Grace Iradukunda', 'grace@ccrs.local',  'OFFICER')
exec ccrs_app.create_user('officer4', 'Jean Habimana',    'jean@ccrs.local',   'OFFICER')
exec ccrs_app.create_user('officer5', 'Diane Keza',       'diane@ccrs.local',  'OFFICER')
exec ccrs_app.create_user('alice',    'Alice Johnson',    'alice@mail.com',    'CONSUMER', 'CA')
exec ccrs_app.create_user('bob',      'Bob Smith',        'bob@mail.com',      'CONSUMER', 'TX')
prompt [MUST FAIL] same username again
exec ccrs_app.create_user('alice',    'Alice Again',      'alice2@mail.com',   'CONSUMER')
exec ccrs_app.list_users

prompt
prompt ######## 2. CONSUMER files a complaint (rule 1) ###########################
exec ccrs_app.find_company('bank of america')
exec ccrs_app.login('alice')
exec ccrs_app.list_issues('Credit card')
exec ccrs_app.file_complaint(p_product => 'Credit card', p_issue => 'Billing disputes', p_company => 'BANK OF AMERICA, NATIONAL ASSOCIATION', p_narrative => 'I was charged twice for the same purchase and the bank refuses to refund me.', p_state => 'CA', p_zip => '90210')
prompt [MUST FAIL] rule 1 - product does not exist
exec ccrs_app.file_complaint(p_product => 'Spaceship loan', p_issue => 'Billing disputes', p_company => 'BANK OF AMERICA, NATIONAL ASSOCIATION', p_narrative => 'This product does not exist in the system at all.')
prompt [MUST FAIL] rule 1 - issue does not belong to this product
exec ccrs_app.file_complaint(p_product => 'Mortgage', p_issue => 'Billing disputes', p_company => 'BANK OF AMERICA, NATIONAL ASSOCIATION', p_narrative => 'Billing disputes is a credit card issue, not a mortgage issue.')
prompt [MUST FAIL] a consumer cannot assign officers
exec ccrs_app.assign_complaint(1, 'officer1')
exec ccrs_app.my_complaints

-- remember alice's complaint id for the rest of the demo
column cid new_value cid noprint
select max(complaint_id) cid from complaints where source = 'LIVE';
set define on

prompt
prompt ######## 3. ADMIN assigns, OFFICER works it (rules 2 and 3) ##############
exec ccrs_app.login('admin')
exec ccrs_app.attention_list
exec ccrs_app.assign_complaint(&cid, 'officer1')
exec ccrs_app.login('officer2')
prompt [MUST FAIL] rule 3 - officer2 is not the assigned officer
exec ccrs_app.record_response(&cid, 'Closed with explanation')
exec ccrs_app.login('officer1')
exec ccrs_app.my_alerts
exec ccrs_app.my_queue
exec ccrs_app.start_work(&cid)
prompt [MUST FAIL] rule 2 - no company response yet
exec ccrs_app.close_complaint(&cid, 'Refund issued')
exec ccrs_app.record_response(&cid, 'Closed with monetary relief')
prompt [MUST FAIL] rule 2 - no resolution note
exec ccrs_app.close_complaint(&cid, null)
exec ccrs_app.close_complaint(&cid, 'Bank refunded the duplicate charge of $54.20.')

prompt
prompt ######## 4. CONSUMER reopens within 30 days, then too late (rule 6) ######
exec ccrs_app.login('alice')
exec ccrs_app.reopen_complaint(&cid, 'The refund never arrived on my card.')
exec ccrs_app.login('officer1')
exec ccrs_app.record_response(&cid, 'Closed with monetary relief')
exec ccrs_app.close_complaint(&cid, 'Refund re-sent and confirmed by the bank.')
prompt -- TEST ONLY: pretend the complaint was closed 31 days ago
exec ccrs_sec.api_on
update complaints set closed_at = sysdate - 31 where complaint_id = &cid;
exec ccrs_sec.api_off
commit;
exec ccrs_app.login('alice')
prompt [MUST FAIL] rule 6 - more than 30 days since closing
exec ccrs_app.reopen_complaint(&cid, 'Still not happy.')
prompt [MUST FAIL] consumers only see their own complaints
exec ccrs_app.login('bob')
exec ccrs_app.complaint_details(&cid)

prompt
prompt ######## 5. Officer capacity: max 20 open complaints (rule 5) ############
exec ccrs_app.login('bob')
begin
  for i in 1 .. 22 loop
    ccrs_app.file_complaint(p_product => 'Mortgage', p_issue => 'Loan servicing, payments, escrow account',
                            p_company => 'WELLS FARGO BANK, NATIONAL ASSOCIATION',
                            p_narrative => 'Escrow payment was applied late, test complaint number ' || i, p_state => 'TX');
  end loop;
end;
/
exec ccrs_app.login('admin')
declare
  n pls_integer := 0;
begin
  for c in (select complaint_id from complaints
             where source = 'LIVE' and status = 'NEW' order by complaint_id fetch first 20 rows only) loop
    ccrs_complaint_api.assign_officer(c.complaint_id, 'officer3');
    n := n + 1;
  end loop;
  commit;
  dbms_output.put_line('[OK] ' || n || ' complaints assigned to officer3');
end;
/
exec ccrs_app.officer_workload
column nid new_value nid noprint
select min(complaint_id) nid from complaints where source = 'LIVE' and status = 'NEW';
prompt [MUST FAIL] rule 5 - officer3 already holds 20 open complaints
exec ccrs_app.assign_complaint(&nid, 'officer3')
exec ccrs_app.assign_complaint(&nid, 'officer4')

prompt
prompt ######## 6. Overdue after 15 days (rule 7) ###############################
prompt -- TEST ONLY: pretend one assigned complaint was received 20 days ago
exec ccrs_sec.api_on
update complaints set date_received = trunc(sysdate) - 20 where complaint_id = &nid;
exec ccrs_sec.api_off
commit;
exec ccrs_app.run_overdue_check
exec ccrs_app.attention_list
exec ccrs_app.login('officer4')
exec ccrs_app.my_alerts

prompt
prompt ######## 7. Inactive accounts (rule 4) and role checks ###################
exec ccrs_app.login('admin')
exec ccrs_app.deactivate_user('officer4', 'Left the company')
prompt [MUST FAIL] rule 4 - inactive account cannot log in
exec ccrs_app.login('officer4')
exec ccrs_app.login('admin')
prompt [MUST FAIL] rule 4 - an inactive officer cannot receive complaints
exec ccrs_app.assign_complaint(&nid, 'officer4')
exec ccrs_app.attention_list
exec ccrs_app.reactivate_user('officer4')
prompt [MUST FAIL] direct SQL cannot skip the role checks
update complaints set status = 'CLOSED' where complaint_id = &cid;
exec ccrs_app.login('officer1')
prompt [MUST FAIL] an officer cannot create accounts
exec ccrs_app.create_user('mallory', 'Mallory', 'm@x.com', 'ADMIN')

prompt
prompt ######## 8. History, alerts, reports, forecast ##########################
exec ccrs_app.login('admin')
exec ccrs_app.complaint_details(&cid)
exec ccrs_app.my_alerts('N')
exec ccrs_app.audit_trail(25)
exec ccrs_app.report_products
exec ccrs_app.report_companies
exec ccrs_app.report_states
exec ccrs_app.run_forecast
exec ccrs_app.report_monthly
exec ccrs_app.dashboard
set define off
