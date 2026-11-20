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


Phase 3
===
Testing the registrar package
===

testing the print session procedure
SET SERVEROUTPUT ON
BEGIN
    registrar_pkg.print_session_summary;
END;
/

Testing the reset session
SET SERVEROUTPUT ON
BEGIN
    registrar_pkg.reset_session;
END;
/

Testing the enrolling of a student
SET SERVEROUTPUT ON
DECLARE
    message varchar2(100);
BEGIN
    registrar_pkg.enroll_student(1001, 101, message);
    dbms_output.put_line(message);
END;
/

testing the recoredscore procedure
set SERVEROUTPUT ON
DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.record_score(
        1001,
        87.8,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

The initialization section runs every time the package is laded in the database,
call the same package in the same session willnot trigger the initialization again,it will run again only if a new session is loaded.


Phase 4
===

testing  the credits calculator

SELECT report_pkg.tuition_for_credits(5) AS TUITION
FROM DUAL;

SELECT report_pkg.tuition_for_student(1001) AS TUITION
FROM DUAL;

testing student transcript

set SERVEROUTPUT ON
BEGIN
    report_pkg.student_transcript(1001);
END;
/

Testing the procedures

set SERVEROUTPUT ON
BEGIN
    report_pkg.student_transcript(1001);
END;
/

set SERVEROUTPUT ON
BEGIN
    report_pkg.course_report('Computer Science');
END;
/

set SERVEROUTPUT ON
BEGIN
    report_pkg.course_report;
END;
/

Phase 5
===
rolling back the changes
ROLLBACK;

Checking the enrollment count
SELECT COUNT(*) AS ENROLLMENT_COUNT
FROM ENROLLMENTS;

Checking the log for the changes
SELECT * FROM REGISTRAR_LOG
ORDER BY LOG_ID DESC
FETCH FIRST 10 ROWS ONLY;

checking the final summary session
SET SERVEROUTPUT ON
BEGIN
    registrar_pkg.print_session_summary;
END;
/
The counters didn't go to there initial states because the "ROLLBACK;" only affect the database table's content never the application valiables.