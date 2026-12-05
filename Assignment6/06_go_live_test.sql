-- ============================================================
-- Assignment 6 - Phase 5.1: Go-Live test (plain SQL, one transaction)
-- Author : Ntwari Bukombe Fiston | ID: 29703
--
-- Assumptions to check against your schema:
--   * student_id and enrollment_id are generated automatically on INSERT.
--   * STUDENTS has no other NOT NULL column besides first_name, last_name, email.
--   * "course 103" etc. are COURSE_ID values.
-- No COMMIT or DDL inside this script until the final ROLLBACK
-- (DDL would commit the transaction).
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

DECLARE
  v_enr0      NUMBER;
  v_stu0      NUMBER;
  v_max115_0  NUMBER;
  v_aud0      NUMBER;
  v_g5_enr    NUMBER;

  PROCEDURE chk(p_test VARCHAR2, p_ok BOOLEAN, p_msg VARCHAR2 DEFAULT NULL) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 4) || CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END ||
                         CASE WHEN p_msg IS NOT NULL THEN ' - ' || p_msg END);
  END chk;
BEGIN
  -- original state, captured before anything changes
  SELECT COUNT(*) INTO v_enr0 FROM enrollments;
  SELECT COUNT(*) INTO v_stu0 FROM students;
  SELECT max_students INTO v_max115_0 FROM courses WHERE course_id = 115;
  SELECT COUNT(*) INTO v_aud0 FROM enrollment_audit;
  DBMS_OUTPUT.PUT_LINE('Start: enrollments=' || v_enr0 || ', students=' || v_stu0 ||
                       ', course 115 max=' || v_max115_0 || ', audit rows=' || v_aud0);

  -- G1 ---------------------------------------------------------
  DECLARE
    v_expected NUMBER; v_rows NUMBER; v_mis NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_expected FROM enrollments WHERE score IS NOT NULL;
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    v_rows := SQL%ROWCOUNT;
    SELECT COUNT(*) INTO v_mis
    FROM  (SELECT e.enrollment_id
           FROM   enrollments e
           WHERE  e.score IS NOT NULL
           AND   (e.grade IS NULL OR e.grade <>
                  CASE WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
                       WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D'
                       ELSE 'F' END));
    chk('G1', v_rows = v_expected AND v_mis = 0,
        v_rows || ' rows updated (expected ' || v_expected || '), mismatches now ' || v_mis);
  EXCEPTION WHEN OTHERS THEN chk('G1', FALSE, SQLERRM);
  END;

  -- G2 ---------------------------------------------------------
  DECLARE
    v_f students.first_name%TYPE; v_l students.last_name%TYPE;
    v_e students.email%TYPE;      v_s students.status%TYPE;
  BEGIN
    INSERT INTO students (first_name, last_name, email)
    VALUES (' jane ', ' DOE', 'Jane.Doe@Email.com');
    SELECT first_name, last_name, email, status INTO v_f, v_l, v_e, v_s
    FROM   students WHERE LOWER(email) = 'jane.doe@email.com';
    chk('G2', v_f = 'Jane' AND v_l = 'Doe' AND v_e = 'jane.doe@email.com' AND v_s = 'Active',
        v_f || ' / ' || v_l || ' / ' || v_e || ' / ' || v_s);
  EXCEPTION WHEN OTHERS THEN chk('G2', FALSE, SQLERRM);
  END;

  -- G3 ---------------------------------------------------------
  DECLARE v_code PLS_INTEGER;
  BEGIN
    INSERT INTO students (first_name, last_name, email)
    VALUES ('Bad', 'Mail', 'jane.doe-at-email');
    chk('G3', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLCODE;
    chk('G3', v_code = trg_support_pkg.c_err_invalid_student, SQLERRM);
  END;

  -- G4 ---------------------------------------------------------
  DECLARE v_code PLS_INTEGER;
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    chk('G4', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLCODE;
    chk('G4', v_code = trg_support_pkg.c_err_invalid_student, SQLERRM);
  END;

  -- G5 ---------------------------------------------------------
  DECLARE
    v_date DATE; v_status enrollments.status%TYPE;
  BEGIN
    INSERT INTO enrollments (student_id, course_id) VALUES (1010, 103);
    SELECT MAX(enrollment_id) INTO v_g5_enr
    FROM   enrollments WHERE student_id = 1010 AND course_id = 103;
    SELECT enrollment_date, status INTO v_date, v_status
    FROM   enrollments WHERE enrollment_id = v_g5_enr;
    chk('G5', TRUNC(v_date) = TRUNC(SYSDATE) AND v_status = 'Active',
        'enrollment ' || v_g5_enr || ', date ' || TO_CHAR(v_date, 'YYYY-MM-DD') ||
        ', status ' || v_status);
  EXCEPTION WHEN OTHERS THEN chk('G5', FALSE, SQLERRM);
  END;

  -- G6 ---------------------------------------------------------
  DECLARE v_code PLS_INTEGER;
  BEGIN
    INSERT INTO enrollments (student_id, course_id) VALUES (1016, 110);
    chk('G6', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLCODE;
    chk('G6', v_code = trg_support_pkg.c_err_gpa_too_low, SQLERRM);
  END;

  -- G7 ---------------------------------------------------------
  DECLARE v_dropped NUMBER;
  BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    SELECT COUNT(*) INTO v_dropped
    FROM   enrollment_audit
    WHERE  student_id = 1049 AND action = 'U'
    AND    old_status = 'Active' AND new_status = 'Dropped';
    chk('G7', v_dropped = 1, v_dropped || ' enrollment(s) set to Dropped');
  EXCEPTION WHEN OTHERS THEN chk('G7', FALSE, SQLERRM);
  END;

  -- G8 ---------------------------------------------------------
  DECLARE v_code PLS_INTEGER;
  BEGIN
    INSERT INTO enrollments (student_id, course_id) VALUES (1049, 105);
    chk('G8', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLCODE;
    chk('G8', v_code = trg_support_pkg.c_err_student_not_active, SQLERRM);
  END;

  -- G9 ---------------------------------------------------------
  BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    chk('G9', SQL%ROWCOUNT = 1, SQL%ROWCOUNT || ' row updated, change allowed');
  EXCEPTION WHEN OTHERS THEN chk('G9', FALSE, SQLERRM);
  END;

  -- G10 --------------------------------------------------------
  DECLARE
    v_code PLS_INTEGER; v_before NUMBER; v_after NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_before FROM enrollments WHERE course_id = 115;
    BEGIN
      INSERT INTO enrollments (student_id, course_id) VALUES (1020, 115);
      v_code := 0;
    EXCEPTION WHEN OTHERS THEN
      v_code := SQLCODE;
    END;
    SELECT COUNT(*) INTO v_after FROM enrollments WHERE course_id = 115;
    chk('G10', v_code = trg_support_pkg.c_err_course_full AND v_after = v_before,
        'SQLCODE ' || v_code || ', rows before ' || v_before || ' / after ' || v_after);
  END;

  -- G11 --------------------------------------------------------
  DECLARE v_code PLS_INTEGER;
  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    chk('G11', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLCODE;
    chk('G11', v_code = trg_support_pkg.c_err_capacity_too_low, SQLERRM);
  END;

  -- G12 --------------------------------------------------------
  DECLARE
    v_score enrollments.score%TYPE; v_grade enrollments.grade%TYPE;
  BEGIN
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_enr;
    SELECT score, grade INTO v_score, v_grade
    FROM   enrollments WHERE enrollment_id = v_g5_enr;
    chk('G12', v_score = 87.5 AND v_grade = 'B', 'score ' || v_score || ', grade ' || v_grade);
  EXCEPTION WHEN OTHERS THEN chk('G12', FALSE, SQLERRM);
  END;

  -- G13 --------------------------------------------------------
  DECLARE v_code PLS_INTEGER;
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    chk('G13', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLCODE;
    chk('G13', v_code = trg_support_pkg.c_err_invalid_score, SQLERRM);
  END;

  -- G14 --------------------------------------------------------
  DECLARE v_code PLS_INTEGER;
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    chk('G14', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLCODE;
    chk('G14', v_code = trg_support_pkg.c_err_grade_change, SQLERRM);
  END;

  -- G15 --------------------------------------------------------
  DECLARE v_code PLS_INTEGER;
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    chk('G15', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLCODE;
    chk('G15', v_code = trg_support_pkg.c_err_course_in_use, SQLERRM);
  END;

  -- G16 --------------------------------------------------------
  DECLARE v_code PLS_INTEGER; v_msg VARCHAR2(500);
  BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    BEGIN
      DELETE FROM enrollments WHERE enrollment_id = 75;
      v_code := 0;
    EXCEPTION WHEN OTHERS THEN
      v_code := SQLCODE;
      v_msg  := SQLERRM;
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);
    chk('G16', v_code = trg_support_pkg.c_err_maintenance_mode,
        NVL(v_msg, 'no error raised'));
  END;

  -- G17 --------------------------------------------------------
  DECLARE v_i NUMBER; v_u NUMBER; v_d NUMBER;
  BEGIN
    SELECT NVL(SUM(CASE action WHEN 'I' THEN 1 END), 0),
           NVL(SUM(CASE action WHEN 'U' THEN 1 END), 0),
           NVL(SUM(CASE action WHEN 'D' THEN 1 END), 0)
    INTO   v_i, v_u, v_d
    FROM   enrollment_audit;
    chk('G17', v_i = 1 AND v_u = 73 AND v_d = 0,
        'I=' || v_i || ', U=' || v_u || ', D=' || v_d || ' (expected 1 / 73 / 0)');
  END;

  -- Audit report before the end ---------------------------------
  DBMS_OUTPUT.PUT_LINE('--- report_pkg.audit_report (first part) ---');
  report_pkg.audit_report;

  -- Undo everything, then prove it (G18) ------------------------
  ROLLBACK;

  DECLARE
    v_enr NUMBER; v_stu NUMBER; v_max NUMBER; v_aud NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_enr FROM enrollments;
    SELECT COUNT(*) INTO v_stu FROM students;
    SELECT max_students INTO v_max FROM courses WHERE course_id = 115;
    SELECT COUNT(*) INTO v_aud FROM enrollment_audit;
    chk('G18', v_enr = v_enr0 AND v_stu = v_stu0 AND v_max = v_max115_0 AND v_aud = v_aud0,
        v_enr || ' enrollments, ' || v_stu || ' students, course 115 max ' || v_max ||
        ', audit rows ' || v_aud);
  END;
END;
/
