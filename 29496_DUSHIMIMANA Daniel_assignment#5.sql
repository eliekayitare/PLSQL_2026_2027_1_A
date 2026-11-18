



--============================================================================

--NAMES: DUSHIMIMANA DANIEL
--ID: 29496
--EMAIL: danieldushimimana96@gmail.com
--COURSE: Database development with PL/SQL
--COURSE CODE: INSY 8311
--GROUP: A
--DATE: 12th November 2026

--  ASSIGNMENT #5

--==========================================================================

--PHASE 0 
--Q1) Log table


SET SERVEROUTPUT ON;
DECLARE
  v_cnt NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_cnt FROM user_tables WHERE table_name = 'REGISTRAR_LOG';
  IF v_cnt = 0 THEN
    EXECUTE IMMEDIATE '
      CREATE TABLE registrar_log (
        log_id     NUMBER PRIMARY KEY,
        action     VARCHAR2(30) NOT NULL
                   CONSTRAINT chk_reglog_action CHECK (action IN
                   (''ENROLL'',''ENROLL_REJECTED'',''SCORE'',''SCORE_REJECTED'',''GPA_UPDATE'')),
        student_id NUMBER,
        course_id  NUMBER,
        details    VARCHAR2(400),
        logged_by  VARCHAR2(30) DEFAULT USER,
        logged_at  DATE DEFAULT SYSDATE)';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept.');
  END IF;

  SELECT COUNT(*) INTO v_cnt FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';
  IF v_cnt = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept.');
  END IF;
END;
/

--Q2.SQL BASELINE
--Tuition baseline

SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.enrollment_id)             AS active_enrollments,
       NVL(SUM(c.credits), 0)             AS total_credits,
       NVL(SUM(c.credits), 0) * 150000    AS tuition
FROM   students s
LEFT JOIN enrollments e ON e.student_id = s.student_id AND e.status = 'Active'
LEFT JOIN courses c     ON c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1010
GROUP  BY s.student_id, s.first_name, s.last_name
ORDER  BY s.student_id;


--Grade distribution: 

SELECT c.course_code,
       SUM(CASE WHEN e.score >= 90 THEN 1 ELSE 0 END)                  AS a_count,
       SUM(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 ELSE 0 END) AS b_count,
       SUM(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 ELSE 0 END) AS c_count,
       SUM(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 ELSE 0 END) AS d_count,
       SUM(CASE WHEN e.score <  60 THEN 1 ELSE 0 END)                  AS f_count,
       SUM(CASE WHEN e.enrollment_id IS NOT NULL AND e.score IS NULL
                THEN 1 ELSE 0 END)                                     AS ungraded
FROM   courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id AND e.status = 'Active'
WHERE  c.department = 'Computer Science'
GROUP  BY c.course_code
ORDER  BY c.course_code;

--Current objects: 
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION','PROCEDURE')
ORDER  BY object_type, object_name;


--PHASE 1


CREATE OR REPLACE PACKAGE reg_constants_pkg IS
  c_grade_a_min        CONSTANT NUMBER := 90;
  c_grade_b_min        CONSTANT NUMBER := 80;
  c_grade_c_min        CONSTANT NUMBER := 70;
  c_grade_d_min        CONSTANT NUMBER := 60;
  c_pass_mark          CONSTANT NUMBER := 60;
  c_score_min          CONSTANT NUMBER := 0;
  c_score_max          CONSTANT NUMBER := 100;
  c_round_step         CONSTANT NUMBER := 0.5;
  c_gpa_divisor        CONSTANT NUMBER := 25;
  c_gpa_max            CONSTANT NUMBER := 4;
  c_min_gpa_500        CONSTANT NUMBER := 3.0;
  c_advanced_level     CONSTANT NUMBER := 500;
  c_tuition_per_credit CONSTANT NUMBER := 150000;
  c_student_active     CONSTANT VARCHAR2(20) := 'Active';
  c_enrollment_active  CONSTANT VARCHAR2(20) := 'Active';
  c_act_enroll         CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rej     CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score          CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rej      CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update     CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/


--PHASE 2

