-- =============================================================================
-- 13_jobs.sql   (run as CCRS)
-- Nightly job for rule 7: marks unanswered complaints overdue after 15 days.
-- The job runs as the system (BG_JOB_ID is set), so mark_overdue allows it
-- without a logged-in person; trigger T5 then raises the alerts.
-- =============================================================================
begin
  dbms_scheduler.drop_job('CCRS_OVERDUE_JOB', force => true);
exception when others then null;
end;
/
begin
  dbms_scheduler.create_job(
    job_name        => 'CCRS_OVERDUE_JOB',
    job_type        => 'PLSQL_BLOCK',
    job_action      => 'declare n pls_integer; begin n := ccrs_complaint_api.mark_overdue; commit; end;',
    start_date      => trunc(systimestamp) + interval '1' day + interval '1' hour,
    repeat_interval => 'FREQ=DAILY;BYHOUR=1;BYMINUTE=0',
    enabled         => true,
    comments        => 'Rule 7: complaints without a response after 15 days become OVERDUE');
end;
/
