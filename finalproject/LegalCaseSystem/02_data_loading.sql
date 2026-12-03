-- ============================================================
-- File    : 02_data_loading.sql
-- Project : Legal Case Management and Analytics System
-- Part 2  : Data Loading - Staging and Cleaning Procedures
-- Student : Melissa | ID: 28478
-- ============================================================
-- Run AFTER 01_database_design.sql
-- Steps:
--   1. Sample data inserted into staging table (simulating CSV load)
--   2. pr_load_staging_data  - cleans and moves data to main tables
--   3. pr_load_report        - prints a summary of the load
-- ============================================================

SET SERVEROUTPUT ON


-- ============================================================
-- Step 1: Insert sample reference data (courts, users, judges)
-- In a real run these would already exist or be loaded first
-- ============================================================

-- Sample courts
INSERT INTO tbl_courts VALUES (seq_court_id.NEXTVAL,'Delhi District Court','District Court','Delhi','New Delhi','Active');
INSERT INTO tbl_courts VALUES (seq_court_id.NEXTVAL,'Mumbai High Court','High Court','Maharashtra','Mumbai','Active');
INSERT INTO tbl_courts VALUES (seq_court_id.NEXTVAL,'Chennai District Court','District Court','Tamil Nadu','Chennai','Active');
INSERT INTO tbl_courts VALUES (seq_court_id.NEXTVAL,'Kolkata Family Court','Family Court','West Bengal','Kolkata','Active');
INSERT INTO tbl_courts VALUES (seq_court_id.NEXTVAL,'Bangalore Commercial Court','Commercial Court','Karnataka','Bangalore','Active');

-- Sample users
INSERT INTO tbl_users VALUES (seq_user_id.NEXTVAL,'admin01','System Admin','admin@court.gov','Admin','Active',SYSDATE);
INSERT INTO tbl_users VALUES (seq_user_id.NEXTVAL,'clerk01','Ravi Kumar','ravi.kumar@court.gov','Clerk','Active',SYSDATE);
INSERT INTO tbl_users VALUES (seq_user_id.NEXTVAL,'judge01','Justice Sharma','j.sharma@court.gov','Judge','Active',SYSDATE);
INSERT INTO tbl_users VALUES (seq_user_id.NEXTVAL,'judge02','Justice Patel','j.patel@court.gov','Judge','Active',SYSDATE);
INSERT INTO tbl_users VALUES (seq_user_id.NEXTVAL,'judge03','Justice Nair','j.nair@court.gov','Judge','Active',SYSDATE);
INSERT INTO tbl_users VALUES (seq_user_id.NEXTVAL,'lawyer01','Advocate Mehta','a.mehta@legal.com','Lawyer','Active',SYSDATE);
INSERT INTO tbl_users VALUES (seq_user_id.NEXTVAL,'lawyer02','Advocate Singh','a.singh@legal.com','Lawyer','Active',SYSDATE);

-- Sample judges
INSERT INTO tbl_judges VALUES (seq_judge_id.NEXTVAL, 3, 1, 'Justice Sharma', 'Criminal',   'Active', DATE '2015-01-10');
INSERT INTO tbl_judges VALUES (seq_judge_id.NEXTVAL, 4, 2, 'Justice Patel',  'Civil',      'Active', DATE '2012-06-15');
INSERT INTO tbl_judges VALUES (seq_judge_id.NEXTVAL, 5, 3, 'Justice Nair',   'Family',     'Active', DATE '2018-03-20');

COMMIT;


-- ============================================================
-- Step 2: Insert raw sample data into staging table
-- This simulates loading from the Indian District Court CSV
-- ============================================================

DECLARE
    v_load_id NUMBER;