CREATE OR REPLACE PACKAGE reg_util_pkg IS
  FUNCTION letter_grade (p_score NUMBER) RETURN VARCHAR2;
  FUNCTION round_score  (p_score NUMBER) RETURN NUMBER;
  FUNCTION student_name (p_student_id NUMBER) RETURN VARCHAR2;
  FUNCTION student_name (p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2;
  FUNCTION seats_left   (p_course_id NUMBER) RETURN NUMBER;
  FUNCTION seats_left   (p_course_code VARCHAR2) RETURN NUMBER;
  FUNCTION format_rwf   (p_amount NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/


CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

  -- letter_grade: score -> letter; param p_score; rule R6
  FUNCTION letter_grade (p_score NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_score IS NULL THEN NULL
             WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
             WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
             WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
             WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
             ELSE 'F'
           END;
  END letter_grade;

  -- round_score: round to nearest step; param p_score; rule R5
  FUNCTION round_score (p_score NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
  END round_score;

  -- student_name v1: full name by id; param p_student_id
  FUNCTION student_name (p_student_id NUMBER) RETURN VARCHAR2 IS
    v_name VARCHAR2(200);
  BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
    FROM   students WHERE student_id = p_student_id;
    RETURN v_name;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
  END student_name;

  -- student_name v2: proper-case name from two parts
  FUNCTION student_name (p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
  END student_name;

  -- seats_left v1: max_students - Active enrollments; NULL if no course; rule R3
  FUNCTION seats_left (p_course_id NUMBER) RETURN NUMBER IS
    v_max NUMBER;
    v_cnt NUMBER;
  BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    SELECT COUNT(*) INTO v_cnt FROM enrollments
    WHERE  course_id = p_course_id
    AND    status = reg_constants_pkg.c_enrollment_active;
    RETURN v_max - v_cnt;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END seats_left;

  -- seats_left v2: same, by course code; calls version 1
  FUNCTION seats_left (p_course_code VARCHAR2) RETURN NUMBER IS
    v_id NUMBER;
  BEGIN
    SELECT course_id INTO v_id FROM courses WHERE course_code = p_course_code;
    RETURN seats_left(v_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END seats_left;

  -- format_rwf: amount as 'RWF 1,500,000'
  FUNCTION format_rwf (p_amount NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_amount IS NULL THEN RETURN NULL; END IF;
    RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,999,990');
  END format_rwf;

END reg_util_pkg;
/
SHOW ERRORS


-- ===== PROOF QUERY: every function called on real rows =====
SELECT e.student_id,
       reg_util_pkg.student_name(e.student_id)                 AS name_v1,
       reg_util_pkg.student_name(s.first_name, s.last_name)    AS name_v2,
       e.score,
       reg_util_pkg.round_score(e.score)                       AS rounded,
       reg_util_pkg.letter_grade(e.score)                      AS grade,
       reg_util_pkg.seats_left(e.course_id)                    AS seats_v1,
       reg_util_pkg.seats_left(c.course_code)                  AS seats_v2,
       reg_util_pkg.format_rwf(1500000)                        AS fee_text
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses  c ON c.course_id  = e.course_id
 FETCH FIRST 10 ROWS ONLY;


--PHASE 3

--3.1The specification. 

CREATE OR REPLACE PACKAGE registrar_pkg IS
  PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                           p_course_id   IN  NUMBER,
                           p_message     OUT VARCHAR2);
  PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                           p_course_code IN  VARCHAR2,
                           p_message     OUT VARCHAR2);
  PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                         p_score         IN  NUMBER,
                         p_message       OUT VARCHAR2);
  PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                            p_old_gpa    OUT NUMBER,
                            p_new_gpa    OUT NUMBER);
  PROCEDURE print_session_summary;
  PROCEDURE reset_session;
END registrar_pkg;
/
SHOW ERRORS and to be used


--3.2 . Private routines.

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

  -- private session state
  g_enrolled        NUMBER := 0;
  g_rejected        NUMBER := 0;
  g_scores_saved    NUMBER := 0;
  g_scores_rejected NUMBER := 0;
  g_gpa_updates     NUMBER := 0;
  g_start           TIMESTAMP;
  g_semester        VARCHAR2(30);

  -- log_action (private): write one row to REGISTRAR_LOG (R8); no COMMIT (R9)
  PROCEDURE log_action(p_action VARCHAR2, p_student_id NUMBER,
                       p_course_id NUMBER, p_details VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400));
  END log_action;

  -- can_enroll (private): first failing rule or 'OK' (R1-R4)
  -- params: p_student_id, p_course_id
  FUNCTION can_enroll(p_student_id NUMBER, p_course_id NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_cnt    NUMBER;
    v_level  NUMBER;
  BEGIN
    BEGIN
      SELECT status, gpa INTO v_status, v_gpa
      FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;
    IF v_status <> reg_constants_pkg.c_student_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_cnt FROM enrollments
    WHERE  student_id = p_student_id AND course_id = p_course_id
    AND    status = reg_constants_pkg.c_enrollment_active;
    IF v_cnt > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;

    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN RETURN 'COURSE FULL'; END IF;

    v_level := FLOOR(TO_NUMBER(REGEXP_SUBSTR(v_code, '\d+')) / 100) * 100;
    IF v_level = reg_constants_pkg.c_advanced_level
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
      RETURN 'GPA TOO LOW';
    END IF;
    RETURN 'OK';
  END can_enroll;


--3.3 . Public procedures.

SELECT name, type, line, text
FROM user_source
WHERE name IN ('REGISTRAR_PKG', 'REG_UTIL_PKG', 'REG_CONSTANTS_PKG')
ORDER BY name, type, line;


--3.4 . Session state and initialization.

SET LONG 1000000
SET PAGESIZE 500
SET LINESIZE 200

SELECT type, line, text
FROM user_source
WHERE name IN ('REGISTRAR_PKG', 'REG_UTIL_PKG', 'REG_CONSTANTS_PKG')
ORDER BY name, type, line;

SELECT column_name, data_type
FROM user_tab_columns
WHERE table_name = 'COURSES'
ORDER BY column_id;


--PHASE 4

--4.1. Tuition functions.

 CREATE OR REPLACE PACKAGE report_pkg IS
  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;
END report_pkg;
/


SHOW ERRORS PACKAGE report_pkg

CREATE OR REPLACE PACKAGE BODY report_pkg IS

  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
      INTO v_credits
      FROM enrollments e
      JOIN courses c ON c.course_id = e.course_id
     WHERE e.student_id = p_student_id
       AND e.status = reg_constants_pkg.c_enrollment_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

END report_pkg;
/

SHOW ERRORS PACKAGE BODY report_pkg

SELECT student_id,
       report_pkg.tuition_for_student(student_id) AS tuition
  FROM (
        SELECT 1000 + LEVEL AS student_id
          FROM dual
        CONNECT BY LEVEL <= 10
       )
 ORDER BY student_id;



--4.2. student_transcript


SET SERVEROUTPUT ON SIZE UNLIMITED;

CREATE OR REPLACE PACKAGE report_pkg IS
  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript(p_student_id IN NUMBER);
END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg

CREATE OR REPLACE PACKAGE BODY report_pkg IS

  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;


  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
      INTO v_credits
      FROM enrollments e
      JOIN courses c ON c.course_id = e.course_id
     WHERE e.student_id = p_student_id
       AND e.status = reg_constants_pkg.c_enrollment_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;


  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE(
      'TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id)
    );

    FOR r IN (
      SELECT c.course_code, c.course_name, c.credits, e.score
        FROM enrollments e
        JOIN courses c ON c.course_id = e.course_id
       WHERE e.student_id = p_student_id
         AND e.status = reg_constants_pkg.c_enrollment_active
       ORDER BY c.course_code
    ) LOOP
      DBMS_OUTPUT.PUT_LINE(
        RPAD(r.course_code, 8) ||
        RPAD(r.course_name, 32) ||
        LPAD(TO_CHAR(r.credits), 3) || '  ' ||
        RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 12) ||
        NVL(reg_util_pkg.letter_grade(r.score), '-')
      );

      v_credits := v_credits + NVL(r.credits, 0);
    END LOOP;

    BEGIN
      SELECT gpa
        INTO v_gpa
        FROM students
       WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        v_gpa := NULL;
    END;

    DBMS_OUTPUT.PUT_LINE(
      'GPA          : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a')
    );
    DBMS_OUTPUT.PUT_LINE('Total credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
      'Tuition      : ' ||
      reg_util_pkg.format_rwf(tuition_for_credits(v_credits))
    );
  END student_transcript;

END report_pkg;
/

SHOW ERRORS PACKAGE BODY report_pkg

BEGIN
  report_pkg.student_transcript(1001);
END;
/


--4.3 . course_report(


SET SERVEROUTPUT ON SIZE UNLIMITED;

CREATE OR REPLACE PACKAGE report_pkg IS
  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript(p_student_id IN NUMBER);
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg

CREATE OR REPLACE PACKAGE BODY report_pkg IS

  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;


  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
      INTO v_credits
      FROM enrollments e
      JOIN courses c ON c.course_id = e.course_id
     WHERE e.student_id = p_student_id
       AND e.status = reg_constants_pkg.c_enrollment_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;


  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE(
      'TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id)
    );

    FOR r IN (
      SELECT c.course_code, c.course_name, c.credits, e.score
        FROM enrollments e
        JOIN courses c ON c.course_id = e.course_id
       WHERE e.student_id = p_student_id
         AND e.status = reg_constants_pkg.c_enrollment_active
       ORDER BY c.course_code
    ) LOOP
      DBMS_OUTPUT.PUT_LINE(
        RPAD(r.course_code, 8) ||
        RPAD(r.course_name, 32) ||
        LPAD(TO_CHAR(r.credits), 3) || '  ' ||
        RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 12) ||
        NVL(reg_util_pkg.letter_grade(r.score), '-')
      );

      v_credits := v_credits + NVL(r.credits, 0);
    END LOOP;

    BEGIN
      SELECT gpa
        INTO v_gpa
        FROM students
       WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        v_gpa := NULL;
    END;

    DBMS_OUTPUT.PUT_LINE(
      'GPA          : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a')
    );
    DBMS_OUTPUT.PUT_LINE('Total credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
      'Tuition      : ' ||
      reg_util_pkg.format_rwf(tuition_for_credits(v_credits))
    );
  END student_transcript;


  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name
        FROM courses
       WHERE p_department IS NULL
          OR department = p_department
       ORDER BY course_code;

    CURSOR c_enr(p_cid NUMBER) IS
      SELECT score
        FROM enrollments
       WHERE course_id = p_cid
         AND status = reg_constants_pkg.c_enrollment_active;

    v_course c_courses%ROWTYPE;
    v_enr    c_enr%ROWTYPE;
    v_a      PLS_INTEGER;
    v_b      PLS_INTEGER;
    v_c      PLS_INTEGER;
    v_d      PLS_INTEGER;
    v_f      PLS_INTEGER;
    v_u      PLS_INTEGER;
  BEGIN
    OPEN c_courses;

    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;

      v_a := 0;
      v_b := 0;
      v_c := 0;
      v_d := 0;
      v_f := 0;
      v_u := 0;

      OPEN c_enr(v_course.course_id);

      LOOP
        FETCH c_enr INTO v_enr;
        EXIT WHEN c_enr%NOTFOUND;

        CASE reg_util_pkg.letter_grade(v_enr.score)
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          WHEN 'F' THEN v_f := v_f + 1;
          ELSE v_u := v_u + 1;
        END CASE;
      END LOOP;

      CLOSE c_enr;

      DBMS_OUTPUT.PUT_LINE(
        RPAD(v_course.course_code, 8) ||
        RPAD(v_course.course_name, 30) ||
        'Seats left: ' || reg_util_pkg.seats_left(v_course.course_id) ||
        ' | A=' || v_a ||
        ' B=' || v_b ||
        ' C=' || v_c ||
        ' D=' || v_d ||
        ' F=' || v_f ||
        ' Ungraded=' || v_u
      );
    END LOOP;

    CLOSE c_courses;
  END course_report;

