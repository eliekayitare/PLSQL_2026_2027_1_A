-- =====================================================================
-- INSY 8311 - Assignment 6 : Guarding the Registrar Data (Triggers)
-- Script  : 06_go_live_test.sql   (Phase 5.1)
-- Author  : Umubyeyi Alida | ID: 26459
-- Note    : plain SQL only (no registrar_pkg calls) - the point is to
--           show the rules hold when someone bypasses the module.
--           One transaction, each test in its own inner block, ends
--           with ROLLBACK. Run as a script (F5), autocommit OFF.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

VARIABLE g_audit_start NUMBER

DECLARE
   v_start       TIMESTAMP := SYSTIMESTAMP;
   v_rows        NUMBER;
   v_expected    NUMBER;
   v_count       NUMBER;
   v_g5_id       enrollments.enrollment_id%TYPE;
   v_g7_active   NUMBER;
   v_g1_rows     NUMBER := 0;
   v_g7_rows     NUMBER := 0;
   v_g12_rows    NUMBER := 0;
   v_first       students.first_name%TYPE;
   v_last        students.last_name%TYPE;
   v_email       students.email%TYPE;
   v_status      students.status%TYPE;
   v_date        enrollments.enrollment_date%TYPE;
   v_score       enrollments.score%TYPE;
   v_grade       enrollments.grade%TYPE;
   v_i NUMBER := 0; v_u NUMBER := 0; v_d NUMBER := 0;

   PROCEDURE result (p_test IN VARCHAR2, p_ok IN BOOLEAN, p_info IN VARCHAR2) IS
   BEGIN
      DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 5)
         || CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END || ' | ' || p_info);
   END result;

   -- number of graded enrollments whose stored grade is wrong (Phase 0 query)
   FUNCTION grade_mismatches RETURN NUMBER IS
      v_n NUMBER;
   BEGIN
      SELECT COUNT(*) INTO v_n
      FROM   enrollments
      WHERE  score IS NOT NULL
      AND    NVL(grade, '?') != CASE
                                   WHEN score >= 90 THEN 'A'
                                   WHEN score >= 80 THEN 'B'
                                   WHEN score >= 70 THEN 'C'
                                   WHEN score >= 60 THEN 'D'
                                   ELSE 'F'
                                END;
      RETURN v_n;
   END grade_mismatches;
