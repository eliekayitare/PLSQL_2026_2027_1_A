SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================
-- TASK D1: Cursor with a parameter and cursor FOR loop (course rosters)
-- Student: AHISHAKIYE Levis | ID: 27972
-- ============================================
DECLARE
  CURSOR c_roster (p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name,
           e.score,
           e.grade
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER BY e.score DESC NULLS LAST;      -- ungraded last

  v_total  NUMBER;
  v_graded NUMBER;
  v_sum    NUMBER;
BEGIN
  FOR c IN (SELECT course_id, course_name FROM courses
            WHERE  course_id IN (101, 103, 110)
            ORDER BY course_id) LOOP
    DBMS_OUTPUT.PUT_LINE('=== ' || c.course_name || ' (course ' || c.course_id || ') ===');
    v_total := 0; v_graded := 0; v_sum := 0;

    FOR r IN c_roster(c.course_id) LOOP
      v_total := v_total + 1;
      IF r.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
      END IF;
      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.full_name, 22) ||
                           RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 12) ||
                           NVL(r.grade, '-'));
    END LOOP;

    IF v_total = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  No students enrolled');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Students: ' || v_total || ' | Graded: ' || v_graded ||
                           ' | Average of graded: ' ||
                           CASE WHEN v_graded > 0
                                THEN TO_CHAR(ROUND(v_sum / v_graded, 1), 'FM990.0')
                                ELSE 'n/a' END);
    END IF;
  END LOOP;
END;
/
