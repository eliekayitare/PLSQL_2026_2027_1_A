-- Nziza Ian | ID: 29188
SET SERVEROUTPUT ON
SET LINESIZE 200

DECLARE
  v_start        TIMESTAMP := SYSTIMESTAMP;
  v_enr_before   PLS_INTEGER;
  v_stu_before   PLS_INTEGER;
  v_seats_before courses.max_students%TYPE;
  v_aud_before   PLS_INTEGER;
  v_enr_after    PLS_INTEGER;
  v_stu_after    PLS_INTEGER;
  v_seats_after  courses.max_students%TYPE;
  v_aud_after    PLS_INTEGER;
  v_expected     PLS_INTEGER;
  v_rows         PLS_INTEGER;
  v_n            PLS_INTEGER;
  v_i            PLS_INTEGER;
  v_u            PLS_INTEGER;
  v_d            PLS_INTEGER;
  v_s            students%ROWTYPE;
  v_e            enrollments%ROWTYPE;
  v_sid          students.student_id%TYPE;
  v_g5_id        enrollments.enrollment_id%TYPE;
BEGIN
  SELECT COUNT(*) INTO v_enr_before FROM enrollments;
  SELECT COUNT(*) INTO v_stu_before FROM students;
  SELECT COUNT(*) INTO v_aud_before FROM enrollment_audit;
  SELECT max_students INTO v_seats_before FROM courses WHERE course_id = 115;

  -- G1
  BEGIN
    SELECT COUNT(*) INTO v_expected FROM enrollments WHERE score IS NOT NULL;
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    v_rows := SQL%ROWCOUNT;
    SELECT COUNT(*) INTO v_n FROM enrollments
    WHERE score IS NOT NULL AND (grade IS NULL OR grade <> reg_util_pkg.letter_grade(score));
    IF v_rows = v_expected AND v_n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('G1 PASS: ' || v_rows || ' rows updated, grade mismatches ' || v_n);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G1 FAIL: ' || v_rows || ' rows updated, grade mismatches ' || v_n);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G1 FAIL: ' || SQLERRM);
  END;

  -- G2
  BEGIN
    INSERT INTO students (first_name, last_name, email)
    VALUES (' jane ', ' DOE', 'Jane.Doe@Email.com')
    RETURNING student_id INTO v_sid;
    SELECT * INTO v_s FROM students WHERE student_id = v_sid;
    IF v_s.first_name = 'Jane' AND v_s.last_name = 'Doe'
       AND v_s.email = 'jane.doe@email.com' AND v_s.status = 'Active' THEN
      DBMS_OUTPUT.PUT_LINE('G2 PASS: ' || v_s.first_name || ' / ' || v_s.last_name || ' / ' || v_s.email || ' / ' || v_s.status);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G2 FAIL: stored ' || v_s.first_name || ' / ' || v_s.last_name || ' / ' || v_s.email || ' / ' || v_s.status);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
  END;

  -- G3
  BEGIN
    INSERT INTO students (first_name, last_name, email) VALUES ('Bad', 'Email', 'jane.doe-at-email');
    DBMS_OUTPUT.PUT_LINE('G3 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
      DBMS_OUTPUT.PUT_LINE('G3 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLERRM);
    END IF;
  END;

  -- G4
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    DBMS_OUTPUT.PUT_LINE('G4 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
      DBMS_OUTPUT.PUT_LINE('G4 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLERRM);
    END IF;
  END;

  -- G5
  BEGIN
    INSERT INTO enrollments (student_id, course_id) VALUES (1010, 103)
    RETURNING enrollment_id INTO v_g5_id;
    SELECT * INTO v_e FROM enrollments WHERE enrollment_id = v_g5_id;
    IF TRUNC(v_e.enrollment_date) = TRUNC(SYSDATE) AND v_e.status = 'Active' THEN
      DBMS_OUTPUT.PUT_LINE('G5 PASS: enrollment ' || v_g5_id || ' dated ' || TO_CHAR(v_e.enrollment_date, 'YYYY-MM-DD') || ', status ' || v_e.status);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G5 FAIL: date ' || v_e.enrollment_date || ', status ' || v_e.status);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
  END;

  -- G6
  BEGIN
    INSERT INTO enrollments (student_id, course_id) VALUES (1016, 110);
    DBMS_OUTPUT.PUT_LINE('G6 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
      DBMS_OUTPUT.PUT_LINE('G6 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLERRM);
    END IF;
  END;

  -- G7
  BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    SELECT COUNT(*) INTO v_n FROM enrollment_audit
    WHERE student_id = 1049 AND action = 'U' AND new_status = 'Dropped' AND changed_at >= v_start;
    IF v_n = 1 THEN
      DBMS_OUTPUT.PUT_LINE('G7 PASS: ' || v_n || ' enrollment set to Dropped');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || v_n || ' enrollments set to Dropped');
    END IF;
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
  END;

  -- G8
  BEGIN
    INSERT INTO enrollments (student_id, course_id) VALUES (1049, 105);
    DBMS_OUTPUT.PUT_LINE('G8 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
      DBMS_OUTPUT.PUT_LINE('G8 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLERRM);
    END IF;
  END;

  -- G9
  BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    IF SQL%ROWCOUNT = 1 THEN
      DBMS_OUTPUT.PUT_LINE('G9 PASS: update allowed');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQL%ROWCOUNT || ' rows updated');
    END IF;
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
  END;

  -- G10
  BEGIN
    SELECT COUNT(*) INTO v_n FROM enrollments WHERE student_id = 1020 AND course_id = 115;
    INSERT INTO enrollments (student_id, course_id) VALUES (1020, 115);
    DBMS_OUTPUT.PUT_LINE('G10 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    SELECT COUNT(*) INTO v_rows FROM enrollments WHERE student_id = 1020 AND course_id = 115;
    IF SQLCODE = trg_support_pkg.c_err_course_full AND v_rows = v_n THEN
      DBMS_OUTPUT.PUT_LINE('G10 PASS: insert undone, ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM);
    END IF;
  END;

  -- G11
  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('G11 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
      DBMS_OUTPUT.PUT_LINE('G11 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
    END IF;
  END;

  -- G12
  BEGIN
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;
    SELECT * INTO v_e FROM enrollments WHERE enrollment_id = v_g5_id;
    IF v_e.score = 87.5 AND v_e.grade = 'B' THEN
      DBMS_OUTPUT.PUT_LINE('G12 PASS: stored as ' || v_e.score || ', grade ' || v_e.grade);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G12 FAIL: stored as ' || v_e.score || ', grade ' || v_e.grade);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
  END;

  -- G13
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = v_g5_id;
    DBMS_OUTPUT.PUT_LINE('G13 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
      DBMS_OUTPUT.PUT_LINE('G13 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
    END IF;
  END;

  -- G14
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = v_g5_id;
    DBMS_OUTPUT.PUT_LINE('G14 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
      DBMS_OUTPUT.PUT_LINE('G14 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
    END IF;
  END;

  -- G15
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    DBMS_OUTPUT.PUT_LINE('G15 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
      DBMS_OUTPUT.PUT_LINE('G15 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
    END IF;
  END;

  -- G16
  BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    DELETE FROM enrollments WHERE enrollment_id = 75;
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('G16 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    trg_support_pkg.set_maintenance_mode(FALSE);
    IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
      DBMS_OUTPUT.PUT_LINE('G16 PASS');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
    END IF;
  END;

  -- G17
  BEGIN
    SELECT NVL(SUM(CASE action WHEN 'I' THEN 1 END), 0),
           NVL(SUM(CASE action WHEN 'U' THEN 1 END), 0),
           NVL(SUM(CASE action WHEN 'D' THEN 1 END), 0)
    INTO v_i, v_u, v_d
    FROM enrollment_audit WHERE changed_at >= v_start;
    IF v_i = 1 AND v_u = 73 AND v_d = 0 THEN
      DBMS_OUTPUT.PUT_LINE('G17 PASS: I=' || v_i || ', U=' || v_u || ', D=' || v_d);
    ELSE
      DBMS_OUTPUT.PUT_LINE('G17 FAIL: I=' || v_i || ', U=' || v_u || ', D=' || v_d);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('G17 FAIL: ' || SQLERRM);
  END;

  report_pkg.audit_report(v_start);

  ROLLBACK;

  -- G18
  BEGIN
    SELECT COUNT(*) INTO v_enr_after FROM enrollments;
    SELECT COUNT(*) INTO v_stu_after FROM students;
    SELECT COUNT(*) INTO v_aud_after FROM enrollment_audit;
    SELECT max_students INTO v_seats_after FROM courses WHERE course_id = 115;
    IF v_enr_after = v_enr_before AND v_stu_after = v_stu_before
       AND v_seats_after = v_seats_before AND v_aud_after = v_aud_before THEN
      DBMS_OUTPUT.PUT_LINE('G18 PASS: ' || v_enr_after || ' enrollments, ' || v_stu_after
        || ' students, course 115 has ' || v_seats_after || ' seats, ' || v_aud_after || ' audit rows');
    ELSE
      DBMS_OUTPUT.PUT_LINE('G18 FAIL: ' || v_enr_after || ' enrollments, ' || v_stu_after
        || ' students, course 115 has ' || v_seats_after || ' seats, ' || v_aud_after || ' audit rows');
    END IF;
  END;
END;
/

SELECT (SELECT COUNT(*) FROM enrollments)       AS enrollments,
       (SELECT COUNT(*) FROM students)          AS students,
       (SELECT max_students FROM courses WHERE course_id = 115) AS course_115_seats,
       (SELECT COUNT(*) FROM enrollment_audit)  AS audit_rows
FROM dual;
