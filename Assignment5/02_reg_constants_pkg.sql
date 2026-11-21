---PHASE1
---=========================================== 
-- PACKAGE : reg_constants_pkg
--- Purpose: Store fixed registrar values,score(0-100)
-- Author  : Gashemeza James | ID: 20252SEN062
-- =========================================== 

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    c_grade_a CONSTANT NUMBER := 90;
    c_grade_b CONSTANT NUMBER := 80;
    c_grade_c CONSTANT NUMBER := 70;
    c_grade_d CONSTANT NUMBER := 60;
    c_pass_mark CONSTANT NUMBER := 60;
    
    c_min_score CONSTANT NUMBER := 0;
    c_max_score CONSTANT NUMBER := 100;
    c_rounding_step CONSTANT NUMBER := 0.5;

    c_gpa_divisor CONSTANT NUMBER := 25;
    c_max_gpa CONSTANT NUMBER := 4;
    c_min_gpa_500 CONSTANT NUMBER := 3.0;

    c_tuition_per_credit CONSTANT NUMBER := 150000;

    c_student_active CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active CONSTANT VARCHAR2(20) := 'Active';

    c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

 --Test the package:
 SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG';