BEGIN
    -- Create a load log entry
    INSERT INTO tbl_data_load_log
        (load_id, load_date, source_file, total_rows, loaded_by)
    VALUES
        (seq_load_log_id.NEXTVAL, SYSDATE,
         'indian_district_courts_sample.csv', 20, USER)
    RETURNING load_id INTO v_load_id;

    -- Insert 20 raw staging rows (mix of good and bad data)
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS001','2010','2012','10/01/2010','15/03/2012','Delhi District Court','Delhi','Criminal','Indian Penal Code','302','Justice Sharma','Convicted',v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS002','2011','2015','22/03/2011','10/07/2015','Mumbai High Court','Maharashtra','Civil','Civil Procedure Code','9','Justice Patel','Dismissed',v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS003','2013',NULL, '05/06/2013',NULL,         'Chennai District Court','Tamil Nadu','Family','Hindu Marriage Act','13','Justice Nair',NULL,v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS004','2014','2016','18/09/2014','20/01/2016','Delhi District Court','Delhi','Criminal','Indian Penal Code','420','Justice Sharma','Acquitted',v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS005','2012','2014','30/11/2012','25/08/2014','Bangalore Commercial Court','Karnataka','Commercial','Companies Act','241','Justice Patel','Settled',v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS006','2015',NULL, '01/01/2015',NULL,         'Mumbai High Court','Maharashtra','Civil','Contract Act','73',NULL,NULL,v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS007','2010','2011','14/04/2010','30/06/2011','Kolkata Family Court','West Bengal','Family','Hindu Marriage Act','11','Justice Nair','Allowed',v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS008','2016',NULL, '07/07/2016',NULL,         'Delhi District Court','Delhi','Criminal','Indian Penal Code','376',NULL,NULL,v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS009','2013','2014','19/02/2013','10/10/2014','Chennai District Court','Tamil Nadu','Labour','Industrial Disputes Act','25','Justice Nair','Allowed',v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS010','2017',NULL, '23/08/2017',NULL,         'Bangalore Commercial Court','Karnataka','Commercial','Companies Act','397',NULL,NULL,v_load_id,'N');
    -- Bad rows for rejection testing
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS001','2010','2012','10/01/2010','15/03/2012','Delhi District Court','Delhi','Criminal','Indian Penal Code','302','Justice Sharma','Convicted',v_load_id,'N'); -- duplicate
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,NULL,   '2011','2013',NULL,         NULL,        'Mumbai High Court','Maharashtra','Civil',NULL,NULL,NULL,NULL,v_load_id,'N');   -- missing case_id
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS011','abcd',NULL, '99/99/9999', NULL,         'Unknown Court','???','InvalidType',NULL,NULL,NULL,NULL,v_load_id,'N');           -- invalid date
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS012','2015','2014','10/05/2015','01/01/2014','Delhi District Court','Delhi','Civil','Civil Procedure Code','9',NULL,'Dismissed',v_load_id,'N'); -- decision before filing
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS013','2014','2016','25/03/2014','18/09/2016','Chennai District Court','Tamil Nadu','Criminal','Indian Penal Code','307','Justice Nair','Convicted',v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS014','2016',NULL, '11/11/2016',NULL,         'Kolkata Family Court','West Bengal','Family','Hindu Marriage Act','13',NULL,NULL,v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS015','2011','2013','08/08/2011','22/04/2013','Mumbai High Court','Maharashtra','Civil','Contract Act','55','Justice Patel','Rejected',v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS016','2018',NULL, '03/03/2018',NULL,         'Bangalore Commercial Court','Karnataka','Commercial','Securities Act','15',NULL,NULL,v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS017','2012','2015','17/06/2012','30/11/2015','Delhi District Court','Delhi','Land','Land Acquisition Act','11','Justice Sharma','Allowed',v_load_id,'N');
    INSERT INTO tbl_staging_cases VALUES (seq_staging_id.NEXTVAL,'CS018','2019',NULL, '20/10/2019',NULL,         'Chennai District Court','Tamil Nadu','Criminal','Indian Penal Code','498','Justice Nair',NULL,v_load_id,'N');

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Staging data inserted. Load ID: ' || v_load_id);
END;
/


-- ============================================================
-- PROCEDURE: pr_load_staging_data
-- Purpose : Cleans staging rows and loads valid ones into
--           tbl_cases. Rejects invalid rows into tbl_rejection_log.
-- Params  : p_load_id      IN NUMBER
--           p_loaded_count OUT NUMBER
--           p_rejected_count OUT NUMBER
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_load_staging_data(
    p_load_id        IN  NUMBER,
    p_loaded_count   OUT NUMBER,
    p_rejected_count OUT NUMBER
) AS
    v_filing_date   DATE;
    v_decision_date DATE;
    v_court_id      NUMBER;
    v_judge_id      NUMBER;
    v_case_type     VARCHAR2(50);
    v_disposal      VARCHAR2(50);
    v_rejection     VARCHAR2(400);
    v_clerk_id      NUMBER;
