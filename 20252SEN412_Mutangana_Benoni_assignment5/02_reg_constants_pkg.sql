-- PACKAGE: reg_constants_pkg
-- Purpose: shared business constants R1-R10
-- Public: all constants below
-- Author: [Your name and ID]
CREATE OR REPLACE PACKAGE reg_constants_pkg IS
 c_grade_a_min CONSTANT NUMBER := 90;
 c_grade_b_min CONSTANT NUMBER := 80;
 c_grade_c_min CONSTANT NUMBER := 70;
 c_grade_d_min CONSTANT NUMBER := 60;
 c_pass_mark CONSTANT NUMBER := 60;
 c_score_min CONSTANT NUMBER := 0;
 c_score_max CONSTANT NUMBER := 100;
 c_score_step CONSTANT NUMBER := 0.5;
 c_gpa_divisor CONSTANT NUMBER := 25;
 c_gpa_max CONSTANT NUMBER := 4;
 c_gpa_scale CONSTANT NUMBER := 2;
 c_level_senior CONSTANT NUMBER := 500;
 c_min_gpa_senior CONSTANT NUMBER := 3;
 c_tuition_per_credit CONSTANT NUMBER := 150000;
 c_grade_a CONSTANT VARCHAR2(40) := 'A';
 c_grade_b CONSTANT VARCHAR2(40) := 'B';
 c_grade_c CONSTANT VARCHAR2(40) := 'C';
 c_grade_d CONSTANT VARCHAR2(40) := 'D';
 c_grade_f CONSTANT VARCHAR2(40) := 'F';
 c_currency_code CONSTANT VARCHAR2(40) := 'RWF';
 c_status_active CONSTANT VARCHAR2(40) := 'Active';
 c_ok CONSTANT VARCHAR2(40) := 'OK';
 c_reason_no_student CONSTANT VARCHAR2(40) := 'STUDENT NOT FOUND';
 c_reason_not_active CONSTANT VARCHAR2(40) := 'STUDENT NOT ACTIVE';
 c_reason_no_course CONSTANT VARCHAR2(40) := 'COURSE NOT FOUND';
 c_reason_duplicate CONSTANT VARCHAR2(40) := 'ALREADY ENROLLED';
 c_reason_course_full CONSTANT VARCHAR2(40) := 'COURSE FULL';
 c_reason_gpa_too_low CONSTANT VARCHAR2(40) := 'GPA TOO LOW';
 c_action_enroll CONSTANT VARCHAR2(40) := 'ENROLL';
 c_action_enroll_rejected CONSTANT VARCHAR2(40) := 'ENROLL_REJECTED';
 c_action_score CONSTANT VARCHAR2(40) := 'SCORE';
 c_action_score_rejected CONSTANT VARCHAR2(40) := 'SCORE_REJECTED';
 c_action_gpa_update CONSTANT VARCHAR2(40) := 'GPA_UPDATE';
END reg_constants_pkg;
/
SHOW ERRORS
