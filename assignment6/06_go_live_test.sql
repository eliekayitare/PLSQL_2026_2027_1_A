-- ===========================================
-- SCRIPT : 06_go_live_test.sql (Assignment 6, Phase 5)
-- Purpose: Go-Live test G1 to G18 with plain SQL, in one transaction,
--          then audit_report, ROLLBACK and proof that the data is back
-- Author : Irakoze Nicole Promesse | ID: 29185
-- Note   : run the whole script at once with Run Script (F5)
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET VERIFY OFF

-- nothing may be pending when the test starts
ROLLBACK;

VARIABLE n_enr      NUMBER
VARIABLE n_stu      NUMBER
VARIABLE n_seats    NUMBER
VARIABLE n_mismatch NUMBER
VARIABLE n_audit    NUMBER

-- ===================== PART A: the state before the test =====================
PROMPT === Before the test ===
BEGIN
  SELECT COUNT(*) INTO :n_enr FROM enrollments;
  SELECT COUNT(*) INTO :n_stu FROM students;
  SELECT max_students INTO :n_seats FROM courses WHERE course_id = 115;
  SELECT COUNT(*) INTO :n_audit FROM enrollment_audit;
  SELECT COUNT(*) INTO :n_mismatch
  FROM   enrollments
  WHERE  score IS NOT NULL
  AND    NVL(grade, '-') <> CASE WHEN score >= 90 THEN 'A' WHEN score >= 80 THEN 'B'
                                 WHEN score >= 70 THEN 'C' WHEN score >= 60 THEN 'D' ELSE 'F' END;
  DBMS_OUTPUT.PUT_LINE('Enrollments: ' || :n_enr || ' | Students: ' || :n_stu
                       || ' | Course 115 seats: ' || :n_seats
                       || ' | Audit rows: ' || :n_audit
                       || ' | Wrong grades: ' || :n_mismatch);
END;
/

-- ===================== PART B: G1 to G17, one inner block per test =====================
PROMPT === Go-Live test ===
DECLARE
  v_g1_rows NUMBER;
  v_rows    NUMBER;
  v_before  NUMBER;
  v_after   NUMBER;
  v_enr_id  enrollments.enrollment_id%TYPE;
  v_code    NUMBER;
  v_msg     VARCHAR2(1000);

  -- prints PASS when the error that was raised is the expected one
  PROCEDURE expect_error (p_test IN VARCHAR2, p_code IN NUMBER,
                          p_msg IN VARCHAR2, p_expected IN PLS_INTEGER) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 5)
      || CASE WHEN p_code = p_expected THEN 'PASS' ELSE 'FAIL' END || ' - '
      || SUBSTR(p_msg, 1, INSTR(p_msg || CHR(10), CHR(10)) - 1));
  END expect_error;
