-- ===========================================
-- package : reg_constants_pkg
-- purpose : shared registrar constants for grades, scores, GPA, and statuses
-- rules   : r4–r10
-- public  : all constants
-- author  : David Iyera
-- id      : 28055
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- Score thresholds for letter grades (rule r6)
    c_grade_a         CONSTANT NUMBER       := 90;
    c_grade_b         CONSTANT NUMBER       := 80;
    c_grade_c         CONSTANT NUMBER       := 70;
    c_grade_d         CONSTANT NUMBER       := 60;

    -- Valid score range (rule r5)
    c_score_min       CONSTANT NUMBER       := 0;
    c_score_max       CONSTANT NUMBER       := 100;
    c_rounding_step   CONSTANT NUMBER       := 0.5;

    -- GPA formula constants (rule r7)
    c_gpa_divisor     CONSTANT NUMBER       := 25;
    c_gpa_max         CONSTANT NUMBER       := 4.00;
    c_gpa_500_min     CONSTANT NUMBER       := 3.0;   -- 500-level prerequisite (rule r4)

    -- Status literals so procedures never hardcode strings
    c_student_active      CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active   CONSTANT VARCHAR2(20) := 'Active';

    -- Log action codes (rule r8)
    c_log_enroll          CONSTANT VARCHAR2(30) := 'enroll';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'enroll_rejected';
    c_log_score           CONSTANT VARCHAR2(30) := 'score';
    c_log_score_rejected  CONSTANT VARCHAR2(30) := 'score_rejected';
    c_log_gpa_update      CONSTANT VARCHAR2(30) := 'gpa_update';
END reg_constants_pkg;
/

-- Smoke test: print a few constants
BEGIN
    DBMS_OUTPUT.PUT_LINE('Grade A >= ' || reg_constants_pkg.c_grade_a);
    DBMS_OUTPUT.PUT_LINE('GPA divisor = ' || reg_constants_pkg.c_gpa_divisor);
    DBMS_OUTPUT.PUT_LINE('500-level min GPA = ' || reg_constants_pkg.c_gpa_500_min);
END;
/
