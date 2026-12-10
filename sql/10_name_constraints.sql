-- =====================================================
-- Script 10: give every constraint a clear name
-- Run as BIKESHARE. Press F5.
-- Why: in the demo the instructor can ask "what is this constraint?".
-- A name like CK_TRIPS_DURATION_MIN is easy to explain, SYS_C008400 is not.
-- Names we use:  PK_ = primary key, FK_ = foreign key,
--                UQ_ = unique, CK_ = check
-- =====================================================

SET SERVEROUTPUT ON

DECLARE
    v_column  VARCHAR2(128);
    v_new     VARCHAR2(128);
    v_prefix  VARCHAR2(3);
BEGIN
    -- every constraint that still has a name made up by Oracle (SYS_C...)
    FOR c IN (SELECT constraint_name, constraint_type, table_name,
                     search_condition_vc AS cond
              FROM user_constraints
              WHERE constraint_name LIKE 'SYS\_C%' ESCAPE '\'
                AND constraint_type IN ('P', 'U', 'R', 'C')
              ORDER BY table_name, constraint_type, constraint_name) LOOP

        -- NOT NULL rules are also type C. We leave them alone.
        IF c.constraint_type = 'C' AND c.cond LIKE '%IS NOT NULL' THEN
            NULL;
        ELSE
            -- the column the constraint is about
            SELECT column_name
            INTO v_column
            FROM user_cons_columns
            WHERE constraint_name = c.constraint_name
            ORDER BY column_name
            FETCH FIRST 1 ROWS ONLY;

            IF c.constraint_type = 'P' THEN
                v_new := 'PK_' || c.table_name;
            ELSE
                IF c.constraint_type = 'U' THEN
                    v_prefix := 'UQ_';
                ELSIF c.constraint_type = 'R' THEN
                    v_prefix := 'FK_';
                ELSE
                    v_prefix := 'CK_';
                END IF;
                v_new := v_prefix || c.table_name || '_' || v_column;
            END IF;

            BEGIN
                EXECUTE IMMEDIATE 'ALTER TABLE ' || c.table_name ||
                                  ' RENAME CONSTRAINT ' || c.constraint_name ||
                                  ' TO ' || v_new;
                DBMS_OUTPUT.PUT_LINE(c.constraint_name || '  ->  ' || v_new);
            EXCEPTION
                WHEN OTHERS THEN
                    -- the name already exists (two checks on one column): add _2
                    EXECUTE IMMEDIATE 'ALTER TABLE ' || c.table_name ||
                                      ' RENAME CONSTRAINT ' || c.constraint_name ||
                                      ' TO ' || v_new || '_2';
                    DBMS_OUTPUT.PUT_LINE(c.constraint_name || '  ->  ' || v_new || '_2');
            END;
        END IF;
    END LOOP;
END;
/

-- CHECK: no constraint should be left with a SYS_C name (except NOT NULL)
SELECT constraint_name, constraint_type, table_name
FROM user_constraints
WHERE constraint_name LIKE 'SYS\_C%' ESCAPE '\'
  AND NOT (constraint_type = 'C' AND search_condition_vc LIKE '%IS NOT NULL');

-- THIS IS THE QUERY FOR DEMO STEP 4 ("prove the tables and constraints exist")
SELECT table_name,
       COUNT(CASE WHEN constraint_type = 'P' THEN 1 END) AS pk,
       COUNT(CASE WHEN constraint_type = 'R' THEN 1 END) AS fk,
       COUNT(CASE WHEN constraint_type = 'U' THEN 1 END) AS uq,
       COUNT(CASE WHEN constraint_type = 'C'
                   AND search_condition_vc NOT LIKE '%IS NOT NULL' THEN 1 END) AS chk
FROM user_constraints
GROUP BY table_name
ORDER BY table_name;

-- and one table in detail
SELECT constraint_name, constraint_type, search_condition_vc
FROM user_constraints
WHERE table_name = 'TRIPS'
ORDER BY constraint_type, constraint_name;
