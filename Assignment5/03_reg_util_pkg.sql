-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only helper functions (usable inside SELECT)
-- Public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg IS

  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

  FUNCTION round_score  (p_score IN NUMBER) RETURN NUMBER;

  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2;

  FUNCTION seats_left   (p_course_id   IN NUMBER)   RETURN NUMBER;
  FUNCTION seats_left   (p_course_code IN VARCHAR2) RETURN NUMBER;

  FUNCTION format_rwf   (p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

  -- -------------------------------------------------------------------
  -- OVERLOADING: how Oracle chooses the version
  -- At compile time Oracle compares the call with each declaration by the
  -- NUMBER of arguments and the DATATYPE of each argument:
  --   student_name(1010)         -> one NUMBER           -> version 1
  --   student_name('jo','doe')   -> two VARCHAR2         -> version 2
  --   seats_left(103)            -> NUMBER               -> version 1
  --   seats_left('CS202')        -> VARCHAR2             -> version 2
  -- Two versions that both take ONE NUMBER parameter would have identical
  -- signatures: Oracle could not tell which one a call means, so the call
  -- fails with PLS-00307 (too many declarations match). Only the parameter
  -- names differ, and names are not used to choose a version when the call
  -- is positional.
  -- -------------------------------------------------------------------

  -- -------------------------------------------------------------------
  -- letter_grade : letter grade from a score (R6); NULL for NULL score
  -- -------------------------------------------------------------------
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_score IS NULL                              THEN NULL
             WHEN p_score >= reg_constants_pkg.c_grade_a_min   THEN 'A'
             WHEN p_score >= reg_constants_pkg.c_grade_b_min   THEN 'B'
             WHEN p_score >= reg_constants_pkg.c_grade_c_min   THEN 'C'
             WHEN p_score >= reg_constants_pkg.c_grade_d_min   THEN 'D'
             ELSE 'F'
           END;
  END letter_grade;

  -- -------------------------------------------------------------------
  -- round_score : round to the nearest step, 0.5 (R5)
  -- -------------------------------------------------------------------
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
           * reg_constants_pkg.c_score_step;
  END round_score;

  -- -------------------------------------------------------------------
  -- student_name (version 1) : name from the student id
  -- -------------------------------------------------------------------
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
    v_name VARCHAR2(200);
  BEGIN
    SELECT first_name || ' ' || last_name
    INTO   v_name
    FROM   students
    WHERE  student_id = p_student_id;
    RETURN v_name;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'Unknown student';
  END student_name;

  -- -------------------------------------------------------------------
  -- student_name (version 2) : name from its two parts, trimmed, proper case
  -- -------------------------------------------------------------------
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
  END student_name;

  -- -------------------------------------------------------------------
  -- seats_left (version 1) : max_students - Active enrollments
  -- NULL if the course does not exist
  -- -------------------------------------------------------------------
  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
  BEGIN
    SELECT max_students INTO v_max
    FROM   courses
    WHERE  course_id = p_course_id;

    SELECT COUNT(*) INTO v_active
    FROM   enrollments
    WHERE  course_id = p_course_id
    AND    status    = reg_constants_pkg.c_enrollment_active;

    RETURN v_max - v_active;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -------------------------------------------------------------------
  -- seats_left (version 2) : same, found by course code.
  -- Finds the id, then calls version 1 so the calculation exists once.
  -- -------------------------------------------------------------------
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id INTO v_course_id
    FROM   courses
    WHERE  course_code = p_course_code;

    RETURN seats_left(v_course_id);       -- calls the NUMBER version
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -------------------------------------------------------------------
  -- format_rwf : 1500000 -> 'RWF 1,500,000'
  -- -------------------------------------------------------------------
  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_amount IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,999');
  END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE reg_util_pkg
SHOW ERRORS PACKAGE BODY reg_util_pkg

-- ---------------------------------------------------------------------
-- Test 1: every function called inside ONE SELECT on real rows
-- ---------------------------------------------------------------------
SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id)               AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)  AS name_by_parts,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id)                  AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                AS seats_by_code,
       e.score,
       reg_util_pkg.round_score(e.score)                     AS rounded,
       reg_util_pkg.letter_grade(e.score)                    AS grade,
       reg_util_pkg.format_rwf(c.credits * 150000)           AS cost
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.enrollment_id <= 10
ORDER  BY e.enrollment_id;

-- ---------------------------------------------------------------------
-- Test 2: edge cases
-- ---------------------------------------------------------------------
SELECT reg_util_pkg.letter_grade(NULL)             AS null_grade,
       reg_util_pkg.letter_grade(90)               AS g90,
       reg_util_pkg.letter_grade(89.5)             AS g895,
       reg_util_pkg.letter_grade(59.5)             AS g595,
       reg_util_pkg.round_score(87.3)              AS r873,
       reg_util_pkg.round_score(87.2)              AS r872,
       reg_util_pkg.student_name(9999)             AS unknown_student,
       reg_util_pkg.student_name('  jane ', ' DOE') AS built_name,
       reg_util_pkg.seats_left(9999)               AS missing_id,
       reg_util_pkg.seats_left('XX999')            AS missing_code,
       reg_util_pkg.format_rwf(1500000)            AS rwf
FROM   dual;
