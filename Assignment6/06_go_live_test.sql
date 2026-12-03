-- ============================================================
-- FILE : 06_go_live_test.sql
-- Phase : Phase 5 - Go-Live Test
-- Author: Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================

SET SERVEROUTPUT ON;

BEGIN
  UPDATE enrollments SET score = score WHERE score IS NOT NULL;
  DBMS_OUTPUT.PUT_LINE('G1 PASS rows=' || SQL%ROWCOUNT);
END;
/

SELECT COUNT(*) AS grade_mismatches_after_g1
FROM   ENROLLMENTS e
WHERE  e.score IS NOT NULL
AND    e.grade <> CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END;

BEGIN
  INSERT INTO students (student_id, first_name, last_name, email, status)
  VALUES (9999, 'jane', 'DOE', 'Jane.Doe@Email.com', NULL);
  DBMS_OUTPUT.PUT_LINE('G2 PASS');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G2 FAIL ' || SQLERRM);
END;
/

SELECT student_id, first_name, last_name, email, status
FROM   STUDENTS WHERE student_id = 9999;

BEGIN
  INSERT INTO students (student_id, first_name, last_name, email, status)
  VALUES (9998, 'x', 'y', 'jane.doe-at-email', 'Active');
  DBMS_OUTPUT.PUT_LINE('G3 FAIL no error');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
      DBMS_OUTPUT.PUT_LINE('G3 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G3 FAIL ' || SQLERRM);
    END IF;
END;
/

BEGIN
  UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
  DBMS_OUTPUT.PUT_LINE('G4 FAIL no error');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
      DBMS_OUTPUT.PUT_LINE('G4 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G4 FAIL ' || SQLERRM);
    END IF;
END;
/

BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
  VALUES (9999, 1010, 103, NULL, NULL);
  DBMS_OUTPUT.PUT_LINE('G5 PASS');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G5 FAIL ' || SQLERRM);
END;
/

SELECT enrollment_id, student_id, course_id, enrollment_date, status
FROM   ENROLLMENTS WHERE enrollment_id = 9999;

BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (9998, 1016, 110);
  DBMS_OUTPUT.PUT_LINE('G6 FAIL no error');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
      DBMS_OUTPUT.PUT_LINE('G6 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G6 FAIL ' || SQLERRM);
    END IF;
END;
/

BEGIN
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  DBMS_OUTPUT.PUT_LINE('G7 rows=' || SQL%ROWCOUNT);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G7 FAIL ' || SQLERRM);
END;
/

BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (9997, 1049, 105);
  DBMS_OUTPUT.PUT_LINE('G8 FAIL no error');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
      DBMS_OUTPUT.PUT_LINE('G8 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G8 FAIL ' || SQLERRM);
    END IF;
END;
/

BEGIN
  UPDATE courses SET max_students = 3 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('G9 PASS');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G9 FAIL ' || SQLERRM);
END;
/

BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (9996, 1020, 115);
  DBMS_OUTPUT.PUT_LINE('G10 FAIL no error');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_course_full THEN
      DBMS_OUTPUT.PUT_LINE('G10 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G10 FAIL ' || SQLERRM);
    END IF;
END;
/

BEGIN
  UPDATE courses SET max_students = 2 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('G11 FAIL no error');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
      DBMS_OUTPUT.PUT_LINE('G11 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G11 FAIL ' || SQLERRM);
    END IF;
END;
/

BEGIN
  UPDATE enrollments SET score = 87.3 WHERE enrollment_id = 9999;
  DBMS_OUTPUT.PUT_LINE('G12 PASS');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G12 FAIL ' || SQLERRM);
END;
/

SELECT enrollment_id, score, grade FROM ENROLLMENTS WHERE enrollment_id = 9999;

BEGIN
  UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('G13 FAIL no error');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
      DBMS_OUTPUT.PUT_LINE('G13 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G13 FAIL ' || SQLERRM);
    END IF;
END;
/

BEGIN
  UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('G14 FAIL no error');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
      DBMS_OUTPUT.PUT_LINE('G14 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G14 FAIL ' || SQLERRM);
    END IF;
END;
/

BEGIN
  DELETE FROM courses WHERE course_id = 101;
  DBMS_OUTPUT.PUT_LINE('G15 FAIL no error');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
      DBMS_OUTPUT.PUT_LINE('G15 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G15 FAIL ' || SQLERRM);
    END IF;
END;
/

BEGIN
  trg_support_pkg.set_maintenance_mode(TRUE);
  BEGIN
    DELETE FROM enrollments WHERE enrollment_id = 75;
    DBMS_OUTPUT.PUT_LINE('G16 FAIL no error');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('G16 PASS');
      ELSE
        DBMS_OUTPUT.PUT_LINE('G16 FAIL ' || SQLERRM);
      END IF;
  END;
  trg_support_pkg.set_maintenance_mode(FALSE);
END;
/

SELECT action, COUNT(*) AS cnt
FROM   ENROLLMENT_AUDIT
GROUP BY action
ORDER BY action;

BEGIN
  report_pkg.audit_report;
END;
/

ROLLBACK;

SELECT COUNT(*) AS enrollments_cnt FROM ENROLLMENTS;
SELECT COUNT(*) AS students_cnt    FROM STUDENTS;
SELECT max_students FROM COURSES WHERE course_id = 115;
SELECT COUNT(*) AS audit_cnt       FROM ENROLLMENT_AUDIT;