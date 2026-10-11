-- ===========================================
-- TASK A1: SQL Recap
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

-- A1: List students with at least one graded enrollment, showing full
-- name, number of graded courses, average score (1 dp), highest score
-- and a rank by average score, keeping only students averaging 85+.
-- WHERE filters to graded rows before grouping, HAVING filters the
-- averaged groups afterward, and RANK() OVER (...) assigns rank 1 to
-- the highest average, with ties sharing a rank (next rank skips).
SELECT s.first_name || ' ' || s.last_name AS student_name,
       COUNT(e.score) AS graded_courses,
       ROUND(AVG(e.score), 1) AS avg_score,
       MAX(e.score) AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS score_rank
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY score_rank;

-- ===========================================
-- TASK A2: PL/SQL Fundamentals (no cursors)
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_course_code   courses.course_code%TYPE;
  v_credits       courses.credits%TYPE;
  v_max_students  courses.max_students%TYPE;
  v_enrolled      NUMBER;
  v_fill_rate     NUMBER;
  v_demand_label  VARCHAR2(20);

  v_low_count      NUMBER := 0;
  v_moderate_count NUMBER := 0;
  v_high_count     NUMBER := 0;
BEGIN
  FOR v_course_id IN 101..115 LOOP
    SELECT course_code, credits, max_students
    INTO   v_course_code, v_credits, v_max_students
    FROM   courses
    WHERE  course_id = v_course_id;

    SELECT COUNT(*)
    INTO   v_enrolled
    FROM   enrollments
    WHERE  course_id = v_course_id;

    v_fill_rate := ROUND((v_enrolled / v_max_students) * 100, 1);

    CASE
      WHEN v_fill_rate < 20 THEN v_demand_label := 'Low Demand';
      WHEN v_fill_rate < 50 THEN v_demand_label := 'Moderate Demand';
      ELSE v_demand_label := 'High Demand';
    END CASE;

    IF v_demand_label = 'Low Demand' THEN
      v_low_count := v_low_count + 1;
    END IF;

    IF v_demand_label = 'Moderate Demand' THEN
      v_moderate_count := v_moderate_count + 1;
    END IF;

    IF v_demand_label = 'High Demand' THEN
      v_high_count := v_high_count + 1;
    END IF;

    DBMS_OUTPUT.PUT_LINE(v_course_code || ' | Credits: ' || v_credits ||
                          ' | Enrolled: ' || v_enrolled ||
                          ' | Fill Rate: ' || v_fill_rate || '% | ' || v_demand_label);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_moderate_count);
  DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);
END;
/