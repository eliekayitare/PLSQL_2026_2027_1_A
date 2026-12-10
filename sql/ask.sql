-- =============================================================================
-- ask.sql  -  "Ask your system" prompt (Option B front end for the AI)
-- In SQL Developer (connected as CCRS, Dbms Output on):
--   exec ccrs_app.login('alice')      -- once per session, any role
--   @ask.sql                          -- F5: a box asks "Ask the system:"
-- Run @ask.sql again for the next question. The answer comes only from the
-- V_AI_* views; questions outside the complaint data are refused.
-- =============================================================================
set serveroutput on size unlimited
set verify off feedback off define on
accept question char prompt 'Ask the system: '
exec ccrs_app.ask(q'[&question]')
undefine question
