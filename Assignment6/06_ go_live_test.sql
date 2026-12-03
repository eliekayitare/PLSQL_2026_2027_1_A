-- Phase 5.1 : Go-Live test (plain SQL, one transaction, ends in ROLLBACK)
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  v_start  TIMESTAMP := SYSTIMESTAMP;
  v_cnt    PLS_INTEGER;
  v_cnt2   PLS_INTEGER;
  v_stu    students.student_id%TYPE;
  v_g5     enrollments.enrollment_id%TYPE;
  v_f      students.first_name%TYPE;
  v_l      students.last_name%TYPE;
  v_e      students.email%TYPE;
  v_s      students.status%TYPE;
  v_date   enrollments.enrollment_date%TYPE;
  v_score  enrollments.score%TYPE;
  v_grade  enrollments.grade%TYPE;
  v_i PLS_INTEGER; v_u PLS_INTEGER; v_d PLS_INTEGER;

  PROCEDURE show(p_test VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 5) || CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END
                         || ' - ' || p_detail);
  END show;
BEGIN
  -- G1
  BEGIN
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    v_cnt := SQL%ROWCOUNT;
    SELECT COUNT(*) INTO v_cnt2 FROM enrollments
    WHERE  score IS NOT NULL
    AND    NVL(grade,'~') <> CASE WHEN ROUND(score*2)/2 >= 90 THEN 'A'
                                  WHEN ROUND(score*2)/2 >= 80 THEN 'B'
                                  WHEN ROUND(score*2)/2 >= 70 THEN 'C'
                                  WHEN ROUND(score*2)/2 >= 60 THEN 'D' ELSE 'F' END;
    show('G1', v_cnt = 71 AND v_cnt2 = 0,
         v_cnt || ' rows updated, mismatches now ' || v_cnt2);
  EXCEPTION WHEN OTHERS THEN show('G1', FALSE, SQLERRM);
  END;

  -- G2
  BEGIN
    INSERT INTO students (first_name, last_name, email)
    VALUES (' jane ', ' DOE', 'Jane.Doe@Email.com')
    RETURNING student_id INTO v_stu;
    SELECT first_name, last_name, email, status INTO v_f, v_l, v_e, v_s
    FROM   students WHERE student_id = v_stu;
    show('G2', v_f='Jane' AND v_l='Doe' AND v_e='jane.doe@email.com' AND v_s='Active',
         v_f || ' / ' || v_l || ' / ' || v_e || ' / ' || v_s);
  EXCEPTION WHEN OTHERS THEN show('G2', FALSE, SQLERRM);
  END;

  -- G3
  BEGIN
    INSERT INTO students (first_name, last_name, email)
    VALUES ('Jane', 'Doe', 'jane.doe-at-email');
    show('G3', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN show('G3', TRUE, SQLERRM);
    ELSE show('G3', FALSE, SQLERRM); END IF;
  END;

  -- G4
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    show('G4', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN show('G4', TRUE, SQLERRM);
    ELSE show('G4', FALSE, SQLERRM); END IF;
  END;

  -- G5
  BEGIN
    INSERT INTO enrollments (student_id, course_id) VALUES (1010, 103)
    RETURNING enrollment_id INTO v_g5;
    SELECT enrollment_date, status INTO v_date, v_s
    FROM   enrollments WHERE enrollment_id = v_g5;
    show('G5', TRUNC(v_date) = TRUNC(SYSDATE) AND v_s = 'Active',
         'enrollment ' || v_g5 || ' date ' || TO_CHAR(v_date,'YYYY-MM-DD') || ' status ' || v_s);
  EXCEPTION WHEN OTHERS THEN show('G5', FALSE, SQLERRM);
  END;

  -- G6
  BEGIN
    INSERT INTO enrollments (student_id, course_id) VALUES (1016, 110);
    show('G6', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN show('G6', TRUE, SQLERRM);
    ELSE show('G6', FALSE, SQLERRM); END IF;
  END;

  -- G7
  BEGIN
    SELECT COUNT(*) INTO v_cnt FROM enrollments
    WHERE  student_id = 1049 AND status = 'Active';
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    SELECT COUNT(*) INTO v_cnt2 FROM enrollments
    WHERE  student_id = 1049 AND status = 'Active';
    show('G7', v_cnt = 1 AND v_cnt2 = 0,
         'Active before ' || v_cnt || ', after ' || v_cnt2);
  EXCEPTION WHEN OTHERS THEN show('G7', FALSE, SQLERRM);
  END;

  -- G8
  BEGIN
    INSERT INTO enrollments (student_id, course_id) VALUES (1049, 105);
    show('G8', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN show('G8', TRUE, SQLERRM);
    ELSE show('G8', FALSE, SQLERRM); END IF;
  END;

  -- G9
  BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    show('G9', SQL%ROWCOUNT = 1, SQL%ROWCOUNT || ' course updated');
  EXCEPTION WHEN OTHERS THEN show('G9', FALSE, SQLERRM);
  END;

  -- G10
  BEGIN
    SELECT COUNT(*) INTO v_cnt FROM enrollments WHERE course_id = 115;
    INSERT INTO enrollments (student_id, course_id) VALUES (1020, 115);
    show('G10', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    SELECT COUNT(*) INTO v_cnt2 FROM enrollments WHERE course_id = 115;
    IF SQLCODE = trg_support_pkg.c_err_course_full AND v_cnt = v_cnt2 THEN
      show('G10', TRUE, SQLERRM || ' (insert undone, rows ' || v_cnt2 || ')');
    ELSE show('G10', FALSE, SQLERRM || ' rows ' || v_cnt || '->' || v_cnt2); END IF;
  END;

  -- G11
  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    show('G11', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN show('G11', TRUE, SQLERRM);
    ELSE show('G11', FALSE, SQLERRM); END IF;
  END;

  -- G12
  BEGIN
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5;
    SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = v_g5;
    show('G12', v_score = 87.5 AND v_grade = 'B', 'score ' || v_score || ' grade ' || v_grade);
  EXCEPTION WHEN OTHERS THEN show('G12', FALSE, SQLERRM);
  END;

  -- G13
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    show('G13', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN show('G13', TRUE, SQLERRM);
    ELSE show('G13', FALSE, SQLERRM); END IF;
  END;

  -- G14
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    show('G14', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_grade_change THEN show('G14', TRUE, SQLERRM);
    ELSE show('G14', FALSE, SQLERRM); END IF;
  END;

  -- G15
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    show('G15', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN show('G15', TRUE, SQLERRM);
    ELSE show('G15', FALSE, SQLERRM); END IF;
  END;

  -- G16 (maintenance mode is always switched off again)
  BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    DELETE FROM enrollments WHERE enrollment_id = 75;
    trg_support_pkg.set_maintenance_mode(FALSE);
    show('G16', FALSE, 'no error raised');
  EXCEPTION WHEN OTHERS THEN
    trg_support_pkg.set_maintenance_mode(FALSE);
    IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN show('G16', TRUE, SQLERRM);
    ELSE show('G16', FALSE, SQLERRM); END IF;
  END;

  -- G17
  BEGIN
    SELECT COUNT(CASE WHEN action='I' THEN 1 END),
           COUNT(CASE WHEN action='U' THEN 1 END),
           COUNT(CASE WHEN action='D' THEN 1 END)
    INTO   v_i, v_u, v_d
    FROM   enrollment_audit WHERE changed_at >= v_start;
    show('G17', v_i = 1 AND v_u = 73 AND v_d = 0,
         'I=' || v_i || ', U=' || v_u || ', D=' || v_d);
  EXCEPTION WHEN OTHERS THEN show('G17', FALSE, SQLERRM);
  END;

  -- audit report before the end
  DBMS_OUTPUT.PUT_LINE('---------- report_pkg.audit_report ----------');
  report_pkg.audit_report(v_start);
END;
/

ROLLBACK;

-- G18: prove the data is back (expected 75 / 50 / 35 / 0)
SELECT (SELECT COUNT(*) FROM enrollments)                          AS enrollments,
       (SELECT COUNT(*) FROM students)                             AS students,
       (SELECT max_students FROM courses WHERE course_id = 115)    AS course_115_seats,
       (SELECT COUNT(*) FROM enrollment_audit)                     AS audit_rows
FROM   dual;
