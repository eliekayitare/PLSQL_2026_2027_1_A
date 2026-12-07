SET SERVEROUTPUT ON

DECLARE
    v_actor_id  user_accounts.user_id%TYPE;
    v_target_id user_accounts.user_id%TYPE;
    v_count     NUMBER;
BEGIN
    SAVEPOINT access_test_cleanup;

    -- Identify the two temporary accounts by name.
    SELECT user_id
    INTO v_actor_id
    FROM user_accounts
    WHERE username = 'separate_analyst_test'
    FOR UPDATE;

    SELECT user_id
    INTO v_target_id
    FROM user_accounts
    WHERE username = 'separate_admin_test_target'
    FOR UPDATE;

    -- Stop if either test account is referenced by an alert.
    SELECT COUNT(*)
    INTO v_count
    FROM alerts
    WHERE acknowledged_by_user_id IN (v_actor_id, v_target_id);

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20980,
            'Test account is referenced by an alert. Cleanup stopped.'
        );
    END IF;

    -- Stop if either test account is referenced by a prediction run.
    SELECT COUNT(*)
    INTO v_count
    FROM prediction_runs
    WHERE created_by_user_id IN (v_actor_id, v_target_id);

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20981,
            'Test account is referenced by a prediction run. Cleanup stopped.'
        );
    END IF;

    -- Stop if a test account assigned a role to an outside account.
    SELECT COUNT(*)
    INTO v_count
    FROM user_role_assignments
    WHERE assigned_by_user_id IN (v_actor_id, v_target_id)
      AND user_id NOT IN (v_actor_id, v_target_id);

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20982,
            'Test account is referenced by another user role. Cleanup stopped.'
        );
    END IF;

    -- Stop if either test actor has audit entries for outside records.
    SELECT COUNT(*)
    INTO v_count
    FROM audit_log a
    WHERE a.user_id IN (v_actor_id, v_target_id)
      AND NOT (
          (
              a.table_name = 'USER_ACCOUNTS'
              AND a.record_id IN (
                  TO_CHAR(v_actor_id),
                  TO_CHAR(v_target_id)
              )
          )
          OR
          (
              a.table_name = 'USER_ROLE_ASSIGNMENTS'
              AND (
                  a.record_id LIKE TO_CHAR(v_actor_id) || ':%'
                  OR a.record_id LIKE TO_CHAR(v_target_id) || ':%'
              )
          )
      );

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20983,
            'Test actor has audit entries for other records. Cleanup stopped.'
        );
    END IF;

    -- Remove only audit entries associated with the test accounts.
    DELETE FROM audit_log a
    WHERE a.user_id IN (v_actor_id, v_target_id)
       OR (
           a.table_name = 'USER_ACCOUNTS'
           AND a.record_id IN (
               TO_CHAR(v_actor_id),
               TO_CHAR(v_target_id)
           )
       )
       OR (
           a.table_name = 'USER_ROLE_ASSIGNMENTS'
           AND (
               a.record_id LIKE TO_CHAR(v_actor_id) || ':%'
               OR a.record_id LIKE TO_CHAR(v_target_id) || ':%'
           )
       );

    DBMS_OUTPUT.PUT_LINE('Test audit entries removed: ' || SQL%ROWCOUNT);

    DELETE FROM taxi_login_map
    WHERE user_id IN (v_actor_id, v_target_id);

    DBMS_OUTPUT.PUT_LINE('Test login mappings removed: ' || SQL%ROWCOUNT);

    DELETE FROM user_role_assignments
    WHERE user_id IN (v_actor_id, v_target_id);

    DBMS_OUTPUT.PUT_LINE('Test role assignments removed: ' || SQL%ROWCOUNT);

    DELETE FROM user_accounts
    WHERE user_id IN (v_actor_id, v_target_id);

    DBMS_OUTPUT.PUT_LINE('Test application accounts removed: ' || SQL%ROWCOUNT);

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('PASS - Temporary application test data cleaned up.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO access_test_cleanup;
        RAISE;
END;
/