END report_pkg;
/

SHOW ERRORS PACKAGE BODY report_pkg

BEGIN
  report_pkg.course_report('Computer Science');
END;
/



--PHASE 5

--5.1 integration_test.sql. 


SET SERVEROUTPUT ON SIZE UNLIMITED
SET AUTOCOMMIT OFF
SET FEEDBACK ON
SET LINESIZE 200

VARIABLE b_enr_cnt NUMBER
VARIABLE b_log_cnt NUMBER
VARIABLE b_log_max NUMBER
VARIABLE v_p1_enr  NUMBER
VARIABLE v_gpa_old NUMBER
VARIABLE v_sc_old  NUMBER

PROMPT ===== BASELINE (before the transaction) =====
BEGIN
  SELECT COUNT(*) INTO :b_enr_cnt FROM enrollments;
  SELECT COUNT(*), NVL(MAX(log_id),0) INTO :b_log_cnt, :b_log_max FROM registrar_log;
  DBMS_OUTPUT.PUT_LINE('ENROLLMENTS rows = '||:b_enr_cnt||' | REGISTRAR_LOG rows = '||:b_log_cnt);
END;
/

-- ---------- Start of the single transaction ----------
SET TRANSACTION NAME 'phase5_integration_test';

PROMPT ===== PREPARE TEST CONDITIONS =====
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id  = 115;   -- ENG101 must be course 115
-- (NOT committed)

