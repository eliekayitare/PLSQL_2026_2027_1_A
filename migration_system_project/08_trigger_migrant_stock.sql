-- 08: TRIGGERS on MIGRANT_STOCK  (run AFTER the data is loaded)
-- A trigger is code that Oracle runs by itself when something happens to a table.
--   T3  trg_stock_arrival_jump  AFTER insert: big jump compared with the earlier year -> row in ARRIVAL_ALERT
--   T4  trg_stock_audit         AFTER update/delete: every change is written to AUDIT_LOG
--   T5  trg_stock_security      BEFORE insert/update/delete: PKG_SECURITY checks the person
--
-- If a trigger shows errors, run:  SHOW ERRORS TRIGGER trg_stock_check_value   (use the trigger name)

-- =====================================================================
--   T1  trg_stock_check_value   BEFORE insert/update: migrants not negative, year in 1990-2024
-- T1: value and year check (our own message instead of a plain constraint error)
-- :NEW = the row that is being inserted or updated
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_stock_check_value
BEFORE INSERT OR UPDATE ON migrant_stock
FOR EACH ROW
BEGIN
    IF :NEW.migrants < 0 THEN
        RAISE_APPLICATION_ERROR(-20040, 'Rule: the number of migrants cannot be negative.');
    END IF;

    IF :NEW.year_value NOT BETWEEN 1990 AND 2024 THEN
        RAISE_APPLICATION_ERROR(-20041, 'Rule: the year must be between 1990 and 2024.');
    END IF;
END trg_stock_check_value;
/

-- =====================================================================
--   T2  trg_stock_same_country  BEFORE insert/update: origin and destination must be different
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_stock_same_country
BEFORE INSERT OR UPDATE ON migrant_stock
FOR EACH ROW
BEGIN
    IF :NEW.destination_id = :NEW.origin_id THEN
        RAISE_APPLICATION_ERROR(-20042, 'Rule: origin and destination must be different countries.');
    END IF;
END trg_stock_same_country;
/

-- =====================================================================
--   T3  trg_stock_arrival_jump  AFTER insert: big jump compared with the earlier year -> row in ARRIVAL_ALERT
-- A normal row trigger may NOT read the same table (error ORA-04091 "mutating table").
-- So we use a COMPOUND trigger: it has several parts in one trigger.
--   AFTER EACH ROW   : only remember the id of each new row
--   AFTER STATEMENT  : when the insert is finished, it is safe to read the table, so we compare
-- Alert rule: the new number is at least 100 % higher than the number of the same
--             country pair and sex in the nearest earlier year (and that earlier number is at least 1000).
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_stock_arrival_jump
FOR INSERT ON migrant_stock
COMPOUND TRIGGER

    c_limit_pct CONSTANT NUMBER := 100;     -- jump we call "big"
    c_min_old   CONSTANT NUMBER := 1000;    -- ignore very small numbers

    TYPE t_ids IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    v_ids t_ids;                            -- ids of the rows inserted by this statement

    AFTER EACH ROW IS
    BEGIN
        v_ids(v_ids.COUNT + 1) := :NEW.stock_id;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
    BEGIN
        FOR i IN 1 .. v_ids.COUNT LOOP
            -- find the nearest earlier year of the same pair (Both sexes only)
            FOR r IN (SELECT n.destination_id, n.origin_id,
                             p.year_value AS year_from, n.year_value AS year_to,
                             p.migrants   AS old_value, n.migrants   AS new_value
                        FROM migrant_stock n
                        JOIN sex_ref sx      ON sx.sex_id = n.sex_id AND sx.sex_name = 'Both sexes'
                        JOIN migrant_stock p ON p.destination_id = n.destination_id
                                            AND p.origin_id      = n.origin_id
                                            AND p.sex_id         = n.sex_id
                                            AND p.year_value     < n.year_value
                       WHERE n.stock_id = v_ids(i)
                       ORDER BY p.year_value DESC
                       FETCH FIRST 1 ROW ONLY)
            LOOP
                IF r.old_value >= c_min_old
                   AND (r.new_value - r.old_value) / r.old_value * 100 >= c_limit_pct THEN
                    INSERT INTO arrival_alert
                           (destination_id, origin_id, year_from, year_to,
                            old_value, new_value, increase_pct)
                    VALUES (r.destination_id, r.origin_id, r.year_from, r.year_to,
                            r.old_value, r.new_value,
                            ROUND((r.new_value - r.old_value) / r.old_value * 100, 2));
                END IF;
            END LOOP;
        END LOOP;
    END AFTER STATEMENT;

