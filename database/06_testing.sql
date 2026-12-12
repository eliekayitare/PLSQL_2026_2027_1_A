-- ============================================================
-- YOUTH EMPLOYMENT AND SKILLS GAP INTELLIGENCE SYSTEM
-- PROJECT TESTS AND VERIFICATION QUERIES
-- ============================================================

-- IMPORTANT NOTES:
-- This file includes INSERT/UPDATE test data and a deliberate invalid proficiency test (VALIDATE_PROFICIENCY(9)) that is expected to raise an application error. Use a test database or review the DML before rerunning to avoid duplicate demo rows. The rejected-record INSERT is explicitly labelled TEST in the source; it is a demonstration record, not evidence of an actual rejected O*NET source row.

-- Create and assign a demonstration application user and add one sample skill

INSERT INTO APP_USERS (
    username, email, password_hash, full_name
)
VALUES (
    'demo_user',
    'demo@example.com',
    'DEMO_HASH',
    'Demo User'
);

INSERT INTO USER_ROLES (user_id, role_id)
SELECT u.user_id, r.role_id
FROM APP_USERS u, APP_ROLES r
WHERE u.username = 'demo_user'
AND r.role_name = 'USER';

COMMIT;

INSERT INTO USER_SKILLS (user_id, skill_id, proficiency_level)
SELECT u.user_id, s.skill_id, 3
FROM APP_USERS u
CROSS JOIN SKILLS s
WHERE u.username = 'demo_user'
AND s.element_code = (
    SELECT MIN(element_code) FROM SKILLS
);

COMMIT;

SELECT
    (SELECT user_id FROM APP_USERS WHERE username = 'demo_user') AS user_id,
    (SELECT MIN(occupation_id) FROM OCCUPATIONS) AS occupation_id
FROM dual;

SET SERVEROUTPUT ON;

BEGIN
    SKILLS_GAP_PKG.CALCULATE_GAPS(1, 1);
END;
/

SELECT GET_AVERAGE_SKILL_GAP(1, 1) AS average_gap
FROM dual;
SET SERVEROUTPUT ON;

BEGIN
    VALIDATE_PROFICIENCY(9);
END;
/

-- Exercise an update and inspect the audit trail

UPDATE USER_SKILLS
SET proficiency_level = 4
WHERE user_id = 1;

COMMIT;

SELECT *
FROM AUDIT_LOGS
ORDER BY audit_id DESC;

-- Run the question-answering demonstration

SET SERVEROUTPUT ON;

BEGIN
    ASK_PROJECT_QUESTION('What are the TOP SKILLS?');
END;
/

-- Verify trigger status

SELECT
    trigger_name,
    table_name,
    triggering_event,
    status
FROM user_triggers
WHERE table_name IN (
    'APP_USERS',
    'USER_SKILLS',
    'OCCUPATIONS',
    'OCCUPATION_SKILLS'
)
ORDER BY table_name, trigger_name;

-- Inspect rejected-record structure and demonstration rejection row

SELECT
    COUNT(*) AS total_rejected_records
FROM REJECTED_RECORDS;
DESC REJECTED_RECORDS;

INSERT INTO REJECTED_RECORDS (
    BATCH_ID,
    STAGING_ID,
    REJECTION_REASON
)
SELECT
    batch_id,
    NULL,
    'TEST: Invalid occupation-skill record'
FROM IMPORT_BATCHES
WHERE batch_id = (
    SELECT MIN(batch_id) FROM IMPORT_BATCHES
);

COMMIT;

SELECT rejection_id, batch_id, rejection_reason, rejected_at
FROM REJECTED_RECORDS;

-- Verify compiled database objects

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN (
    'PROCEDURE', 'FUNCTION', 'PACKAGE',
    'PACKAGE BODY', 'TRIGGER', 'VIEW'
)
ORDER BY object_type, object_name;

-- Verify database role privileges

SELECT role, privilege, owner, table_name
FROM role_tab_privs
WHERE role IN (
    'C##APP_ADMIN',
    'C##APP_ANALYST',
    'C##APP_USER'
)
ORDER BY role, table_name, privilege;

SELECT grantee, privilege
FROM dba_sys_privs
WHERE grantee IN (
    'C##APP_ADMIN',
    'C##APP_ANALYST',
    'C##APP_USER'
)
ORDER BY grantee, privilege;

GRANT CREATE SESSION TO C##APP_ADMIN;
GRANT CREATE SESSION TO C##APP_ANALYST;
GRANT CREATE SESSION TO C##APP_USER;


SELECT grantee, privilege
FROM dba_sys_privs
WHERE grantee IN (
    'C##APP_ADMIN',
    'C##APP_ANALYST',
    'C##APP_USER'
)
ORDER BY grantee, privilege;
