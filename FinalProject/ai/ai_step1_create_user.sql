-- STEP 1 of 2. Run as an admin user connected to XEPDB1 (SYSTEM, or your AUCA_PLSQL connection if it has CREATE USER).
-- Choose your own password below and DO NOT commit it to Git.
CREATE USER ai_reader IDENTIFIED BY "AUCA2025";
GRANT CREATE SESSION TO ai_reader;
-- ai_reader gets nothing else: no tables, no INSERT/UPDATE/DELETE, no procedures.
