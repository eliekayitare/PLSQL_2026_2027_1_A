
SET SERVEROUTPUT ON;

-- 1. Create a view containing rejected OULAD records
CREATE OR REPLACE VIEW LOAD_REJECTS AS
SELECT
    REJECTION_REASON AS REASON,
    'studentAssessment.csv' AS SOURCE_FILE,
    ID_STUDENT AS RAW_STUDENT_ID,
    ID_ASSESSMENT AS RAW_ASSESSMENT_ID,
    SCORE AS RAW_SCORE
FROM STG_OULAD_STUDENT_ASSESSMENT
WHERE LOAD_STATUS = 'REJECTED';
/

-- 2. Create the package specification
CREATE OR REPLACE PACKAGE PKG_LOAD AS
    PROCEDURE RUN_LOAD(P_USER_ID IN NUMBER);
END PKG_LOAD;
/

-- 3. Create the package body
CREATE OR REPLACE PACKAGE BODY PKG_LOAD AS

    PROCEDURE RUN_LOAD(P_USER_ID IN NUMBER) IS
        V_TOTAL    NUMBER;
        V_LOADED   NUMBER;
        V_REJECTED NUMBER;
    BEGIN
        SELECT
            NVL(SUM(TOTAL_RECORDS), 0),
            NVL(SUM(LOADED_RECORDS), 0),
            NVL(SUM(REJECTED_RECORDS), 0)
        INTO V_TOTAL, V_LOADED, V_REJECTED
        FROM DATA_LOAD_REPORT;

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT RECORDS SYSTEM - LOAD REPORT');
        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE(
            'Load run started: ' ||
            TO_CHAR(SYSDATE, 'DD-MON-YYYY HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE('User ID: ' || P_USER_ID);
        DBMS_OUTPUT.PUT_LINE('Rows read from staging: ' || V_TOTAL);
        DBMS_OUTPUT.PUT_LINE('Rows accepted: ' || V_LOADED);
        DBMS_OUTPUT.PUT_LINE('Rows rejected: ' || V_REJECTED);
        DBMS_OUTPUT.PUT_LINE('Rejected by reason:');

        FOR R IN (
            SELECT REJECTION_REASON, COUNT(*) AS TOTAL
            FROM STG_OULAD_STUDENT_ASSESSMENT
            WHERE LOAD_STATUS = 'REJECTED'
            GROUP BY REJECTION_REASON
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                '  ' || R.REJECTION_REASON || ' : ' || R.TOTAL
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('Load report completed successfully.');
    END RUN_LOAD;

END PKG_LOAD;
/

-- 4. Display the load report
EXEC PKG_LOAD.RUN_LOAD(P_USER_ID => 1);

-- 5. Display sample rejected records
SELECT
    REASON,
    RAW_STUDENT_ID,
    RAW_ASSESSMENT_ID,
    RAW_SCORE
FROM LOAD_REJECTS
WHERE ROWNUM <= 3;
 
 script output:
 
View LOAD_REJECTS created.


Package PKG_LOAD compiled


Package Body PKG_LOAD compiled

====================================
STUDENT RECORDS SYSTEM - LOAD REPORT
====================================
Load run started: 06-DEC-2026 21:47:07
User ID: 1
Rows read from staging: 239326
Rows accepted: 239153
Rows rejected: 173
Rejected by reason:
  Missing score (?) : 173
====================================
Load report completed successfully.


PL/SQL procedure successfully completed.


REASON
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
RAW_STUDENT_ID                 RAW_ASSESSMENT_ID              RAW_SCORE                     
------------------------------ ------------------------------ ------------------------------
Missing score (?)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        
260355                         1754                           ?                             

Missing score (?)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        
721259                         1752                           ?                             

Missing score (?)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        
2606802                        1760                           ?                             


