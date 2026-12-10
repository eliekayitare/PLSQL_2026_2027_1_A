-- =============================================================================
-- video_demo.sql   (3-minute video; run as CCRS in SQL Developer)
-- Safe to run again and again: it only files a NEW complaint each time.
-- In SQL Plus:  @video_demo   then press Enter at each pause to go to the next part.
-- =============================================================================
set serveroutput on size unlimited
set linesize 120 pagesize 100 feedback off verify off define off
whenever sqlerror continue

clear screen
-- ===== PART 1: the data that was loaded and cleaned =========================
exec ccrs_app.login('admin')
exec ccrs_app.dashboard
exec ccrs_app.load_report

pause
clear screen
-- ===== PART 2: a consumer files a complaint, the rules stop wrong actions ===
exec ccrs_app.login('alice')
exec ccrs_app.file_complaint(p_product => 'Credit card', p_issue => 'Billing disputes', p_company => 'BANK OF AMERICA, NATIONAL ASSOCIATION', p_narrative => 'I was charged twice for the same purchase and the bank refuses to refund me.', p_state => 'CA', p_zip => '90210')
prompt [MUST FAIL] issue does not belong to this product
exec ccrs_app.file_complaint(p_product => 'Mortgage', p_issue => 'Billing disputes', p_company => 'BANK OF AMERICA, NATIONAL ASSOCIATION', p_narrative => 'Billing disputes is a credit card issue, not a mortgage issue.')
prompt [MUST FAIL] a consumer cannot assign officers
exec ccrs_app.assign_complaint(1, 'officer1')

column cid new_value cid noprint
select max(complaint_id) cid from complaints where source = 'LIVE';
set define on

pause
clear screen
-- ===== PART 3: admin assigns, only the assigned officer may act =============
exec ccrs_app.login('admin')
exec ccrs_app.assign_complaint(&cid, 'officer1')
exec ccrs_app.login('officer2')
prompt [MUST FAIL] officer2 is not the assigned officer
exec ccrs_app.record_response(&cid, 'Closed with explanation')
exec ccrs_app.login('officer1')
exec ccrs_app.my_alerts
prompt [MUST FAIL] cannot close without a company response
exec ccrs_app.close_complaint(&cid, 'Refund issued')
exec ccrs_app.record_response(&cid, 'Closed with monetary relief')
exec ccrs_app.close_complaint(&cid, 'Bank refunded the duplicate charge.')

pause
clear screen
-- ===== PART 4: what the triggers did automatically (history) ================
exec ccrs_app.complaint_details(&cid)

pause
clear screen
-- ===== PART 5: analysis and prediction ======================================
exec ccrs_app.login('admin')
exec ccrs_app.report_companies(5)
exec ccrs_app.forecast_report
prompt
prompt ===== End of the database part. Now open the AI page: http://localhost:8501 =====
