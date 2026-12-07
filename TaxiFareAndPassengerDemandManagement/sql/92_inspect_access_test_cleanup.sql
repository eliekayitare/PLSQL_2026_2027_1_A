SET LINESIZE 160
SET PAGESIZE 100

COLUMN username FORMAT A30
COLUMN account_status FORMAT A15
COLUMN table_name FORMAT A30
COLUMN constraint_name FORMAT A35
COLUMN delete_rule FORMAT A15
COLUMN action_type FORMAT A30

PROMPT 1. TEMPORARY APPLICATION ACCOUNTS

SELECT user_id, username, account_status
FROM user_accounts
WHERE username IN (
    'separate_analyst_test',
    'separate_admin_test_target'
)
ORDER BY user_id;

PROMPT 2. TEMPORARY LOGIN MAPPING

SELECT oracle_user_id, user_id
FROM taxi_login_map
WHERE user_id IN (
    SELECT user_id
    FROM user_accounts
    WHERE username IN (
        'separate_analyst_test',
        'separate_admin_test_target'
    )
);

PROMPT 3. TABLES REFERENCING USER_ACCOUNTS

SELECT child.table_name, child.constraint_name, child.delete_rule
FROM user_constraints child
JOIN user_constraints parent
  ON parent.constraint_name = child.r_constraint_name
WHERE child.constraint_type = 'R'
  AND parent.table_name = 'USER_ACCOUNTS'
ORDER BY child.table_name, child.constraint_name;

PROMPT 4. AUDIT ENTRIES ASSOCIATED WITH THE TEST ACCOUNTS

SELECT a.table_name, a.action_type, COUNT(*) AS entry_count
FROM audit_log a
WHERE a.user_id IN (
    SELECT user_id
    FROM user_accounts
    WHERE username IN (
        'separate_analyst_test',
        'separate_admin_test_target'
    )
)
OR EXISTS (
    SELECT 1
    FROM user_accounts u
    WHERE u.username IN (
        'separate_analyst_test',
        'separate_admin_test_target'
    )
    AND (
        (a.table_name = 'USER_ACCOUNTS'
         AND a.record_id = TO_CHAR(u.user_id))
        OR
        (a.table_name = 'USER_ROLE_ASSIGNMENTS'
         AND a.record_id LIKE TO_CHAR(u.user_id) || ':%')
    )
)
GROUP BY a.table_name, a.action_type
ORDER BY a.table_name, a.action_type;