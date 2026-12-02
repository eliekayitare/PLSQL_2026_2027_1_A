-- =====================================================================
-- FILE   : 06_go_live_test.sql   (Phase 5)
-- Project: INSY 8311 - Assignment 6 - Guarding the Registrar Data
-- Author : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- Plain SQL only (INSERT / UPDATE / DELETE), no registrar_pkg procedures.
-- One transaction: G1..G17, audit_report, ROLLBACK, then G18 proof.
-- Run the whole file with F5. Nothing is committed.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

DECLARE
  v_start        TIMESTAMP := SYSTIMESTAMP;
  v_enr_before   NUMBER;
  v_stu_before   NUMBER;
  v_aud_before   NUMBER;
  v_max115_before courses.max_students%TYPE;
  v_scored       NUMBER;
  v_new_sid      NUMBER;
  v_g5           NUMBER;
  v_rows         NUMBER;
  v_mis_before   NUMBER;
  v_mis_after    NUMBER;
  v_act_before   NUMBER;
  v_act_after    NUMBER;
  v_count        NUMBER;
  v_text         VARCHAR2(200);
  v_date         DATE;
  v_status       VARCHAR2(20);
  v_score        NUMBER;
  v_grade        VARCHAR2(2);
  v_i            NUMBER;
  v_u            NUMBER;
  v_d            NUMBER;

  FUNCTION first_line (p_msg IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTR(p_msg, 1, INSTR(p_msg || CHR(10), CHR(10)) - 1);
  END first_line;

  PROCEDURE out (p_line IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_line);
  END out;

BEGIN
  -- ---- starting state (for G18) ----
  SELECT COUNT(*) INTO v_enr_before FROM enrollments;
  SELECT COUNT(*) INTO v_stu_before FROM students;
  SELECT COUNT(*) INTO v_aud_before FROM enrollment_audit;
  SELECT max_students INTO v_max115_before FROM courses WHERE course_id = 115;
  SELECT COUNT(*) INTO v_scored FROM enrollments WHERE score IS NOT NULL;
  out('BEFORE: enrollments=' || v_enr_before || ', students=' || v_stu_before ||
      ', scored=' || v_scored || ', audit rows=' || v_aud_before ||
      ', max_students of course 115=' || v_max115_before);

  -- =================== G1 ===================
  SELECT COUNT(*) INTO v_mis_before
  FROM   enrollments
  WHERE  score IS NOT NULL
  AND    NVL(grade, '~') <> CASE WHEN score >= 90 THEN 'A' WHEN score >= 80 THEN 'B'
                                 WHEN score >= 70 THEN 'C' WHEN score >= 60 THEN 'D' ELSE 'F' END;
  BEGIN
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    v_rows := SQL%ROWCOUNT;
    SELECT COUNT(*) INTO v_mis_after
    FROM   enrollments
    WHERE  score IS NOT NULL
    AND    NVL(grade, '~') <> CASE WHEN score >= 90 THEN 'A' WHEN score >= 80 THEN 'B'
                                   WHEN score >= 70 THEN 'C' WHEN score >= 60 THEN 'D' ELSE 'F' END;
    out('G1  ' || CASE WHEN v_mis_after = 0 THEN 'PASS' ELSE 'FAIL' END ||
        ' - ' || v_rows || ' rows updated (scored rows: ' || v_scored || '); grade mismatches ' ||
        v_mis_before || ' -> ' || v_mis_after);
  EXCEPTION WHEN OTHERS THEN
    out('G1  FAIL: ' || first_line(SQLERRM));
  END;

  -- =================== G2 ===================
  SELECT MAX(student_id) + 1 INTO v_new_sid FROM students;
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_new_sid, ' jane ', ' DOE', 'Jane.Doe@Email.com');
    SELECT first_name || ' / ' || last_name || ' / ' || email || ' / ' || status
    INTO   v_text FROM students WHERE student_id = v_new_sid;
    out('G2  ' || CASE WHEN v_text = 'Jane / Doe / jane.doe@email.com / Active' THEN 'PASS' ELSE 'FAIL' END ||
        ' - stored: ' || v_text);
  EXCEPTION WHEN OTHERS THEN
    out('G2  FAIL: ' || first_line(SQLERRM));
  END;

  -- =================== G3 ===================
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_new_sid + 1, 'Bad', 'Mail', 'jane.doe-at-email');
    out('G3  FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
      out('G3  PASS - ' || first_line(SQLERRM));
    ELSE
      out('G3  FAIL: ' || first_line(SQLERRM));
    END IF;
  END;

  -- =================== G4 ===================
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    out('G4  FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
      out('G4  PASS - ' || first_line(SQLERRM));
    ELSE
      out('G4  FAIL: ' || first_line(SQLERRM));
    END IF;
  END;

  -- =================== G5 ===================
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1010, 103);
    SELECT enrollment_id, enrollment_date, status
    INTO   v_g5, v_date, v_status
    FROM   enrollments WHERE student_id = 1010 AND course_id = 103;
    out('G5  ' || CASE WHEN TRUNC(v_date) = TRUNC(SYSDATE) AND v_status = 'Active' THEN 'PASS' ELSE 'FAIL' END ||
        ' - enrollment ' || v_g5 || ', date ' || TO_CHAR(v_date, 'YYYY-MM-DD') || ', status ' || v_status);
  EXCEPTION WHEN OTHERS THEN
    out('G5  FAIL: ' || first_line(SQLERRM));
  END;

  -- =================== G6 ===================
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1016, 110);
    out('G6  FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
      out('G6  PASS - ' || first_line(SQLERRM));
    ELSE
      out('G6  FAIL: ' || first_line(SQLERRM));
    END IF;
  END;

  -- =================== G7 ===================
  BEGIN
    SELECT COUNT(*) INTO v_act_before FROM enrollments WHERE student_id = 1049 AND status = 'Active';
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    SELECT COUNT(*) INTO v_act_after  FROM enrollments WHERE student_id = 1049 AND status = 'Active';
    out('G7  ' || CASE WHEN v_act_after = 0 THEN 'PASS' ELSE 'FAIL' END ||
        ' - ' || (v_act_before - v_act_after) || ' enrollment(s) set to Dropped (Active ' ||
        v_act_before || ' -> ' || v_act_after || ')');
  EXCEPTION WHEN OTHERS THEN
    out('G7  FAIL: ' || first_line(SQLERRM));
  END;

  -- =================== G8 ===================
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1049, 105);
    out('G8  FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
      out('G8  PASS - ' || first_line(SQLERRM));
    ELSE
      out('G8  FAIL: ' || first_line(SQLERRM));
    END IF;
  END;

  -- =================== G9 ===================
  BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    SELECT COUNT(*) INTO v_count FROM enrollments WHERE course_id = 115 AND status = 'Active';
    out('G9  PASS - allowed; course 115 has ' || v_count || ' Active enrollment(s), max_students = 3');
  EXCEPTION WHEN OTHERS THEN
    out('G9  FAIL: ' || first_line(SQLERRM));
  END;

  -- =================== G10 ===================
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1020, 115);
    out('G10 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id = 1020 AND course_id = 115;
    IF SQLCODE = trg_support_pkg.c_err_course_full AND v_count = 0 THEN
      out('G10 PASS - ' || first_line(SQLERRM) || ' (insert undone)');
    ELSE
      out('G10 FAIL: ' || first_line(SQLERRM) || ' (rows of 1020 in 115: ' || v_count || ')');
    END IF;
  END;

  -- =================== G11 ===================
  BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    out('G11 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
      out('G11 PASS - ' || first_line(SQLERRM));
    ELSE
      out('G11 FAIL: ' || first_line(SQLERRM));
    END IF;
  END;

  -- =================== G12 ===================
  BEGIN
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5;
    SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = v_g5;
    out('G12 ' || CASE WHEN v_score = 87.5 AND v_grade = 'B' THEN 'PASS' ELSE 'FAIL' END ||
        ' - stored ' || v_score || ', grade ' || v_grade);
  EXCEPTION WHEN OTHERS THEN
    out('G12 FAIL: ' || first_line(SQLERRM));
  END;

  -- =================== G13 ===================
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    out('G13 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
      out('G13 PASS - ' || first_line(SQLERRM));
    ELSE
      out('G13 FAIL: ' || first_line(SQLERRM));
    END IF;
  END;

  -- =================== G14 ===================
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    out('G14 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
      out('G14 PASS - ' || first_line(SQLERRM));
    ELSE
      out('G14 FAIL: ' || first_line(SQLERRM));
    END IF;
  END;

  -- =================== G15 ===================
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    out('G15 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
      out('G15 PASS - ' || first_line(SQLERRM));
    ELSE
      out('G15 FAIL: ' || first_line(SQLERRM));
    END IF;
  END;

  -- =================== G16 ===================
  -- The statement-level trigger fires even if enrollment 75 matches no row.
  BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    DELETE FROM enrollments WHERE enrollment_id = 75;
    trg_support_pkg.set_maintenance_mode(FALSE);
    out('G16 FAIL: no error raised');
  EXCEPTION WHEN OTHERS THEN
    trg_support_pkg.set_maintenance_mode(FALSE);
    IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
      out('G16 PASS - ' || first_line(SQLERRM));
    ELSE
      out('G16 FAIL: ' || first_line(SQLERRM));
    END IF;
  END;

  -- =================== G17 ===================
  SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
         COUNT(CASE WHEN action = 'U' THEN 1 END),
         COUNT(CASE WHEN action = 'D' THEN 1 END)
  INTO   v_i, v_u, v_d
  FROM   enrollment_audit
  WHERE  changed_at >= v_start;
  out('G17 audit rows for this run: I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d ||
      '  (handout: I=1, U=73, D=0; expected on my data: I=1, U=' || (v_scored + 2) || ', D=0)');

  -- ---- audit report before the end ----
  report_pkg.audit_report(v_start);

  -- ---- ROLLBACK, then G18 ----
  ROLLBACK;
  out('--- ROLLBACK done ---');

  SELECT COUNT(*) INTO v_count FROM enrollments;
  out('G18 enrollments: before ' || v_enr_before || ', after ' || v_count ||
      CASE WHEN v_count = v_enr_before THEN ' - RESTORED' ELSE ' - NOT RESTORED' END);
  SELECT COUNT(*) INTO v_count FROM students;
  out('G18 students: before ' || v_stu_before || ', after ' || v_count ||
      CASE WHEN v_count = v_stu_before THEN ' - RESTORED' ELSE ' - NOT RESTORED' END);
  SELECT max_students INTO v_count FROM courses WHERE course_id = 115;
  out('G18 course 115 max_students: before ' || v_max115_before || ', after ' || v_count ||
      CASE WHEN v_count = v_max115_before THEN ' - RESTORED' ELSE ' - NOT RESTORED' END);
  SELECT COUNT(*) INTO v_count FROM enrollment_audit;
  out('G18 audit rows: before ' || v_aud_before || ', after ' || v_count ||
      CASE WHEN v_count = v_aud_before THEN ' - NO TEST ROWS' ELSE ' - TEST ROWS REMAIN' END);
END;
/

-- ---------------------------------------------------------------------
-- G18 proof in plain SQL (screenshot this)
-- ---------------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM enrollments)                          AS enrollments,
       (SELECT COUNT(*) FROM students)                             AS students,
       (SELECT max_students FROM courses WHERE course_id = 115)    AS max_students_115,
       (SELECT COUNT(*) FROM enrollment_audit)                     AS audit_rows,
       (SELECT COUNT(*) FROM students WHERE LOWER(email) = 'jane.doe@email.com') AS jane_rows
FROM   dual;