BEGIN
    p_loaded_count   := 0;
    p_rejected_count := 0;

    -- Get a default clerk user for created_by
    SELECT MIN(user_id) INTO v_clerk_id
      FROM tbl_users WHERE role IN ('Clerk','Admin');

    -- Process each unprocessed staging row for this load
    FOR s IN (
        SELECT * FROM tbl_staging_cases
         WHERE load_id = p_load_id AND is_processed = 'N'
         ORDER BY staging_id
    ) LOOP
        v_rejection := NULL;

        -- R1: case_id must not be null
        IF s.raw_case_id IS NULL THEN
            v_rejection := 'Missing case ID';
        END IF;

        -- R1: Check for duplicate case number already in tbl_cases
        IF v_rejection IS NULL THEN
            DECLARE v_dup NUMBER; BEGIN
                SELECT COUNT(*) INTO v_dup FROM tbl_cases
                 WHERE case_number = s.raw_case_id;
                IF v_dup > 0 THEN v_rejection := 'Duplicate case number: ' || s.raw_case_id; END IF;
            END;
        END IF;

        -- R1: Check for duplicate within staging (same load)
        IF v_rejection IS NULL THEN
            DECLARE v_dup2 NUMBER; BEGIN
                SELECT COUNT(*) INTO v_dup2 FROM tbl_staging_cases
                 WHERE raw_case_id = s.raw_case_id
                   AND load_id     = p_load_id
                   AND staging_id  < s.staging_id
                   AND is_processed = 'N';
                IF v_dup2 > 0 THEN v_rejection := 'Duplicate in staging: ' || s.raw_case_id; END IF;
            END;
        END IF;

        -- Parse filing date
        IF v_rejection IS NULL THEN
            BEGIN
                v_filing_date := TO_DATE(s.raw_filing_date, 'DD/MM/YYYY');
            EXCEPTION WHEN OTHERS THEN
                v_rejection := 'Invalid filing date: ' || s.raw_filing_date;
            END;
        END IF;

        -- R2: Filing date must not be in future
        IF v_rejection IS NULL AND v_filing_date > SYSDATE THEN
            v_rejection := 'Filing date in future: ' || s.raw_filing_date;
        END IF;

        -- Parse decision date if present
        IF v_rejection IS NULL AND s.raw_decision_date IS NOT NULL THEN
            BEGIN
                v_decision_date := TO_DATE(s.raw_decision_date, 'DD/MM/YYYY');
                -- R3: Decision must not be before filing
                IF v_decision_date < v_filing_date THEN
                    v_rejection := 'Decision date before filing date';
                END IF;
            EXCEPTION WHEN OTHERS THEN
                v_decision_date := NULL; -- skip bad decision date, don't reject
            END;
        ELSE
            v_decision_date := NULL;
        END IF;

        -- Normalise case type
        v_case_type := CASE
            WHEN UPPER(s.raw_case_type) LIKE '%CRIMINAL%'   THEN 'Criminal'
            WHEN UPPER(s.raw_case_type) LIKE '%CIVIL%'      THEN 'Civil'
            WHEN UPPER(s.raw_case_type) LIKE '%FAMILY%'     THEN 'Family'
            WHEN UPPER(s.raw_case_type) LIKE '%COMMERCIAL%' THEN 'Commercial'
            WHEN UPPER(s.raw_case_type) LIKE '%LABOUR%'     THEN 'Labour'
            WHEN UPPER(s.raw_case_type) LIKE '%LAND%'       THEN 'Land'
            ELSE NULL
        END;

        IF v_rejection IS NULL AND v_case_type IS NULL THEN
            v_rejection := 'Unknown case type: ' || s.raw_case_type;
        END IF;

        -- Match court name to tbl_courts
        IF v_rejection IS NULL THEN
            BEGIN
                SELECT court_id INTO v_court_id FROM tbl_courts
                 WHERE UPPER(court_name) = UPPER(TRIM(s.raw_court_name))
                   AND status = 'Active';
            EXCEPTION WHEN NO_DATA_FOUND THEN
                -- Try partial match
                BEGIN
                    SELECT court_id INTO v_court_id FROM tbl_courts
                     WHERE UPPER(court_name) LIKE '%' || UPPER(TRIM(SUBSTR(s.raw_court_name,1,10))) || '%'
                       AND status = 'Active'
                       AND ROWNUM = 1;
                EXCEPTION WHEN NO_DATA_FOUND THEN
                    v_court_id := 1; -- default to first court
                END;
            END;
        END IF;

        -- Match judge name
        v_judge_id := NULL;
        IF v_rejection IS NULL AND s.raw_judge_name IS NOT NULL THEN
            BEGIN
                SELECT judge_id INTO v_judge_id FROM tbl_judges
                 WHERE UPPER(full_name) LIKE '%' || UPPER(TRIM(s.raw_judge_name)) || '%'
                   AND status = 'Active'
                   AND ROWNUM = 1;
            EXCEPTION WHEN NO_DATA_FOUND THEN
                v_judge_id := NULL; -- allowed, case can be unassigned
            END;
        END IF;

        -- Normalise disposal type
        v_disposal := CASE
            WHEN s.raw_disposal_type IS NULL        THEN NULL
            WHEN UPPER(s.raw_disposal_type) LIKE '%CONVICT%' THEN 'Convicted'
            WHEN UPPER(s.raw_disposal_type) LIKE '%ACQUIT%'  THEN 'Acquitted'
            WHEN UPPER(s.raw_disposal_type) LIKE '%DISMISS%' THEN 'Dismissed'
            WHEN UPPER(s.raw_disposal_type) LIKE '%SETTLE%'  THEN 'Settled'
            WHEN UPPER(s.raw_disposal_type) LIKE '%ALLOW%'   THEN 'Allowed'
            WHEN UPPER(s.raw_disposal_type) LIKE '%REJECT%'  THEN 'Rejected'
            ELSE NULL
        END;

        -- ── INSERT or REJECT ──────────────────────────────
        IF v_rejection IS NOT NULL THEN
            -- Bad row: log to rejection table
            INSERT INTO tbl_rejection_log
                (rejection_id, load_id, raw_case_id, raw_data, rejection_reason)
            VALUES
                (seq_rejection_id.NEXTVAL, p_load_id, s.raw_case_id,
                 SUBSTR(s.raw_case_id||'|'||s.raw_case_type||'|'||s.raw_filing_date, 1, 1000),
                 v_rejection);
            p_rejected_count := p_rejected_count + 1;
        ELSE
            -- Good row: insert into tbl_cases
            INSERT INTO tbl_cases (
                case_id, case_number, case_type, filing_date,
                court_id, judge_id, status, priority,
                act_name, section_number, decision_date,
                disposal_type, created_by, created_at
            ) VALUES (
                seq_case_id.NEXTVAL, s.raw_case_id, v_case_type, v_filing_date,
                v_court_id, v_judge_id,
                CASE WHEN v_decision_date IS NOT NULL THEN 'Disposed' ELSE 'Filed' END,
                'Normal',
                SUBSTR(s.raw_act, 1, 200), s.raw_section, v_decision_date,
                v_disposal, v_clerk_id, SYSDATE
            );
            p_loaded_count := p_loaded_count + 1;
        END IF;

        -- Mark staging row as processed
        UPDATE tbl_staging_cases SET is_processed = 'Y'
         WHERE staging_id = s.staging_id;

    END LOOP;

    -- Update load log with final counts
    UPDATE tbl_data_load_log
       SET loaded_rows   = p_loaded_count,
           rejected_rows = p_rejected_count,
           total_rows    = p_loaded_count + p_rejected_count
     WHERE load_id = p_load_id;

    COMMIT;
