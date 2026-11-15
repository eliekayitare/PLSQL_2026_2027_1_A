-- assignment 4: phase 4 registration day integration test
-- reconstructed test harness: compare with the original successful T1-T11 script
-- all data changes are rolled back; run with f5 in oracle sql developer

SET SERVEROUTPUT ON;

select count(*) as enrollments_before from enrollments;
select count(*) as logs_before from registrar_log;

declare
    v_message varchar2(400);
    v_student_id students.student_id%type;
    v_course_id courses.course_id%type;
    v_enrollment_id enrollments.enrollment_id%type;
    v_other_enrollment_id enrollments.enrollment_id%type;
    v_low_student students.student_id%type;
    v_advanced_course courses.course_id%type;
    v_inactive_student students.student_id%type;
    v_full_course courses.course_id%type;
    v_missing_student number;
    v_missing_course number;
    v_missing_enrollment number;
    v_old_gpa number;
    v_new_gpa number;
    v_start_log_id number;
    v_new_logs number;
    v_start_enrollments number;
    v_log_count number;
    v_status varchar2(100);
begin
    select nvl(max(log_id), 0) into v_start_log_id from registrar_log;
    select count(*) into v_start_enrollments from enrollments;
    dbms_output.put_line('REGISTRATION DAY TESTS');

    -- t1: find eligible student/course combination automatically
    begin
        select student_id, course_id into v_student_id, v_course_id
        from (
            select s.student_id, c.course_id
            from students s cross join courses c
            order by s.student_id, c.course_id
        )
        where fn_can_enroll(student_id, course_id) = 'OK'
          and rownum = 1;
    exception when no_data_found then
        raise_application_error(-20001, 'No eligible student/course pair for T1');
    end;

    pr_enroll_student(v_student_id, v_course_id, v_message);
    dbms_output.put_line('T1: ' || v_message);

    -- t2: repeat the same enrollment
    pr_enroll_student(v_student_id, v_course_id, v_message);
    dbms_output.put_line('T2: ' || v_message);

    -- t3: find an existing low-gpa student & 500-level course
    begin
        select student_id, course_id into v_low_student, v_advanced_course
        from (
            select s.student_id, c.course_id
            from students s cross join courses c
            where c.course_code like '%5__'
            order by s.student_id, c.course_id
        )
        where fn_can_enroll(student_id, course_id) = 'GPA TOO LOW'
          and rownum = 1;
        pr_enroll_student(v_low_student, v_advanced_course, v_message);
        dbms_output.put_line('T3: ' || v_message);
    exception when no_data_found then
        dbms_output.put_line('T3: skipped - no GPA TOO LOW case in current data');
    end;

    -- t4: temporary make an active student inactive
    select min(student_id) into v_inactive_student
    from students where student_id <> v_student_id and status = 'Active';
    if v_inactive_student is not null then
        update students set status = 'Inactive'
        where student_id = v_inactive_student;
        pr_enroll_student(v_inactive_student, v_course_id, v_message);
        dbms_output.put_line('T4: ' || v_message);
        update students set status = 'Active'
        where student_id = v_inactive_student;
    end if;

    -- t5: temporary set course capacity to its active enrollment count
    select course_id into v_full_course
    from (select course_id from courses order by course_id)
    where rownum = 1;
    update courses set max_students = (
        select count(*) from enrollments
        where course_id = v_full_course and status = 'Active'
    ) where course_id = v_full_course;
    begin
        select student_id into v_low_student
        from (select student_id from students order by student_id)
        where fn_can_enroll(student_id, v_full_course) = 'COURSE FULL'
          and rownum = 1;
        pr_enroll_student(v_low_student, v_full_course, v_message);
        dbms_output.put_line('T5: ' || v_message);
    exception when no_data_found then
        dbms_output.put_line('T5: skipped - no COURSE FULL case available');
    end;
    -- t6andt7: nonexisting identifiers
    select nvl(max(student_id), 0) + 10000 into v_missing_student from students;
    select nvl(max(course_id), 0) + 10000 into v_missing_course from courses;
    pr_enroll_student(v_missing_student, v_course_id, v_message);
    dbms_output.put_line('T6: ' || v_message);
    pr_enroll_student(v_student_id, v_missing_course, v_message);
    dbms_output.put_line('T7: ' || v_message);

    -- t8andt9: valid score entries
    select max(enrollment_id) into v_enrollment_id
    from enrollments where student_id = v_student_id and course_id = v_course_id;
    pr_record_score(v_enrollment_id, 87.6, v_message);
    dbms_output.put_line('T8: ' || v_message);

    select min(enrollment_id) into v_other_enrollment_id
    from enrollments where enrollment_id <> v_enrollment_id;
    pr_record_score(v_other_enrollment_id, 91.2, v_message);
    dbms_output.put_line('T9: ' || v_message);

    -- t10 and t11: invalid score and nonexisting enrollment
    pr_record_score(v_enrollment_id, 105, v_message);
    dbms_output.put_line('T10: ' || v_message);
    select nvl(max(enrollment_id), 0) + 10000
    into v_missing_enrollment from enrollments;
    pr_record_score(v_missing_enrollment, 80, v_message);
    dbms_output.put_line('T11: ' || v_message);

    pr_recalculate_gpa(v_student_id, v_old_gpa, v_new_gpa);
    dbms_output.put_line('Student ' || v_student_id || ': Old GPA = ' || nvl(to_char(v_old_gpa), 'null')|| ', New GPA = ' || nvl(to_char(v_new_gpa), 'null'));

    dbms_output.put_line('NEW REGISTRAR LOGS:');
    for r in (
        select action, count(*) as total
        from registrar_log
        where log_id > v_start_log_id
        group by action
        order by action
    ) loop
        dbms_output.put_line(r.action || ': ' || r.total);
    end loop;
    select count(*) into v_new_logs
    from registrar_log where log_id > v_start_log_id;
    dbms_output.put_line('New logs during test: ' || v_new_logs);
    select count(*) into v_log_count from enrollments;
    dbms_output.put_line('Enrollment count during test: ' || v_log_count);
end;
/
rollback;
select count(*) as enrollments_after_rollback from enrollments;
select count(*) as logs_after_rollback from registrar_log;

-- verification of five functions and seven procedures compilation
select object_name, object_type, status
from user_objects
where (object_type = 'FUNCTION' and object_name in (
    'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL'))
   or (object_type = 'PROCEDURE' and object_name in (
    'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
    'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'))
order by object_type, object_name;