BEGIN
   SELECT NVL(MAX(audit_id), 0) INTO :g_audit_start FROM enrollment_audit;
   trg_support_pkg.set_maintenance_mode(FALSE);   -- start from a known state

   DBMS_OUTPUT.PUT_LINE('===== GO-LIVE TEST - ' || TO_CHAR(v_start, 'YYYY-MM-DD HH24:MI:SS')
                        || ' =====');
   DBMS_OUTPUT.PUT_LINE('Grade mismatches before G1: ' || grade_mismatches);

   -- G1 -------------------------------------------------------------------
   BEGIN
      SELECT COUNT(*) INTO v_expected FROM enrollments WHERE score IS NOT NULL;
      UPDATE enrollments SET score = score WHERE score IS NOT NULL;
      v_g1_rows := SQL%ROWCOUNT;
      v_count   := grade_mismatches;
      result('G1', v_g1_rows = v_expected AND v_count = 0,
             v_g1_rows || ' rows updated, grade mismatches now ' || v_count);
   EXCEPTION
      WHEN OTHERS THEN result('G1', FALSE, SQLERRM);
   END;

   -- G2 -------------------------------------------------------------------
   BEGIN
      INSERT INTO students (student_id, first_name, last_name, email)
      VALUES (student_seq.NEXTVAL, ' jane ', ' DOE', 'Jane.Doe@Email.com');

      SELECT first_name, last_name, email, status
      INTO   v_first, v_last, v_email, v_status
      FROM   students
      WHERE  email = 'jane.doe@email.com';

      result('G2', v_first = 'Jane' AND v_last = 'Doe'
                   AND v_email = 'jane.doe@email.com' AND v_status = 'Active',
             'stored as ' || v_first || ' / ' || v_last || ' / ' || v_email
             || ' / ' || v_status);
   EXCEPTION
      WHEN OTHERS THEN result('G2', FALSE, SQLERRM);
   END;

   -- G3 -------------------------------------------------------------------
   BEGIN
      INSERT INTO students (student_id, first_name, last_name, email)
      VALUES (student_seq.NEXTVAL, 'Jane', 'Doe', 'jane.doe-at-email');
      result('G3', FALSE, 'no error raised');
   EXCEPTION
      WHEN OTHERS THEN
         result('G3', SQLCODE = trg_support_pkg.c_err_invalid_student, SQLERRM);
   END;

   -- G4 -------------------------------------------------------------------
   BEGIN
      UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
      result('G4', FALSE, 'no error raised');
   EXCEPTION
      WHEN OTHERS THEN
         result('G4', SQLCODE = trg_support_pkg.c_err_invalid_student, SQLERRM);
   END;

   -- G5 -------------------------------------------------------------------
   BEGIN
      INSERT INTO enrollments (enrollment_id, student_id, course_id)
      VALUES (enrollment_seq.NEXTVAL, 1010, 103);

      SELECT enrollment_id, enrollment_date, status
      INTO   v_g5_id, v_date, v_status
      FROM   enrollments
      WHERE  student_id = 1010 AND course_id = 103;

      result('G5', TRUNC(v_date) = TRUNC(SYSDATE) AND v_status = 'Active',
             'enrollment ' || v_g5_id || ' inserted, date '
             || TO_CHAR(v_date, 'YYYY-MM-DD') || ', status ' || v_status);
   EXCEPTION
      WHEN OTHERS THEN result('G5', FALSE, SQLERRM);
   END;

   -- G6 -------------------------------------------------------------------
   BEGIN
      INSERT INTO enrollments (enrollment_id, student_id, course_id)
      VALUES (enrollment_seq.NEXTVAL, 1016, 110);
      result('G6', FALSE, 'no error raised');
   EXCEPTION
      WHEN OTHERS THEN
         result('G6', SQLCODE = trg_support_pkg.c_err_gpa_too_low, SQLERRM);
   END;

   -- G7 -------------------------------------------------------------------
   BEGIN
      SELECT COUNT(*) INTO v_g7_active
      FROM   enrollments WHERE student_id = 1049 AND status = 'Active';

      UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

      SELECT COUNT(*) INTO v_g7_rows
      FROM   enrollments WHERE student_id = 1049 AND status = 'Dropped';

      result('G7', v_g7_rows = v_g7_active AND v_g7_rows > 0,
             v_g7_rows || ' enrollment(s) of student 1049 set to Dropped');
   EXCEPTION
      WHEN OTHERS THEN result('G7', FALSE, SQLERRM);
   END;

   -- G8 -------------------------------------------------------------------
   BEGIN
      INSERT INTO enrollments (enrollment_id, student_id, course_id)
      VALUES (enrollment_seq.NEXTVAL, 1049, 105);
      result('G8', FALSE, 'no error raised');
   EXCEPTION
      WHEN OTHERS THEN
         result('G8', SQLCODE = trg_support_pkg.c_err_student_not_active, SQLERRM);
   END;

   -- G9 -------------------------------------------------------------------
   BEGIN
      UPDATE courses SET max_students = 3 WHERE course_id = 115;
      v_rows := SQL%ROWCOUNT;
      SELECT COUNT(*) INTO v_count
      FROM   enrollments WHERE course_id = 115 AND status = 'Active';
      result('G9', v_rows = 1, 'allowed, course 115 now 3 seats for '
                               || v_count || ' Active enrollments');
   EXCEPTION
      WHEN OTHERS THEN result('G9', FALSE, SQLERRM);
   END;

   -- G10 ------------------------------------------------------------------
   BEGIN
      INSERT INTO enrollments (enrollment_id, student_id, course_id)
      VALUES (enrollment_seq.NEXTVAL, 1020, 115);
      result('G10', FALSE, 'no error raised');
   EXCEPTION
      WHEN OTHERS THEN
         SELECT COUNT(*) INTO v_count
         FROM   enrollments WHERE student_id = 1020 AND course_id = 115;
         result('G10', SQLCODE = trg_support_pkg.c_err_course_full AND v_count = 0,
                SQLERRM || ' (rows left for 1020/115: ' || v_count || ')');
   END;

   -- G11 ------------------------------------------------------------------
   BEGIN
      UPDATE courses SET max_students = 2 WHERE course_id = 115;
      result('G11', FALSE, 'no error raised');
   EXCEPTION
      WHEN OTHERS THEN
         result('G11', SQLCODE = trg_support_pkg.c_err_capacity_too_low, SQLERRM);
   END;

   -- G12 ------------------------------------------------------------------
   BEGIN
      UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;
      v_g12_rows := SQL%ROWCOUNT;

      SELECT score, grade INTO v_score, v_grade
      FROM   enrollments WHERE enrollment_id = v_g5_id;

      result('G12', v_score = 87.5 AND v_grade = 'B',
             'enrollment ' || v_g5_id || ' stored as ' || v_score || ', grade ' || v_grade);
   EXCEPTION
      WHEN OTHERS THEN result('G12', FALSE, SQLERRM);
   END;

   -- G13 ------------------------------------------------------------------
   BEGIN
      UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
      result('G13', FALSE, 'no error raised');
   EXCEPTION
      WHEN OTHERS THEN
         result('G13', SQLCODE = trg_support_pkg.c_err_invalid_score, SQLERRM);
   END;

   -- G14 ------------------------------------------------------------------
   BEGIN
      UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
      result('G14', FALSE, 'no error raised');
   EXCEPTION
      WHEN OTHERS THEN
         result('G14', SQLCODE = trg_support_pkg.c_err_grade_change, SQLERRM);
   END;

   -- G15 ------------------------------------------------------------------
   BEGIN
      DELETE FROM courses WHERE course_id = 101;
      result('G15', FALSE, 'no error raised');
   EXCEPTION
      WHEN OTHERS THEN
         result('G15', SQLCODE = trg_support_pkg.c_err_course_in_use, SQLERRM);
   END;

   -- G16 ------------------------------------------------------------------
   trg_support_pkg.set_maintenance_mode(TRUE);
   BEGIN
      DELETE FROM enrollments WHERE enrollment_id = 75;
      result('G16', FALSE, 'no error raised');
   EXCEPTION
      WHEN OTHERS THEN
         result('G16', SQLCODE = trg_support_pkg.c_err_maintenance_mode, SQLERRM);
   END;
   trg_support_pkg.set_maintenance_mode(FALSE);   -- always switched off again

   -- Audit report for this run -----------------------------------------------
   DBMS_OUTPUT.PUT_LINE(CHR(10));
   report_pkg.audit_report(v_start);

   -- G17 ------------------------------------------------------------------
   FOR r IN (SELECT action, COUNT(*) AS n
             FROM   enrollment_audit
             WHERE  audit_id > :g_audit_start
             GROUP  BY action)
   LOOP
      CASE r.action
         WHEN 'I' THEN v_i := r.n;
         WHEN 'U' THEN v_u := r.n;
         WHEN 'D' THEN v_d := r.n;
      END CASE;
   END LOOP;
   DBMS_OUTPUT.PUT_LINE(CHR(10));
   -- expected: 1 insert (G5); updates = G1 rows + G7 cascade rows + G12 row
   result('G17', v_i = 1 AND v_u = v_g1_rows + v_g7_rows + v_g12_rows AND v_d = 0,
          'audit rows this run: I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d);
END;
/

-- Step after the tests: undo everything
ROLLBACK;

-- G18: data back to its original state
SELECT (SELECT COUNT(*) FROM enrollments)                                    AS enrollments_rows,
       (SELECT COUNT(*) FROM students)                                       AS students_rows,
       (SELECT max_students FROM courses WHERE course_id = 115)              AS max_115,
       (SELECT COUNT(*) FROM enrollment_audit WHERE audit_id > :g_audit_start) AS test_audit_rows,
       (SELECT status FROM students WHERE student_id = 1049)                 AS status_1049
FROM   dual;
