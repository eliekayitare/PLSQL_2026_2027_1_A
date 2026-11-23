-- 15_create_chatbot_user.sql
-- Step 8.1 (part 1): the Oracle user the website and chatbot connect as.
-- Run in the SYSTEM connection (system_xepdb1) with F5 (Run Script).
--
-- CHATBOT_APP gets only CREATE SESSION here. It owns nothing and gets no table access.
-- Script 16 (run as FINAL_PROJECT) then gives it exactly two kinds of rights:
--   SELECT on the views      -> the chatbot can only READ through views
--   EXECUTE on ACTIONS_PKG   -> the website can only CHANGE data through the PL/SQL rules

CREATE USER chatbot_app IDENTIFIED BY AUCA2025;

GRANT CREATE SESSION TO chatbot_app;

-- Check: the user exists and has only CREATE SESSION
SELECT username, account_status, default_tablespace
FROM   dba_users
WHERE  username = 'CHATBOT_APP';

SELECT grantee, privilege
FROM   dba_sys_privs
WHERE  grantee = 'CHATBOT_APP';
