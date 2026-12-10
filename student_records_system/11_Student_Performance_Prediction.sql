
SELECT COUNT(*) AS COMPLETE_STUDENT_RECORDS
FROM (
    SELECT
        r.STUDENT_ID,
        co.OFFERING_ID
    FROM EXAM_RESULTS r
    JOIN EXAMS e
        ON r.EXAM_ID = e.EXAM_ID
    JOIN COURSE_OFFERINGS co
        ON e.OFFERING_ID = co.OFFERING_ID
    WHERE r.REVIEW_STATUS = 'APPROVED'
    GROUP BY r.STUDENT_ID, co.OFFERING_ID
    HAVING COUNT(DISTINCT UPPER(e.EXAM_TYPE)) = 3
       AND COUNT(DISTINCT CASE
               WHEN UPPER(e.EXAM_TYPE) IN ('CMA', 'TMA', 'EXAM')
               THEN UPPER(e.EXAM_TYPE)
           END) = 3
);  

script output:


COMPLETE_STUDENT_RECORDS
------------------------
                    2214


SELECT
    COUNT(*) AS TOTAL_RECORDS,
    ROUND(AVG(CMA_MARK), 2) AS AVERAGE_CMA,
    ROUND(AVG(TMA_MARK), 2) AS AVERAGE_TMA,
    ROUND(AVG(EXAM_MARK), 2) AS AVERAGE_EXAM,
    ROUND(MIN(EXAM_MARK), 2) AS MINIMUM_EXAM_MARK,
    ROUND(MAX(EXAM_MARK), 2) AS MAXIMUM_EXAM_MARK
FROM (
    SELECT
        STUDENT_ID,
        OFFERING_ID,
        AVG(CASE WHEN UPPER(EXAM_TYPE) = 'CMA'
            THEN MARKS END) AS CMA_MARK,
        AVG(CASE WHEN UPPER(EXAM_TYPE) = 'TMA'
            THEN MARKS END) AS TMA_MARK,
        AVG(CASE WHEN UPPER(EXAM_TYPE) = 'EXAM'
            THEN MARKS END) AS EXAM_MARK
    FROM (
        SELECT
            r.STUDENT_ID,
            co.OFFERING_ID,
            e.EXAM_TYPE,
            r.MARKS
        FROM EXAM_RESULTS r
        JOIN EXAMS e ON r.EXAM_ID = e.EXAM_ID
        JOIN COURSE_OFFERINGS co ON e.OFFERING_ID = co.OFFERING_ID
        WHERE r.REVIEW_STATUS = 'APPROVED'
          AND UPPER(e.EXAM_TYPE) IN ('CMA', 'TMA', 'EXAM')
    )
    GROUP BY STUDENT_ID, OFFERING_ID
    HAVING COUNT(DISTINCT UPPER(EXAM_TYPE)) = 3
);
script output:


TOTAL_RECORDS AVERAGE_CMA AVERAGE_TMA AVERAGE_EXAM MINIMUM_EXAM_MARK MAXIMUM_EXAM_MARK
------------- ----------- ----------- ------------ ----------------- -----------------
         2214        76.6       76.37        65.15                 0               100

script output:
603 rows selected.


Prediction files saved successfully.
PS C:\Users\user\Downloads\plsql_2026_2027_1_A\Student_Records_System> Get-ChildItem 11_*.csv


    Directory: C:\Users\user\Downloads\plsql_2
    026_2027_1_A\Student_Records_System


Mode                 LastWriteTime      Length
-a----        12/10/2026   4:06 PM          98
-a----        12/10/2026   4:06 PM       12979


PS C:\Users\user\Downloads\plsql_2026_2027_1_A\Student_Records_System> Get-ChildItem 11_*.csv 
| Select-Object Name, Length

----                         ------
11_prediction_evaluation.csv     98


PS C:\Users\user\Downloads\plsql_2026_2027_1_A\Student_Records_System> 
PS C:\Users\user\Downloads\plsql_2026_2027_1_A\tion_evaluation.csv
MODEL_NAME,TEST_RECORDS,MAE
LINEAR REGRESSION,443,11.9571
RANDOM FOREST REGRESSION,443,12.3033
PS C:\Users\user\Downloads\plsql_2026_2027_1_A\Student_Records_System> Get-Content .\11_prediction_results.csv -TotalCount 6
STUDENT_ID,OFFERING_ID,ACTUAL_EXAM_MARK,PREDICTED_EXAM_MARK,ACADEMIC_STATUS
161249,8,72,62.11,ON_TRACK
160300,8,78,74.01,ON_TRACK
151011,11,38,53.54,ON_TRACK
162226,8,94,81.25,ON_TRACK
157553,8,32,17.43,NEEDS_SUPPORT
LINEAR REGRESSION COMPLETED

======================================
RANDOM FOREST REGRESSION RESULTS
======================================
Training records: 1771
Testing records: 443
Mean Absolute Error (MAE): 12.3