BEGIN
  -- G1: every grade is recalculated
  BEGIN
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    v_g1_rows := SQL%ROWCOUNT;
    SELECT COUNT(*) INTO v_after
    FROM   enrollments
    WHERE  score IS NOT NULL
    AND    NVL(grade, '-') <> CASE WHEN score >= 90 THEN 'A' WHEN score >= 80 THEN 'B'
                                   WHEN score >= 70 THEN 'C' WHEN score >= 60 THEN 'D' ELSE 'F' END;
    DBMS_OUTPUT.PUT_LINE(RPAD('G1', 5) || CASE WHEN v_after = 0 THEN 'PASS' ELSE 'FAIL' END
      || ' - ' || v_g1_rows || ' rows updated, wrong grades left: ' || v_after);
  EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(RPAD('G1', 5) || 'FAIL - ' || SQLERRM);
  END;

  -- G2: untidy student data is cleaned
  DECLARE
    v_fn students.first_name%TYPE;
    v_ln students.last_name%TYPE;
    v_em students.email%TYPE;
    v_st students.status%TYPE;
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES ((SELECT MAX(student_id) + 1 FROM students), ' jane ', ' DOE', 'Jane.Doe@Email.com');
    SELECT first_name, last_name, email, status INTO v_fn, v_ln, v_em, v_st
    FROM   students
    WHERE  student_id = (SELECT MAX(student_id) FROM students);
    DBMS_OUTPUT.PUT_LINE(RPAD('G2', 5)
      || CASE WHEN v_fn = 'Jane' AND v_ln = 'Doe' AND v_em = 'jane.doe@email.com'
                   AND v_st = reg_constants_pkg.c_student_active THEN 'PASS' ELSE 'FAIL' END
      || ' - stored as ' || v_fn || ' / ' || v_ln || ' / ' || v_em || ' / ' || v_st);
  EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(RPAD('G2', 5) || 'FAIL - ' || SQLERRM);
  END;

  -- G3: e-mail without @
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES ((SELECT MAX(student_id) + 1 FROM students), 'John', 'Roe', 'jane.doe-at-email');
    DBMS_OUTPUT.PUT_LINE(RPAD('G3', 5) || 'FAIL - no error');
  EXCEPTION
    WHEN OTHERS THEN
      expect_error('G3', SQLCODE, SQLERRM, trg_support_pkg.c_err_invalid_student);
  END;

  -- G4: invalid status
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    DBMS_OUTPUT.PUT_LINE(RPAD('G4', 5) || 'FAIL - no error');
  EXCEPTION
    WHEN OTHERS THEN
      expect_error('G4', SQLCODE, SQLERRM, trg_support_pkg.c_err_invalid_student);
  END;

  -- G5: date and status are filled in
  DECLARE
    v_date enrollments.enrollment_date%TYPE;
    v_st   enrollments.status%TYPE;
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1010, 103);
    SELECT enrollment_id, enrollment_date, status INTO v_enr_id, v_date, v_st
    FROM   enrollments
    WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);
    DBMS_OUTPUT.PUT_LINE(RPAD('G5', 5)
      || CASE WHEN TRUNC(v_date) = TRUNC(SYSDATE) AND v_st = reg_constants_pkg.c_enroll_active
              THEN 'PASS' ELSE 'FAIL' END
      || ' - enrollment ' || v_enr_id || ' dated ' || TO_CHAR(v_date, 'YYYY-MM-DD') || ', ' || v_st);
  EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(RPAD('G5', 5) || 'FAIL - ' || SQLERRM);
  END;

  -- G6: 500-level course and a GPA below 3.0
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1016, 110);
    DBMS_OUTPUT.PUT_LINE(RPAD('G6', 5) || 'FAIL - no error');
  EXCEPTION
    WHEN OTHERS THEN
      expect_error('G6', SQLCODE, SQLERRM, trg_support_pkg.c_err_gpa_too_low);
  END;

  -- G7: a student who stops being Active drops the Active enrollments
  BEGIN
    SELECT COUNT(*) INTO v_before FROM enrollments
    WHERE  student_id = 1049 AND status = reg_constants_pkg.c_enroll_active;
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    SELECT COUNT(*) INTO v_after FROM enrollments
    WHERE  student_id = 1049 AND status = reg_constants_pkg.c_enroll_active;
    DBMS_OUTPUT.PUT_LINE(RPAD('G7', 5)
      || CASE WHEN v_before - v_after = 1 AND v_after = 0 THEN 'PASS' ELSE 'FAIL' END
      || ' - ' || (v_before - v_after) || ' enrollment set to Dropped');
  EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(RPAD('G7', 5) || 'FAIL - ' || SQLERRM);
  END;

  -- G8: the student of G7 is no longer Active
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1049, 105);
    DBMS_OUTPUT.PUT_LINE(RPAD('G8', 5) || 'FAIL - no error');
  EXCEPTION
    WHEN OTHERS THEN
      expect_error('G8', SQLCODE, SQLERRM, trg_support_pkg.c_err_student_not_active);
  END;

  -- G9: capacity equal to the number of Active enrollments is allowed
  BEGIN
    SELECT COUNT(*) INTO v_before FROM enrollments
    WHERE  course_id = 115 AND status = reg_constants_pkg.c_enroll_active;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    v_rows := SQL%ROWCOUNT;
    DBMS_OUTPUT.PUT_LINE(RPAD('G9', 5)
      || CASE WHEN v_rows = 1 THEN 'PASS' ELSE 'FAIL' END
      || ' - capacity 3 allowed, ' || v_before || ' Active enrollments');
  EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(RPAD('G9', 5) || 'FAIL - ' || SQLERRM);
  END;

  -- G10: the course has no free seat
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1020, 115);
    DBMS_OUTPUT.PUT_LINE(RPAD('G10', 5) || 'FAIL - no error');
  EXCEPTION
    WHEN OTHERS THEN
      expect_error('G10', SQLCODE, SQLERRM, trg_support_pkg.c_err_course_full);
      SELECT COUNT(*) INTO v_rows FROM enrollments WHERE student_id = 1020 AND course_id = 115;
      DBMS_OUTPUT.PUT_LINE('     rows of this insert left in the table: ' || v_rows);
  END;

  -- G11: capacity below the number of Active enrollments
  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE(RPAD('G11', 5) || 'FAIL - no error');
  EXCEPTION
    WHEN OTHERS THEN
      expect_error('G11', SQLCODE, SQLERRM, trg_support_pkg.c_err_capacity_too_low);
  END;

  -- G12: the score of the enrollment of G5 is rounded and graded
  DECLARE
    v_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;
  BEGIN
    UPDATE enrollments SET score = 87.3
    WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments
                            WHERE  student_id = 1010 AND course_id = 103);
    SELECT score, grade INTO v_score, v_grade
    FROM   enrollments
    WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments
                            WHERE  student_id = 1010 AND course_id = 103);
    DBMS_OUTPUT.PUT_LINE(RPAD('G12', 5)
      || CASE WHEN v_score = 87.5 AND v_grade = 'B' THEN 'PASS' ELSE 'FAIL' END
      || ' - stored as ' || v_score || ', grade ' || v_grade);
  EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(RPAD('G12', 5) || 'FAIL - ' || SQLERRM);
  END;

  -- the enrollment used by G13 and G14: graded, and its grade is not A
  SELECT MIN(enrollment_id) INTO v_enr_id
  FROM   enrollments
  WHERE  score IS NOT NULL AND grade <> 'A';

  -- G13: score outside 0 to 100
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = v_enr_id;
    DBMS_OUTPUT.PUT_LINE(RPAD('G13', 5) || 'FAIL - no error');
  EXCEPTION
    WHEN OTHERS THEN
      expect_error('G13', SQLCODE, SQLERRM, trg_support_pkg.c_err_invalid_score);
  END;

  -- G14: grade changed on its own
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = v_enr_id;
    DBMS_OUTPUT.PUT_LINE(RPAD('G14', 5) || 'FAIL - no error');
  EXCEPTION
    WHEN OTHERS THEN
      expect_error('G14', SQLCODE, SQLERRM, trg_support_pkg.c_err_grade_change);
  END;

  -- G15: delete a course that is in use
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    DBMS_OUTPUT.PUT_LINE(RPAD('G15', 5) || 'FAIL - no error');
  EXCEPTION
    WHEN OTHERS THEN
      expect_error('G15', SQLCODE, SQLERRM, trg_support_pkg.c_err_course_in_use);
  END;

  -- G16: maintenance mode on, delete the last enrollment, maintenance mode off
  BEGIN
    SELECT MAX(enrollment_id) INTO v_enr_id FROM enrollments;
    trg_support_pkg.set_maintenance_mode(TRUE);
    DELETE FROM enrollments WHERE enrollment_id = v_enr_id;
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE(RPAD('G16', 5) || 'FAIL - no error');
  EXCEPTION
    WHEN OTHERS THEN
      v_code := SQLCODE;
      v_msg  := SQLERRM;
      trg_support_pkg.set_maintenance_mode(FALSE);
      expect_error('G16', v_code, v_msg, trg_support_pkg.c_err_maintenance_mode);
  END;

  -- G17: audit rows of this run
  DECLARE
    v_i NUMBER;
    v_u NUMBER;
    v_d NUMBER;
  BEGIN
    SELECT NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
    INTO   v_i, v_u, v_d
    FROM   enrollment_audit;
    -- the updates are the rows of G1, the cascade of G7 and the update of G12
    DBMS_OUTPUT.PUT_LINE(RPAD('G17', 5)
      || CASE WHEN v_i = 1 AND v_u = v_g1_rows + 2 AND v_d = 0 THEN 'PASS' ELSE 'FAIL' END
      || ' - I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d
      || ' (expected I = 1, U = ' || (v_g1_rows + 2) || ', D = 0)');
  END;

  DBMS_OUTPUT.PUT_LINE('--- audit report of this run ---');
  report_pkg.audit_report;
