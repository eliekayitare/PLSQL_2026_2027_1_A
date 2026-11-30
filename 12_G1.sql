SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================
-- TASK G1: Computer Science course performance report
-- Student: AHISHAKIYE Levis | ID: 27972
-- ============================================
-- Outer explicit cursor (OPEN, FETCH, CLOSE) over the Computer Science courses.
-- Inner cursor with a parameter, processed with a cursor FOR loop. Every figure
-- (count, min, max, average, below-average names) is computed inside the loops:
-- the scores are kept in a collection, then compared with the course average.
DECLARE
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM   courses
    WHERE  department = 'Computer Science'
    ORDER BY course_code;

  CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name, e.score
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id;

  TYPE t_names  IS TABLE OF VARCHAR2(101) INDEX BY PLS_INTEGER;
  TYPE t_scores IS TABLE OF NUMBER        INDEX BY PLS_INTEGER;

  v_course   c_courses%ROWTYPE;
  v_names    t_names;
  v_scores   t_scores;
  v_enrolled NUMBER;
  v_graded   NUMBER;
  v_sum      NUMBER;
  v_min      NUMBER;
  v_max      NUMBER;
  v_avg      NUMBER;
  v_label    VARCHAR2(20);
  v_below    NUMBER;

  s_courses  NUMBER := 0;          -- summary
  s_below    NUMBER := 0;
  s_best_avg NUMBER;
  s_best_course VARCHAR2(60);
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== COMPUTER SCIENCE COURSE PERFORMANCE REPORT =====');
  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    v_names.DELETE; v_scores.DELETE;
    v_enrolled := 0; v_graded := 0; v_sum := 0; v_min := NULL; v_max := NULL;

    FOR r IN c_enr(v_course.course_id) LOOP
      v_enrolled := v_enrolled + 1;
      IF r.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
        v_names(v_graded)  := r.full_name;
        v_scores(v_graded) := r.score;
        IF v_min IS NULL OR r.score < v_min THEN v_min := r.score; END IF;
        IF v_max IS NULL OR r.score > v_max THEN v_max := r.score; END IF;
      END IF;
    END LOOP;

    IF v_graded > 0 THEN
      v_avg := v_sum / v_graded;
    ELSE
      v_avg := NULL;
    END IF;

    v_label := CASE
                 WHEN v_avg IS NULL THEN 'No results yet'
                 WHEN v_avg >= 85   THEN 'Strong'
                 WHEN v_avg >= 75   THEN 'Satisfactory'
                 ELSE                    'Needs Attention'
               END;

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name ||
                         ' | Instructor: ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('  Enrolled: ' || v_enrolled || '/' || v_course.max_students ||
                         ' | Graded: ' || v_graded);
    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Min: ' || v_min || ' | Max: ' || v_max ||
                           ' | Average: ' || TO_CHAR(ROUND(v_avg, 2), 'FM990.00'));
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Min: n/a | Max: n/a | Average: n/a');
    END IF;
    DBMS_OUTPUT.PUT_LINE('  Label: ' || v_label);

    -- students below the course average
    v_below := 0;
    FOR i IN 1 .. v_graded LOOP
      IF v_scores(i) < v_avg THEN
        v_below := v_below + 1;
        DBMS_OUTPUT.PUT_LINE('  Below average: ' || v_names(i) || ' (' || v_scores(i) || ')');
      END IF;
    END LOOP;
    IF v_below = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Below average: none');
    END IF;

    s_courses := s_courses + 1;
    s_below   := s_below + v_below;
    IF v_avg IS NOT NULL AND (s_best_avg IS NULL OR v_avg > s_best_avg) THEN
      s_best_avg    := v_avg;
      s_best_course := v_course.course_code || ' - ' || v_course.course_name;
    END IF;
  END LOOP;
  CLOSE c_courses;

  DBMS_OUTPUT.PUT_LINE('===== SUMMARY =====');
  DBMS_OUTPUT.PUT_LINE('Courses processed          : ' || s_courses);
  DBMS_OUTPUT.PUT_LINE('Highest average            : ' || NVL(s_best_course, 'n/a') ||
                       CASE WHEN s_best_avg IS NOT NULL
                            THEN ' (' || TO_CHAR(ROUND(s_best_avg, 2), 'FM990.00') || ')' END);
  DBMS_OUTPUT.PUT_LINE('Below-average students     : ' || s_below);
EXCEPTION
  WHEN OTHERS THEN
    IF c_courses%ISOPEN THEN CLOSE c_courses; END IF;
    RAISE;
END;
/
