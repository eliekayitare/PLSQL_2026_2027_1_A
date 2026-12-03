-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), transcript, course report
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg IS
  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript(p_student_id IN NUMBER);
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits,0) * reg_constants_pkg.c_tuition_per_credit;
  END;

  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits),0) INTO v_credits
      FROM enrollments e JOIN courses c ON c.course_id = e.course_id
     WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active;
    RETURN tuition_for_credits(v_credits);
  END;

  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    CURSOR c IS
      SELECT c.course_code, c.course_name, c.credits, e.score, e.grade
        FROM enrollments e JOIN courses c ON c.course_id = e.course_id
       WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active
       ORDER BY c.course_code;
    v_gpa NUMBER; v_credits NUMBER; v_tuition NUMBER;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- transcript for ' ||
      reg_util_pkg.student_name(p_student_id) || ' ---');
    FOR r IN c LOOP
      DBMS_OUTPUT.PUT_LINE(
        RPAD(r.course_code,8) || ' ' || RPAD(r.course_name,30) ||
        ' cr=' || r.credits ||
        ' score=' || NVL(TO_CHAR(r.score),'Not graded') ||
        ' grade=' || NVL(r.grade,'-'));
    END LOOP;
    SELECT NVL(gpa,0) INTO v_gpa FROM students WHERE student_id = p_student_id;
    v_tuition := tuition_for_student(p_student_id);
    SELECT NVL(SUM(c.credits),0) INTO v_credits
      FROM enrollments e JOIN courses c ON c.course_id = e.course_id
     WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active;
    DBMS_OUTPUT.PUT_LINE('GPA: ' || v_gpa || '  Total credits: ' || v_credits ||
                         '  Tuition: ' || reg_util_pkg.format_rwf(v_tuition));
  END;

  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name, department
        FROM courses
       WHERE p_department IS NULL OR department = p_department
       ORDER BY department, course_code;
    CURSOR c_grades (p_course_id NUMBER) IS
      SELECT score FROM enrollments
       WHERE course_id = p_course_id AND status = reg_constants_pkg.c_status_active;
    v_a PLS_INTEGER; v_b PLS_INTEGER; v_c PLS_INTEGER;
    v_d PLS_INTEGER; v_f PLS_INTEGER; v_u PLS_INTEGER;
    v_g VARCHAR2(1);
  BEGIN
    FOR r IN c_courses LOOP
      v_a:=0; v_b:=0; v_c:=0; v_d:=0; v_f:=0; v_u:=0;
      FOR g IN c_grades(r.course_id) LOOP
        IF g.score IS NULL THEN v_u := v_u + 1;
        ELSE
          v_g := reg_util_pkg.letter_grade(g.score);
          CASE v_g
            WHEN 'A' THEN v_a := v_a + 1;
            WHEN 'B' THEN v_b := v_b + 1;
            WHEN 'C' THEN v_c := v_c + 1;
            WHEN 'D' THEN v_d := v_d + 1;
            ELSE          v_f := v_f + 1;
          END CASE;
        END IF;
      END LOOP;
      DBMS_OUTPUT.PUT_LINE(
        RPAD(r.course_code,10) || ' ' || RPAD(r.course_name,30) ||
        ' seats=' || NVL(TO_CHAR(reg_util_pkg.seats_left(r.course_id)),'-') ||
        ' A=' || v_a || ' B=' || v_b || ' C=' || v_c ||
        ' D=' || v_d || ' F=' || v_f || ' ungraded=' || v_u);
    END LOOP;
  END;

END report_pkg;
/