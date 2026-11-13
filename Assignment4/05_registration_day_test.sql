-- =========================================================
-- phase 5: registration day integration test
-- purpose: i use this script to simulate a registration day and test
-- whether my registrar module works correctly.
--
-- what i test:
-- 1. i test enrollment validation.
-- 2. i test duplicate enrollment prevention.
-- 3. i test course capacity validation.
-- 4. i test student gpa eligibility.
-- 5. i test score validation and rounding.
-- 6. i test letter grade calculation.
-- 7. i test gpa recalculation.
-- 8. i verify the registrar log records.
-- 9. i check whether my functions and procedures are valid.
--
-- transaction:
-- i roll back all test changes at the end so that my
-- original database records remain unchanged.
--
-- business rules:
-- i test rules r1, r2, r3, r4, r5, r6, r7, r8 and r9.
--
-- author: Irakoze Kabera Bruno | ID: 20251SEN296
-- =========================================================

set serveroutput on;

declare
    v_message varchar2(400);
    v_enrollment_id enrollments.enrollment_id%type;
    v_old_gpa number;
    v_new_gpa number;
begin
    -- step 1: i prepare the test conditions.
    -- i suspend student 1049 to test the active-student rule.
    -- i set the maximum capacity of course 115 to 3.

    dbms_output.put_line('--- step 1: test conditions ---');

    update students
       set status = 'Suspended'
     where student_id = 1049;

    update courses
       set max_students = 3
     where course_id = 115;

    -- step 2: i process seven enrollment requests.
    -- i use a cursor for loop to test successful and rejected
    -- enrollment requests through my enrollment procedure.

    dbms_output.put_line('--- step 2: enrollment requests ---');

    for r in (
        select 1010 as student_id, 103 as course_id from dual
        union all
        select 1001, 101 from dual
        union all
        select 1016, 110 from dual
        union all
        select 1049, 104 from dual
        union all
        select 1020, 115 from dual
        union all
        select 9999, 101 from dual
        union all
        select 1030, 999 from dual
    ) loop
        pr_enroll_student(r.student_id, r.course_id, v_message);

        dbms_output.put_line(
            'student ' || r.student_id ||
            ', course ' || r.course_id || ': ' || v_message
        );
    end loop;

    -- step 3: i test score recording.
    -- i first retrieve the enrollment id for student 1010
    -- in course 103 instead of assuming or hardcoding its id.
    -- i then test valid, rounded and invalid scores.

    dbms_output.put_line('--- step 3: scores ---');

    select enrollment_id
      into v_enrollment_id
      from enrollments
     where student_id = 1010
       and course_id = 103;

    pr_record_score(v_enrollment_id, 87.3, v_message);
    dbms_output.put_line('1010 in 103: ' || v_message);

    pr_record_score(3, 91.2, v_message);
    dbms_output.put_line('enrollment 3: ' || v_message);

    pr_record_score(5, 105, v_message);
    dbms_output.put_line('enrollment 5: ' || v_message);

    pr_record_score(9999, 80, v_message);
    dbms_output.put_line('enrollment 9999: ' || v_message);

    -- step 4: i recalculate the gpa for students 1001 and 1010.
    -- i display the old gpa and the newly calculated gpa
    -- so that i can compare the results.

    dbms_output.put_line('--- step 4: gpa ---');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    dbms_output.put_line(
        'student 1001 gpa: ' || v_old_gpa || ' -> ' || v_new_gpa
    );

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    dbms_output.put_line(
        'student 1010 gpa: ' || v_old_gpa || ' -> ' || v_new_gpa
    );

    -- step 5: i generate the course report for computer science.
    -- i use the course report procedure to display the report.

    dbms_output.put_line('--- step 5: computer science report ---');

    pr_course_report('Computer Science');

    -- step 6: i verify the registrar log records.
    -- i group the records by action to see how many records
    -- have been created for each action.
    -- i also check the compilation status of my functions
    -- and procedures.

    dbms_output.put_line('--- step 6: log counts ---');

    for r in (
        select action, count(*) as action_count
          from registrar_log
         group by action
         order by action
    ) loop
        dbms_output.put_line(
            r.action || ': ' || r.action_count
        );
    end loop;

    dbms_output.put_line('--- valid functions and procedures ---');

    for r in (
        select object_name, object_type, status
          from user_objects
         where object_type in ('FUNCTION', 'PROCEDURE')
           and object_name in (
               'FN_LETTER_GRADE',
               'FN_STUDENT_NAME',
               'FN_SEATS_LEFT',
               'FN_STUDENT_AVERAGE',
               'FN_CAN_ENROLL',
               'PR_LOG_ACTION',
               'PR_ROUND_SCORE',
               'PR_ENROLL_STUDENT',
               'PR_RECORD_SCORE',
               'PR_RECALCULATE_GPA',
               'PR_RECALCULATE_ALL_GPAS',
               'PR_COURSE_REPORT'
           )
         order by object_type, object_name
    ) loop
        dbms_output.put_line(
            r.object_type || ' ' ||
            r.object_name || ': ' || r.status
        );
    end loop;

    -- step 7: i roll back the transaction.
    -- i do this to remove the changes made during testing
    -- and preserve the original database records.

    rollback;

    dbms_output.put_line('--- step 7: transaction rolled back ---');
end;
/

-- i check the number of enrollment records remaining
-- after rolling back my test transaction.

select count(*) as enrollments_after_rollback
from enrollments;

-- i check the total registrar log records remaining
-- after rolling back my test transaction.

select count(*) as test_log_rows_after_rollback
from registrar_log;