END;
/


-- ============================================================
-- PROCEDURE: pr_load_report
-- Purpose : Prints a summary of a data loading run
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_load_report(p_load_id IN NUMBER) AS
    v_log tbl_data_load_log%ROWTYPE;
BEGIN
    SELECT * INTO v_log FROM tbl_data_load_log WHERE load_id = p_load_id;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  DATA LOAD REPORT');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Load ID     : ' || v_log.load_id);
    DBMS_OUTPUT.PUT_LINE('Date        : ' || TO_CHAR(v_log.load_date, 'DD-MON-YYYY HH24:MI'));
    DBMS_OUTPUT.PUT_LINE('Source      : ' || v_log.source_file);
    DBMS_OUTPUT.PUT_LINE('Total Rows  : ' || v_log.total_rows);
    DBMS_OUTPUT.PUT_LINE('Loaded      : ' || v_log.loaded_rows);
    DBMS_OUTPUT.PUT_LINE('Rejected    : ' || v_log.rejected_rows);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');

    DBMS_OUTPUT.PUT_LINE('Rejected rows detail:');
    FOR r IN (SELECT rejection_id, raw_case_id, rejection_reason
                FROM tbl_rejection_log WHERE load_id = p_load_id
               ORDER BY rejection_id) LOOP
        DBMS_OUTPUT.PUT_LINE('  [' || r.rejection_id || '] '
            || NVL(r.raw_case_id,'NULL') || ' - ' || r.rejection_reason);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- ============================================================
-- Run the data load
-- ============================================================
DECLARE
    v_loaded   NUMBER;
    v_rejected NUMBER;
BEGIN
    pr_load_staging_data(1, v_loaded, v_rejected);
    DBMS_OUTPUT.PUT_LINE('Load complete. Loaded: ' || v_loaded || ', Rejected: ' || v_rejected);
END;
/

-- Print the load report
EXEC pr_load_report(1);

-- Confirm rows in tbl_cases
PROMPT === Cases loaded ===
SELECT case_id, case_number, case_type, filing_date, status
  FROM tbl_cases ORDER BY case_id;
