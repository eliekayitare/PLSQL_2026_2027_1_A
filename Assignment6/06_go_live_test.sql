/* ============================================================================
   ASSIGNMENT 6 - GUARDING THE REGISTRAR DATA (TRIGGERS)
   Script  : 06_go_live_test.sql   (Phase 5.1 - Go-Live test)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   How it works:
     Only plain INSERT / UPDATE / DELETE statements are used (no registrar_pkg
     procedures), to prove the triggers hold even when the module is
     bypassed. Each test is an inner block; an expected error is checked by
     comparing SQLCODE with the trg_support_pkg constant. Everything runs in
     ONE transaction that ends with ROLLBACK (no DDL in this script).
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

VARIABLE v_audit_start NUMBER
VARIABLE v_students    NUMBER
VARIABLE v_enrollments NUMBER
VARIABLE v_max_115     NUMBER

DECLARE
  v_run_start   TIMESTAMP := SYSTIMESTAMP;
  v_new_student students.student_id%TYPE;
  v_g5_id       enrollments.enrollment_id%TYPE;
  v_graded      NUMBER;
  v_count       NUMBER;
  v_rows        NUMBER;
  s             students%ROWTYPE;
  e             enrollments%ROWTYPE;

  -- prints PASS when the error raised matches the expected constant
  PROCEDURE expect_error (p_test IN VARCHAR2, p_code IN PLS_INTEGER) IS
  BEGIN
    IF SQLCODE = p_code THEN
      DBMS_OUTPUT.PUT_LINE(p_test || ' PASS  ' || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
    ELSE
      DBMS_OUTPUT.PUT_LINE(p_test || ' FAIL  ' || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
    END IF;
  END expect_error;

  PROCEDURE result (p_test IN VARCHAR2, p_ok IN BOOLEAN, p_text IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_test || CASE WHEN p_ok THEN ' PASS  ' ELSE ' FAIL  ' END || p_text);
  END result;

  -- R5 grade-mismatch query from Phase 0, as a count
  FUNCTION grade_mismatches RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v
      FROM enrollments
     WHERE score IS NOT NULL
       AND NVL(grade, '-') != CASE
                                WHEN score >= 90 THEN 'A'
                                WHEN score >= 80 THEN 'B'
                                WHEN score >= 70 THEN 'C'
                                WHEN score >= 60 THEN 'D'
                                ELSE                  'F'
                              END;
    RETURN v;
  END grade_mismatches;
BEGIN
  -- Starting point, used for G17 / G18
  SELECT NVL(MAX(audit_id), 0) INTO :v_audit_start FROM enrollment_audit;
  SELECT COUNT(*) INTO :v_students    FROM students;
  SELECT COUNT(*) INTO :v_enrollments FROM enrollments;
  SELECT max_students INTO :v_max_115 FROM courses WHERE course_id = 115;
  trg_support_pkg.set_maintenance_mode(FALSE);

  DBMS_OUTPUT.PUT_LINE('=== GO-LIVE TEST ===');

  -- G1 -----------------------------------------------------------------
  BEGIN
    SELECT COUNT(*) INTO v_graded FROM enrollments WHERE score IS NOT NULL;
    DBMS_OUTPUT.PUT_LINE('G1  mismatches before: ' || grade_mismatches);
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    v_rows := SQL%ROWCOUNT;
    result('G1 ', v_rows = v_graded AND grade_mismatches = 0,
           v_rows || ' rows updated; grade mismatches now ' || grade_mismatches);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G1  FAIL  ' || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
  END;

  -- G2 -----------------------------------------------------------------
  BEGIN
    SELECT MAX(student_id) + 1 INTO v_new_student FROM students;
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_new_student, '  jane ', ' DOE', 'Jane.Doe@Email.com');
    SELECT * INTO s FROM students WHERE student_id = v_new_student;
    result('G2 ', s.first_name = 'Jane' AND s.last_name = 'Doe'
                  AND s.email = 'jane.doe@email.com' AND s.status = 'Active',
           'stored as ' || s.first_name || ' / ' || s.last_name || ' / '
           || s.email || ' / ' || s.status);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G2  FAIL  ' || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
  END;

  -- G3 -----------------------------------------------------------------
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_new_student + 1, 'Jane', 'Doe', 'jane.doe-at-email');
    DBMS_OUTPUT.PUT_LINE('G3  FAIL  insert was accepted');
  EXCEPTION WHEN OTHERS THEN expect_error('G3 ', trg_support_pkg.c_err_invalid_student);
  END;

  -- G4 -----------------------------------------------------------------
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    DBMS_OUTPUT.PUT_LINE('G4  FAIL  update was accepted');
  EXCEPTION WHEN OTHERS THEN expect_error('G4 ', trg_support_pkg.c_err_invalid_student);
  END;

  -- G5 -----------------------------------------------------------------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1010, 103);
    SELECT enrollment_id INTO v_g5_id                 -- found with SQL
      FROM enrollments WHERE student_id = 1010 AND course_id = 103;
    SELECT * INTO e FROM enrollments WHERE enrollment_id = v_g5_id;
    result('G5 ', e.enrollment_date = TRUNC(SYSDATE) AND e.status = 'Active',
           'enrollment ' || v_g5_id || ' inserted with date '
           || TO_CHAR(e.enrollment_date, 'YYYY-MM-DD') || ' and status ' || e.status);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G5  FAIL  ' || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
  END;

  -- G6 -----------------------------------------------------------------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1016, 110);
    DBMS_OUTPUT.PUT_LINE('G6  FAIL  insert was accepted');
  EXCEPTION WHEN OTHERS THEN expect_error('G6 ', trg_support_pkg.c_err_gpa_too_low);
  END;

  -- G7 -----------------------------------------------------------------
  BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    SELECT COUNT(*) INTO v_count FROM enrollments
     WHERE student_id = 1049 AND status = trg_support_pkg.c_enroll_dropped;
    result('G7 ', v_count = 1, v_count || ' enrollment(s) of 1049 now Dropped');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G7  FAIL  ' || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
  END;

  -- G8 -----------------------------------------------------------------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1049, 105);
    DBMS_OUTPUT.PUT_LINE('G8  FAIL  insert was accepted');
  EXCEPTION WHEN OTHERS THEN expect_error('G8 ', trg_support_pkg.c_err_student_not_active);
  END;

  -- G9 -----------------------------------------------------------------
  BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    v_rows := SQL%ROWCOUNT;
    SELECT COUNT(*) INTO v_count FROM enrollments
     WHERE course_id = 115 AND status = 'Active';
    result('G9 ', v_rows = 1, 'course 115 max_students = 3 allowed ('
           || v_count || ' Active enrollments)');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G9  FAIL  ' || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
  END;

  -- G10 ----------------------------------------------------------------
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1020, 115);
    DBMS_OUTPUT.PUT_LINE('G10 FAIL  insert was accepted');
  EXCEPTION WHEN OTHERS THEN expect_error('G10', trg_support_pkg.c_err_course_full);
  END;
  SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id = 1020 AND course_id = 115;
  DBMS_OUTPUT.PUT_LINE('    insert undone: 1020 has ' || v_count || ' enrollment(s) in course 115');

  -- G11 ----------------------------------------------------------------
  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('G11 FAIL  update was accepted');
  EXCEPTION WHEN OTHERS THEN expect_error('G11', trg_support_pkg.c_err_capacity_too_low);
  END;

  -- G12 ----------------------------------------------------------------
  BEGIN
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;
    SELECT * INTO e FROM enrollments WHERE enrollment_id = v_g5_id;
    result('G12', e.score = 87.5 AND e.grade = 'B',
           'enrollment ' || v_g5_id || ' stored as ' || e.score || ', grade ' || e.grade);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G12 FAIL  ' || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
  END;

  -- G13 ----------------------------------------------------------------
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('G13 FAIL  update was accepted');
  EXCEPTION WHEN OTHERS THEN expect_error('G13', trg_support_pkg.c_err_invalid_score);
  END;

  -- G14 ----------------------------------------------------------------
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('G14 FAIL  update was accepted');
  EXCEPTION WHEN OTHERS THEN expect_error('G14', trg_support_pkg.c_err_grade_change);
  END;

  -- G15 ----------------------------------------------------------------
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    DBMS_OUTPUT.PUT_LINE('G15 FAIL  delete was accepted');
  EXCEPTION WHEN OTHERS THEN expect_error('G15', trg_support_pkg.c_err_course_in_use);
  END;

  -- G16 ----------------------------------------------------------------
  trg_support_pkg.set_maintenance_mode(TRUE);
  BEGIN
    DELETE FROM enrollments WHERE enrollment_id = 75;
    DBMS_OUTPUT.PUT_LINE('G16 FAIL  delete was accepted');
  EXCEPTION WHEN OTHERS THEN expect_error('G16', trg_support_pkg.c_err_maintenance_mode);
  END;
  trg_support_pkg.set_maintenance_mode(FALSE);           -- always switched off again

  -- G17 ----------------------------------------------------------------
  DECLARE
    v_i NUMBER; v_u NUMBER; v_d NUMBER;
  BEGIN
    SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
           COUNT(CASE WHEN action = 'U' THEN 1 END),
           COUNT(CASE WHEN action = 'D' THEN 1 END)
      INTO v_i, v_u, v_d
      FROM enrollment_audit
     WHERE audit_id > :v_audit_start;
    result('G17', v_i = 1 AND v_u = v_graded + 2 AND v_d = 0,
           'audit rows this run: I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d);
  END;

  -- Audit report of this run
  DBMS_OUTPUT.PUT_LINE(CHR(10));
  report_pkg.audit_report(p_since => v_run_start);
END;
/

PROMPT === G17 ENROLLMENT_AUDIT rows by action for this run ===
SELECT action, COUNT(*) AS row_count
  FROM enrollment_audit
 WHERE audit_id > :v_audit_start
 GROUP BY action
 ORDER BY action;

-- --------------------------------------------------------------------
-- G18: undo everything and prove the data is back to its original state
-- --------------------------------------------------------------------
PROMPT === G18 ROLLBACK and verification ===
ROLLBACK;

SELECT (SELECT COUNT(*) FROM enrollments)                           AS enrollments,
       :v_enrollments                                               AS expected_enr,
       (SELECT COUNT(*) FROM students)                              AS students,
       :v_students                                                  AS expected_stu,
       (SELECT max_students FROM courses WHERE course_id = 115)     AS max_115,
       :v_max_115                                                   AS expected_max,
       (SELECT COUNT(*) FROM enrollment_audit
         WHERE audit_id > :v_audit_start)                           AS test_audit_rows
  FROM dual;

SELECT student_id, status FROM students WHERE student_id = 1049;