END;
/

-- ===================== PART C: ROLLBACK and G18 =====================
ROLLBACK;

PROMPT === G18: after the ROLLBACK ===
DECLARE
  v_enr      NUMBER;
  v_stu      NUMBER;
  v_seats    NUMBER;
  v_audit    NUMBER;
  v_mismatch NUMBER;
  v_status   students.status%TYPE;
BEGIN
  SELECT COUNT(*) INTO v_enr FROM enrollments;
  SELECT COUNT(*) INTO v_stu FROM students;
  SELECT max_students INTO v_seats FROM courses WHERE course_id = 115;
  SELECT COUNT(*) INTO v_audit FROM enrollment_audit;
  SELECT status INTO v_status FROM students WHERE student_id = 1049;
  SELECT COUNT(*) INTO v_mismatch
  FROM   enrollments
  WHERE  score IS NOT NULL
  AND    NVL(grade, '-') <> CASE WHEN score >= 90 THEN 'A' WHEN score >= 80 THEN 'B'
                                 WHEN score >= 70 THEN 'C' WHEN score >= 60 THEN 'D' ELSE 'F' END;

  DBMS_OUTPUT.PUT_LINE('Enrollments: ' || v_enr || ' | Students: ' || v_stu
                       || ' | Course 115 seats: ' || v_seats
                       || ' | Audit rows: ' || v_audit
                       || ' | Wrong grades: ' || v_mismatch
                       || ' | Student 1049: ' || v_status);
  DBMS_OUTPUT.PUT_LINE(RPAD('G18', 5)
    || CASE WHEN v_enr = :n_enr AND v_stu = :n_stu AND v_seats = :n_seats
                 AND v_audit = :n_audit AND v_mismatch = :n_mismatch
                 AND v_status = reg_constants_pkg.c_student_active
            THEN 'PASS' ELSE 'FAIL' END
    || ' - same numbers as before the test, the audit table has the rows it had before');
END;
/