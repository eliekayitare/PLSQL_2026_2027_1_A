SET SERVEROUTPUT ON;

DECLARE
    v_test_start     TIMESTAMP := SYSTIMESTAMP;
    v_cnt            NUMBER;
    v_new_student_id students.student_id%TYPE;
    v_g5_enroll_id   enrollments.enrollment_id%TYPE;
    v_fn             students.first_name%TYPE;
    v_ln             students.last_name%TYPE;
    v_em             students.email%TYPE;
    v_st             students.status%TYPE;
    v_dt             enrollments.enrollment_date%TYPE;
    v_sc             enrollments.score%TYPE;
    v_gr             enrollments.grade%TYPE;
    v_ins            NUMBER;
    v_upd            NUMBER;
    v_del            NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================ STARTING GO-LIVE TEST ================');

    -- G1: Update all non-null scores to recalculate grades
    BEGIN
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_cnt := SQL%ROWCOUNT;

        SELECT COUNT(*)
          INTO v_ins
          FROM enrollments
         WHERE score IS NOT NULL
           AND NVL(grade, 'X') <> CASE
                                      WHEN score >= 90 THEN 'A'
                                      WHEN score >= 80 THEN 'B'
                                      WHEN score >= 70 THEN 'C'
                                      WHEN score >= 60 THEN 'D'
                                      ELSE 'F'
                                  END;

        IF v_cnt = 71 AND v_ins = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G1: PASS (Updated ' || v_cnt || ' rows; 0 mismatches remain)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1: FAIL (Updated ' || v_cnt || ' rows; mismatches = ' || v_ins || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1: FAIL (' || SQLERRM || ')');
    END;

    -- G2: Insert student with mixed case and no status
    BEGIN
        SELECT NVL(MAX(student_id), 1000) + 1 INTO v_new_student_id FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_student_id, 'jane', 'DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
          INTO v_fn, v_ln, v_em, v_st
          FROM students
         WHERE student_id = v_new_student_id;

        IF v_fn = 'Jane' AND v_ln = 'Doe' AND v_em = 'jane.doe@email.com' AND v_st = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G2: PASS (' || v_fn || ' / ' || v_ln || ' / ' || v_em || ' / ' || v_st || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2: FAIL (Stored as ' || v_fn || ' / ' || v_ln || ' / ' || v_em || ' / ' || v_st || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2: FAIL (' || SQLERRM || ')');
    END;

    -- G3: Insert student with invalid email
    BEGIN
        SELECT NVL(MAX(student_id), 1000) + 1 INTO v_new_student_id FROM students;
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_student_id, 'Bad', 'Email', 'jane.doe-at-email');
        DBMS_OUTPUT.PUT_LINE('G3: FAIL (Insert succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- G4: Update student 1001 status to 'Expelled'
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4: FAIL (Update succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- G5: Insert enrollment for student 1010, course 103 with no date or status
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_enroll_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_enroll_id, 1010, 103);

        SELECT enrollment_date, status
          INTO v_dt, v_st
          FROM enrollments
         WHERE enrollment_id = v_g5_enroll_id;

        IF TRUNC(v_dt) = TRUNC(SYSDATE) AND v_st = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G5: PASS (Enrollment ' || v_g5_enroll_id || ' created with date ' || TO_CHAR(v_dt, 'YYYY-MM-DD') || ', status ' || v_st || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5: FAIL (Date=' || v_dt || ', Status=' || v_st || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5: FAIL (' || SQLERRM || ')');
    END;

    -- G6: Insert enrollment for student 1016, course 110 (500-level, low GPA)
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_cnt FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_cnt, 1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6: FAIL (Insert succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- G7: Update student 1049 status to 'Suspended' -> cascades to Dropped
    BEGIN
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

        SELECT COUNT(*)
          INTO v_cnt
          FROM enrollments
         WHERE student_id = 1049
           AND status = 'Dropped';

        IF v_cnt >= 1 THEN
            DBMS_OUTPUT.PUT_LINE('G7: PASS (' || v_cnt || ' enrollment(s) set to Dropped)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G7: FAIL (Dropped count = ' || v_cnt || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7: FAIL (' || SQLERRM || ')');
    END;

    -- G8: Insert enrollment for inactive/suspended student 1049, course 105
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_cnt FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_cnt, 1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8: FAIL (Insert succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- G9: Update course 115 max_students = 3
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G9: PASS (Course 115 max_students set to 3)');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9: FAIL (' || SQLERRM || ')');
    END;

    -- G10: Insert enrollment for student 1020, course 115 (exceeds max_students = 3)
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_cnt FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_cnt, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10: FAIL (Insert succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- G11: Update course 115 max_students = 2 (below 3 Active enrollments)
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11: FAIL (Update succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- G12: Update G5 enrollment score = 87.3 -> rounded to 87.5, grade B
    BEGIN
        UPDATE enrollments
           SET score = 87.3
         WHERE enrollment_id = v_g5_enroll_id;

        SELECT score, grade
          INTO v_sc, v_gr
          FROM enrollments
         WHERE enrollment_id = v_g5_enroll_id;

        IF v_sc = 87.5 AND v_gr = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12: PASS (Score=' || v_sc || ', Grade=' || v_gr || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G12: FAIL (Score=' || v_sc || ', Grade=' || v_gr || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12: FAIL (' || SQLERRM || ')');
    END;

    -- G13: Update enrollment 5 score = 105
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13: FAIL (Update succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- G14: Update enrollment 5 grade = 'A' directly
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14: FAIL (Update succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- G15: Delete course 101 (has enrollments)
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15: FAIL (Delete succeeded unexpectedly)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- G16: Maintenance mode ON -> DELETE enrollment 75 -> Maintenance mode OFF
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DELETE FROM enrollments WHERE enrollment_id = 75;
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('G16: FAIL (Delete succeeded during maintenance mode)');
    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16: PASS (' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16: FAIL (' || SQLERRM || ')');
            END IF;
    END;

    -- G17: Count ENROLLMENT_AUDIT rows by action for this run
    SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
           COUNT(CASE WHEN action = 'U' THEN 1 END),
           COUNT(CASE WHEN action = 'D' THEN 1 END)
      INTO v_ins, v_upd, v_del
      FROM enrollment_audit
     WHERE changed_at >= v_test_start;

    DBMS_OUTPUT.PUT_LINE('G17: Audit counts -> I=' || v_ins || ', U=' || v_upd || ', D=' || v_del);

    -- Print the Audit Report before rolling back
    report_pkg.audit_report(v_test_start);

    -- G18: Rollback all test modifications and verify original database state
    ROLLBACK;

    SELECT COUNT(*) INTO v_ins FROM enrollments;
    SELECT COUNT(*) INTO v_upd FROM students;
    SELECT max_students INTO v_sc FROM courses WHERE course_id = 115;
    SELECT COUNT(*) INTO v_del FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE(
        'G18: Post-ROLLBACK -> Enrollments=' || v_ins ||
        ', Students=' || v_upd ||
        ', Course 115 max_students=' || v_sc ||
        ', Audit rows=' || v_del
    );
END;
/