-- Phase 7 Part B, step 1.  Run as SYSTEM_XEPDB1 (connected to XEPDB1), F5.
-- Creates the chatbot's database user. It can log in and NOTHING else yet.
CREATE USER ai_reader IDENTIFIED BY "AiReader#2026";
GRANT CREATE SESSION TO ai_reader;
SELECT username FROM dba_users WHERE username = 'AI_READER';
