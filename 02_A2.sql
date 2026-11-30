SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================
-- TASK A2: Fundamentals without cursors (numeric FOR loop, SELECT INTO)
-- Student: AHISHAKIYE Levis | ID: 27972
-- ============================================
-- The loop runs one SELECT INTO for the course and one for the enrollment count
-- per course id: 15 courses means 30 queries. "Enrolled" counts every
-- enrollment row of the course. CASE gives the label, IF keeps the counts.
DECLARE
  v_code     courses.course_code%TYPE;
  v_credits  courses.credits%TYPE;
  v_max      courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_fill     NUMBER;
  v_label    VARCHAR2(20);
  v_low      NUMBER := 0;
  v_moderate NUMBER := 0;
  v_high     NUMBER := 0;
BEGIN
  FOR v_id IN 101 .. 115 LOOP
    BEGIN
      SELECT course_code, credits, max_students
      INTO   v_code, v_credits, v_max
      FROM   courses WHERE course_id = v_id;

      SELECT COUNT(*) INTO v_enrolled
      FROM   enrollments WHERE course_id = v_id;

      v_fill := v_enrolled / v_max * 100;           -- not rounded: used by CASE
      v_label := CASE
                   WHEN v_fill < 20 THEN 'Low Demand'
                   WHEN v_fill < 50 THEN 'Moderate Demand'
                   ELSE                  'High Demand'
                 END;

      IF v_label = 'Low Demand' THEN
        v_low := v_low + 1;
      ELSIF v_label = 'Moderate Demand' THEN
        v_moderate := v_moderate + 1;
      ELSE
        v_high := v_high + 1;
      END IF;

      DBMS_OUTPUT.PUT_LINE(RPAD(v_code, 8) || v_credits || ' credits | Enrolled: ' ||
                           LPAD(v_enrolled, 2) || '/' || v_max ||
                           ' | Fill rate: ' || TO_CHAR(ROUND(v_fill, 1), 'FM990.0') ||
                           '% | ' || v_label);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course ' || v_id || ' does not exist');
    END;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low || ' | Moderate Demand: ' ||
                       v_moderate || ' | High Demand: ' || v_high);
END;
/
