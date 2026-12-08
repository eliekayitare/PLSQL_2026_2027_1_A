-- =============================================================================
-- 15_reject_test.sql   (run as CCRS, after the real load)
-- The real CFPB file has no rows that must be rejected (no missing product /
-- issue / company / response, no bad dates, no duplicate IDs: checked on all
-- 777,959 rows). To SHOW that bad rows are never lost, this pushes a small
-- TEST file of 10 deliberately broken rows (tests/bad_rows_test.csv, copied to
-- C:\ccrs_data) through exactly the same loader. Every row is rejected and kept
-- in LOAD_REJECTS with its reason; nothing reaches COMPLAINTS.
-- The last row reuses complaint ID 1, which is in the real sample -> DUPLICATE_ID.
-- =============================================================================
set serveroutput on size unlimited feedback off linesize 200
exec ccrs_app.login('admin')
alter table ext_complaints location ('bad_rows_test.csv');
exec ccrs_app.load_data(0)
exec ccrs_app.reject_report
alter table ext_complaints location ('Consumer_Complaints.csv');
