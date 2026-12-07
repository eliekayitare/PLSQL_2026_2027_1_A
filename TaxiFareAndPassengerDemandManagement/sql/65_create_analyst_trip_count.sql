-- Link an Oracle login to its taxi application account.
CREATE TABLE taxi_login_map (
    oracle_user_id NUMBER     CONSTRAINT pk_taxi_login_map PRIMARY KEY,
    user_id        NUMBER(10) NOT NULL,
    CONSTRAINT fk_taxi_login_map_user
        FOREIGN KEY (user_id) REFERENCES user_accounts (user_id)
);

-- Return the accepted-trip count after checking the caller's role.
CREATE OR REPLACE FUNCTION fn_analyst_total_trips
    RETURN NUMBER
    AUTHID DEFINER
IS
    v_user_id user_accounts.user_id%TYPE;
BEGIN
    BEGIN
        SELECT user_id
        INTO v_user_id
        FROM taxi_login_map
        WHERE oracle_user_id =
              TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20074,
                'Access denied. This Oracle login has no linked taxi account.'
            );
    END;

    pkg_user_security.require_role(v_user_id, 'ANALYST');

    RETURN pkg_taxi_analytics.get_total_trips();
END fn_analyst_total_trips;
/

SHOW ERRORS FUNCTION fn_analyst_total_trips