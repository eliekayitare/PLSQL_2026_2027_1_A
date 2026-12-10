-- =====================================================
-- Script 14a: a read-only database user for the AI chatbox
-- RUN THIS AS SYSTEM (SYSTEM_ADMIN connection).
-- The chatbox will log in as AI_READER. This user can only connect and
-- read the v_ai_* views (script 14). It cannot see tables or change data.
-- =====================================================

CREATE USER ai_reader IDENTIFIED BY "AiReader_2026";
GRANT CREATE SESSION TO ai_reader;

SELECT username FROM all_users WHERE username = 'AI_READER';