PROMPT ===== P1: valid enrollment -> Enrolled =====
BEGIN
  registrar_pkg.enroll_student(1010, 103 /*, other params */);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('P1 -> '||SQLERRM);
END;
/

PROMPT ===== P2: ALREADY ENROLLED =====
BEGIN
  registrar_pkg.enroll_student(1001, 'CS101' /*, ... */);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('P2 -> '||SQLERRM);
END;
/

PROMPT ===== P3: GPA TOO LOW =====
BEGIN
  registrar_pkg.enroll_student(1016, 'CS501' /*, ... */);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('P3 -> '||SQLERRM);
END;
/

PROMPT ===== P4: STUDENT NOT ACTIVE (1049 is Suspended) =====
BEGIN
  registrar_pkg.enroll_student(1049, 104 /*, ... */);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('P4 -> '||SQLERRM);
END;
/


--5.2 _package_management.sq

-- 1. The four packages with status
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
AND    object_type IN ('PACKAGE','PACKAGE BODY')
ORDER  BY object_name, object_type;

-- Source lines of each
SELECT name, type, COUNT(*) AS source_lines
FROM   user_source
WHERE  name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
AND    type IN ('PACKAGE','PACKAGE BODY')
GROUP  BY name, type
ORDER  BY name, type;

-- 2. Dependencies on reg_constants_pkg and reg_util_pkg
SELECT name, type, referenced_name
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG')
AND    referenced_type = 'PACKAGE'
ORDER  BY referenced_name, name, type;

