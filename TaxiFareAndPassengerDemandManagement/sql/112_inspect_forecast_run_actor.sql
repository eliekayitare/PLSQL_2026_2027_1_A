SET LINESIZE 180
SET PAGESIZE 100

COLUMN username FORMAT A30
COLUMN account_status FORMAT A15
COLUMN active_roles FORMAT A40
COLUMN oracle_username FORMAT A25

PROMPT 1. APPLICATION ACCOUNTS AND ACTIVE ROLES

SELECT
    u.user_id,
    u.username,
    u.account_status,
    NVL(
        LISTAGG(
            CASE
                WHEN a.assignment_status = 'ACTIVE'
                 AND r.is_active = 'Y'
                THEN r.role_name
            END,
            ', '
        ) WITHIN GROUP (ORDER BY r.role_name),
        '(none)'
    ) AS active_roles
FROM user_accounts u
LEFT JOIN user_role_assignments a ON a.user_id = u.user_id
LEFT JOIN roles r ON r.role_id = a.role_id
GROUP BY u.user_id, u.username, u.account_status
ORDER BY u.user_id;

PROMPT 2. EXISTING ORACLE LOGIN MAPPINGS

SELECT
    m.oracle_user_id,
    o.username AS oracle_username,
    m.user_id,
    u.username AS application_username
FROM taxi_login_map m
LEFT JOIN all_users o ON o.user_id = m.oracle_user_id
JOIN user_accounts u ON u.user_id = m.user_id
ORDER BY m.oracle_user_id;

PROMPT 3. CURRENT ORACLE SESSION

SELECT
    SYS_CONTEXT('USERENV', 'SESSION_USER') AS session_user,
    SYS_CONTEXT('USERENV', 'SESSION_USERID') AS session_user_id
FROM dual;