END trg_stock_arrival_jump;
/

-- =====================================================================
-- T4: audit trail (who changed or deleted what)
-- :OLD = the row as it was before the change
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_stock_audit
AFTER UPDATE OR DELETE ON migrant_stock
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10);
    v_old    VARCHAR2(500);
    v_new    VARCHAR2(500);
BEGIN
    v_old := 'dest=' || :OLD.destination_id || ', origin=' || :OLD.origin_id ||
             ', year=' || :OLD.year_value || ', sex=' || :OLD.sex_id ||
             ', migrants=' || :OLD.migrants;

    IF DELETING THEN
        v_action := 'DELETE';
        v_new    := NULL;
    ELSE
        v_action := 'UPDATE';
        v_new    := 'migrants=' || :NEW.migrants;
    END IF;

    INSERT INTO audit_log (table_name, action, record_id, old_value, new_value, changed_by)
    VALUES ('MIGRANT_STOCK', v_action, :OLD.stock_id, v_old, v_new,
            SUBSTR(SYS_CONTEXT('USERENV', 'SESSION_USER'), 1, 50));
END trg_stock_audit;
/

-- =====================================================================
-- T5: every action checks the person (statement-level: runs once per command)
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_stock_security
BEFORE INSERT OR UPDATE OR DELETE ON migrant_stock
BEGIN
    IF INSERTING THEN
        pkg_security.check_permission('INSERT');
    ELSIF UPDATING THEN
        pkg_security.check_permission('UPDATE');
    ELSIF DELETING THEN
        pkg_security.check_permission('DELETE');
    END IF;
END trg_stock_security;
/

-- =====================================================================
-- CHECK THAT THEY EXIST (all should say ENABLED)
-- =====================================================================
 SELECT trigger_name, status FROM user_triggers WHERE table_name = 'MIGRANT_STOCK';

-- =====================================================================
-- TESTS  (run one block at a time; use the Rwanda-style ids from your own data)
-- Test data: Burundi (108) <- Uganda (800), 2020 = 1,058 and 2024 = 1,188 migrants.
-- =====================================================================
-- T1 + T2 (each must give our error):
INSERT INTO migrant_stock (destination_id, origin_id, year_value, sex_id, migrants, data_type_code)
 VALUES (108, 800, 2024, (SELECT sex_id FROM sex_ref WHERE sex_name = 'Male'), -5, 'B R');
 INSERT INTO migrant_stock (destination_id, origin_id, year_value, sex_id, migrants, data_type_code)
VALUES (108, 108, 2024, (SELECT sex_id FROM sex_ref WHERE sex_name = 'Male'), 50, 'B R');
--====================================================================================
--====================================================================================
-- T4 + T3 (delete the 2024 row, then put it back with a huge number):
DELETE FROM migrant_stock
 WHERE destination_id = 108 AND origin_id = 800 AND year_value = 2024
 AND sex_id = (SELECT sex_id FROM sex_ref WHERE sex_name = 'Both sexes');
INSERT INTO migrant_stock (destination_id, origin_id, year_value, sex_id, migrants, data_type_code)
 VALUES (108, 800, 2024, (SELECT sex_id FROM sex_ref WHERE sex_name = 'Both sexes'), 5000, 'B R');
 COMMIT;
SELECT * FROM arrival_alert;
SELECT * FROM audit_log ORDER BY log_id DESC FETCH FIRST 5 ROWS ONLY;
--
-- PUT THE ORIGINAL VALUE BACK (1,188) afterwards:
 UPDATE migrant_stock SET migrants = 1188
 WHERE destination_id = 108 AND origin_id = 800 AND year_value = 2024
AND sex_id = (SELECT sex_id FROM sex_ref WHERE sex_name = 'Both sexes');
 COMMIT;