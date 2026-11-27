-- author: justine umutoniwase | id: 28782

set serveroutput on size unlimited


variable v_max_audit number

begin
    select nvl(max(audit_id), 0)
    into :v_max_audit
    from ENROLLMENT_AUDIT;
end;
/

select (select count(*) from ENROLLMENTS) as enrollments_before,
       (select count(*) from STUDENTS) as students_before,
       (select max_students from COURSES where course_id = 115) as course_115_max_before
from dual;

declare
    v_start       timestamp := systimestamp;
    v_count       number;
    v_g1_rows     number := 0;
    v_g5_id       ENROLLMENTS.enrollment_id%type;
    v_student_id  STUDENTS.student_id%type;
    v_first       STUDENTS.first_name%type;
    v_last        STUDENTS.last_name%type;
    v_email       STUDENTS.email%type;
    v_status      STUDENTS.status%type;
    v_date        ENROLLMENTS.enrollment_date%type;
    v_score       ENROLLMENTS.score%type;
    v_grade       ENROLLMENTS.grade%type;
    v_inserts     number := 0;
    v_updates     number := 0;
    v_deletes     number := 0;
begin
    begin
        update ENROLLMENTS
        set score = score
        where score is not null;

        v_g1_rows := sql%rowcount;

        select count(*)
        into v_count
        from ENROLLMENTS
        where score is not null
        and (grade is null
             or grade <> case
                              when score >= 90 then 'A'
                              when score >= 80 then 'B'
                              when score >= 70 then 'C'
                              when score >= 60 then 'D'
                              else 'F'
                          end);

        if v_count = 0 then
            dbms_output.put_line('G1  : PASS - ' || v_g1_rows || ' rows updated, grade mismatches now ' || v_count);
        else
            dbms_output.put_line('G1  : FAIL - ' || v_g1_rows || ' rows updated, grade mismatches still ' || v_count);
        end if;
    exception
        when others then
            dbms_output.put_line('G1  : FAIL - ' || sqlerrm);
    end;

    begin
        insert into STUDENTS (student_id, first_name, last_name, email)
        values (student_seq.nextval, ' jane ', ' DOE', 'Jane.Doe@Email.com');

        select student_id, first_name, last_name, email, status
        into v_student_id, v_first, v_last, v_email, v_status
        from STUDENTS
        where email = 'jane.doe@email.com';

        if v_first = 'Jane' and v_last = 'Doe' and v_email = 'jane.doe@email.com' and v_status = 'Active' then
            dbms_output.put_line('G2  : PASS - student ' || v_student_id || ' stored as '
                                 || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
        else
            dbms_output.put_line('G2  : FAIL - stored as ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
        end if;
    exception
        when others then
            dbms_output.put_line('G2  : FAIL - ' || sqlerrm);
    end;

    begin
        insert into STUDENTS (student_id, first_name, last_name, email)
        values (student_seq.nextval, 'John', 'Test', 'jane.doe-at-email');
        dbms_output.put_line('G3  : FAIL - no error raised');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_invalid_student then
                dbms_output.put_line('G3  : PASS - ' || sqlcode);
            else
                dbms_output.put_line('G3  : FAIL - ' || sqlerrm);
            end if;
    end;

    begin
        update STUDENTS
        set status = 'Expelled'
        where student_id = 1001;
        dbms_output.put_line('G4  : FAIL - no error raised');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_invalid_student then
                dbms_output.put_line('G4  : PASS - ' || sqlcode);
            else
                dbms_output.put_line('G4  : FAIL - ' || sqlerrm);
            end if;
    end;

    begin
        insert into ENROLLMENTS (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, 1010, 103);

        select enrollment_id, enrollment_date, status
        into v_g5_id, v_date, v_status
        from ENROLLMENTS
        where student_id = 1010
        and course_id = 103;

        if trunc(v_date) = trunc(sysdate) and v_status = 'Active' then
            dbms_output.put_line('G5  : PASS - enrollment ' || v_g5_id || ' inserted on '
                                 || to_char(v_date, 'dd-mon-yyyy') || ' with status ' || v_status);
        else
            dbms_output.put_line('G5  : FAIL - date ' || to_char(v_date, 'dd-mon-yyyy') || ', status ' || v_status);
        end if;
    exception
        when others then
            dbms_output.put_line('G5  : FAIL - ' || sqlerrm);
    end;

    begin
        insert into ENROLLMENTS (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, 1016, 110);
        dbms_output.put_line('G6  : FAIL - no error raised');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_gpa_too_low then
                dbms_output.put_line('G6  : PASS - ' || sqlcode);
            else
                dbms_output.put_line('G6  : FAIL - ' || sqlerrm);
            end if;
    end;

    begin
        update STUDENTS
        set status = 'Suspended'
        where student_id = 1049;

        select count(*)
        into v_count
        from ENROLLMENTS
        where student_id = 1049
        and status = 'Dropped';

        if v_count = 1 then
            dbms_output.put_line('G7  : PASS - ' || v_count || ' enrollment set to Dropped');
        else
            dbms_output.put_line('G7  : FAIL - ' || v_count || ' enrollments set to Dropped');
        end if;
    exception
        when others then
            dbms_output.put_line('G7  : FAIL - ' || sqlerrm);
    end;

    begin
        insert into ENROLLMENTS (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, 1049, 105);
        dbms_output.put_line('G8  : FAIL - no error raised');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_student_not_active then
                dbms_output.put_line('G8  : PASS - ' || sqlcode);
            else
                dbms_output.put_line('G8  : FAIL - ' || sqlerrm);
            end if;
    end;

    begin
        update COURSES
        set max_students = 3
        where course_id = 115;
        dbms_output.put_line('G9  : PASS - course 115 max_students set to 3');
    exception
        when others then
            dbms_output.put_line('G9  : FAIL - ' || sqlerrm);
    end;

    begin
        insert into ENROLLMENTS (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, 1020, 115);
        dbms_output.put_line('G10 : FAIL - no error raised');
    exception
        when others then
            select count(*)
            into v_count
            from ENROLLMENTS
            where student_id = 1020
            and course_id = 115;

            if sqlcode = trg_support_pkg.c_err_course_full and v_count = 0 then
                dbms_output.put_line('G10 : PASS - ' || sqlcode || ', insert undone');
            else
                dbms_output.put_line('G10 : FAIL - ' || sqlerrm);
            end if;
    end;

    begin
        update COURSES
        set max_students = 2
        where course_id = 115;
        dbms_output.put_line('G11 : FAIL - no error raised');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_capacity_too_low then
                dbms_output.put_line('G11 : PASS - ' || sqlcode);
            else
                dbms_output.put_line('G11 : FAIL - ' || sqlerrm);
            end if;
    end;

    begin
        update ENROLLMENTS
        set score = 87.3
        where enrollment_id = v_g5_id;

        select score, grade
        into v_score, v_grade
        from ENROLLMENTS
        where enrollment_id = v_g5_id;

        if v_score = 87.5 and v_grade = 'B' then
            dbms_output.put_line('G12 : PASS - stored as ' || v_score || ', grade ' || v_grade);
        else
            dbms_output.put_line('G12 : FAIL - stored as ' || v_score || ', grade ' || v_grade);
        end if;
    exception
        when others then
            dbms_output.put_line('G12 : FAIL - ' || sqlerrm);
    end;

    begin
        update ENROLLMENTS
        set score = 105
        where enrollment_id = 5;
        dbms_output.put_line('G13 : FAIL - no error raised');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_invalid_score then
                dbms_output.put_line('G13 : PASS - ' || sqlcode);
            else
                dbms_output.put_line('G13 : FAIL - ' || sqlerrm);
            end if;
    end;

    begin
        update ENROLLMENTS
        set grade = 'A'
        where enrollment_id = 5;
        dbms_output.put_line('G14 : FAIL - no error raised');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_grade_change then
                dbms_output.put_line('G14 : PASS - ' || sqlcode);
            else
                dbms_output.put_line('G14 : FAIL - ' || sqlerrm);
            end if;
    end;

    begin
        delete from COURSES
        where course_id = 101;
        dbms_output.put_line('G15 : FAIL - no error raised');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_course_in_use then
                dbms_output.put_line('G15 : PASS - ' || sqlcode);
            else
                dbms_output.put_line('G15 : FAIL - ' || sqlerrm);
            end if;
    end;

    begin
        trg_support_pkg.set_maintenance_mode(true);

        delete from ENROLLMENTS
        where enrollment_id = 75;

        trg_support_pkg.set_maintenance_mode(false);
        dbms_output.put_line('G16 : FAIL - no error raised');
    exception
        when others then
            trg_support_pkg.set_maintenance_mode(false);
            if sqlcode = trg_support_pkg.c_err_maintenance_mode then
                dbms_output.put_line('G16 : PASS - ' || sqlcode || ', maintenance mode off again');
            else
                dbms_output.put_line('G16 : FAIL - ' || sqlerrm);
            end if;
    end;

    begin
        for r in (select action, count(*) as action_count
                  from ENROLLMENT_AUDIT
                  where audit_id > :v_max_audit
                  group by action) loop
            case r.action
                when 'I' then v_inserts := r.action_count;
                when 'U' then v_updates := r.action_count;
                when 'D' then v_deletes := r.action_count;
                else null;
            end case;
        end loop;

        if v_inserts = 1 and v_updates = v_g1_rows + 2 and v_deletes = 0 then
            dbms_output.put_line('G17 : PASS - I = ' || v_inserts || ', U = ' || v_updates || ', D = ' || v_deletes
                                 || ' (U = ' || v_g1_rows || ' from G1 + 1 from G7 + 1 from G12)');
        else
            dbms_output.put_line('G17 : FAIL - I = ' || v_inserts || ', U = ' || v_updates || ', D = ' || v_deletes);
        end if;
    exception
        when others then
            dbms_output.put_line('G17 : FAIL - ' || sqlerrm);
    end;

    dbms_output.put_line('');
    report_pkg.audit_report(v_start);
end;
/

select action, count(*) as audit_rows
from ENROLLMENT_AUDIT
where audit_id > :v_max_audit
group by action
order by action;

rollback;

select (select count(*) from ENROLLMENTS) as enrollments_after,
       (select count(*) from STUDENTS) as students_after,
       (select max_students from COURSES where course_id = 115) as course_115_max_after,
       (select count(*) from ENROLLMENT_AUDIT where audit_id > :v_max_audit) as test_audit_rows
from dual;

select student_id, status
from STUDENTS
where student_id = 1049;

select enrollment_id, status, score, grade
from ENROLLMENTS
where enrollment_id in (5, 59);
