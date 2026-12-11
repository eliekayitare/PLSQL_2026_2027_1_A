-- Creates the AI_READER user for the ask feature. Run as SYSTEM: the user can only log in, and 14_ai_views.sql then lets it SELECT from the v_ai_ views and nothing else.

SET VERIFY OFF
ACCEPT ai_pwd CHAR PROMPT 'Password for the AI_READER user: ' HIDE

CREATE USER ai_reader IDENTIFIED BY "&ai_pwd";

GRANT CREATE SESSION TO ai_reader;

SELECT grantee, privilege FROM dba_sys_privs WHERE grantee = 'AI_READER';
