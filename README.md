Setup and baseline
===

phase 0
Reg_constants package
===

phase 1
--Testing the package
SET SERVEROUTPUT ON
BEGIN
    DBMS_OUTPUT.PUT_LINE(reg_constants_pkg.c_grade_a_min);
    DBMS_OUTPUT.PUT_LINE(reg_constants_pkg.c_pass_mark);
    DBMS_OUTPUT.PUT_LINE(reg_constants_pkg.c_tuition_per_credit);
    DBMS_OUTPUT.PUT_LINE(reg_constants_pkg.c_log_enroll);
END;
/

The reason reg_constants_pkg does not need a package body is that it contains declarations but no executable implementation.

phase 2
testing reg util pkg package
 
Test rounding
SELECT reg_util_pkg.round_score(85.3) FROM DUAL;

Test student name (version 2)
SELECT reg_util_pkg.student_name('mugisha', 'prince')
FROM DUAL;

Test student name (version 1)
SELECT reg_util_pkg.student_name(1001)
FROM DUAL;

Test seats left (version 1)
SELECT reg_util_pkg.seats_left(101)
FROM DUAL;

Test seats left (version 2)
SELECT reg_util_pkg.seats_left('CS101')
FROM DUAL;

Test currency formatting
SELECT reg_util_pkg.format_rwf(1500000)
FROM DUAL;