-- 3. Recompile the body and confirm it is VALID
ALTER PACKAGE registrar_pkg COMPILE BODY;
SELECT object_name, object_type, status FROM user_objects
WHERE  object_name = 'REGISTRAR_PKG';

-- 4a. Old standalone routines and whether any package uses them
SELECT o.object_name, o.object_type, o.status,
       (SELECT COUNT(*) FROM user_dependencies d
        WHERE  d.referenced_name = o.object_name
        AND    d.type IN ('PACKAGE','PACKAGE BODY')) AS used_by_packages
FROM   user_objects o
WHERE  o.object_type IN ('FUNCTION','PROCEDURE')
ORDER  BY o.object_name;

-- 4b. Drop the standalone routines that no package uses
BEGIN
  FOR r IN (SELECT o.object_name, o.object_type
            FROM   user_objects o
            WHERE  o.object_type IN ('FUNCTION','PROCEDURE')
            AND    NOT EXISTS (SELECT 1 FROM user_dependencies d
                               WHERE  d.referenced_name = o.object_name
                               AND    d.type IN ('PACKAGE','PACKAGE BODY'))) LOOP
    EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
    DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
  END LOOP;
END;
/

-- 4c. Final listing
SELECT object_name, object_type, status
FROM   user_objects
ORDER  BY object_type, object_name;



--END OF REPORT




