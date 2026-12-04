set serveroutput on;

declare
    v_course_101_id number;
    v_course_110_id number;
    v_course_115_id number;
    v_enr_g5_id     number;
    v_cnt_ins       number;
    v_cnt_upd       number;
    v_cnt_del       number;
    v_enr_cnt       number;
    v_stu_cnt       number;
    v_aud_cnt       number;
    v_cap_115       number;

    procedure run_err_test(
        p_label    in varchar2,
        p_exp_code in pls_integer
    ) is
    begin
        dbms_output.put_line(p_label || ': FAIL (expected ' || p_exp_code || ' but succeeded)');
    exception
        when others then
            if sqlcode = p_exp_code then
                dbms_output.put_line(p_label || ': PASS (' || sqlcode || ')');
            else
                dbms_output.put_line(p_label || ': FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
            end if;
    end run_err_test;
begin
    select course_id into v_course_101_id from courses where course_code = 'CS101';
    select course_id into v_course_110_id from courses where course_code = 'CS501';
    select course_id into v_course_115_id from courses where course_id = 115;

    -- G1: Re-score existing graded enrollments so stored grades match R5
    begin
        update enrollments
        set score = score
        where score is not null;
        dbms_output.put_line('G1: PASS (rows updated = ' || sql%rowcount || ')');
    exception
        when others then
            dbms_output.put_line('G1: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
    end;

    -- G2: Valid student insert with name/email normalization and default status
    begin
        insert into students (student_id, first_name, last_name, email)
        values (
            (select nvl(max(student_id), 1000) + 1 from students),
            'jane',
            'DOE',
            'Jane.Doe@Email.com'
        );
        dbms_output.put_line('G2: PASS (inserted Jane Doe)');
    exception
        when others then
            dbms_output.put_line('G2: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
    end;

    -- G3: Invalid email format (-20101)
    begin
        insert into students (student_id, first_name, last_name, email, status)
        values (
            (select nvl(max(student_id), 1000) + 1 from students),
            'Bad',
            'Email',
            'jane.doe-at-email',
            'Active'
        );
        run_err_test('G3', trg_support_pkg.c_err_invalid_student);
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_invalid_student then
                dbms_output.put_line('G3: PASS (' || sqlcode || ')');
            else
                dbms_output.put_line('G3: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
            end if;
    end;

    -- G4: Invalid student status (-20101)
    begin
        update students
        set status = 'Expelled'
        where student_id = 1001;
        run_err_test('G4', trg_support_pkg.c_err_invalid_student);
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_invalid_student then
                dbms_output.put_line('G4: PASS (' || sqlcode || ')');
            else
                dbms_output.put_line('G4: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
            end if;
    end;

    -- G5: Valid enrollment for student 1010 in course 103 without date/status
    begin
        insert into enrollments (enrollment_id, student_id, course_id)
        values (
            (select nvl(max(enrollment_id), 0) + 1 from enrollments),
            1010,
            103
        );
        select enrollment_id
        into v_enr_g5_id
        from enrollments
        where student_id = 1010
          and course_id = 103;
        dbms_output.put_line('G5: PASS (enrollment_id = ' || v_enr_g5_id || ')');
    exception
        when others then
            dbms_output.put_line('G5: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
    end;

    -- G6: 500-level course with GPA < 3.0 (-20109)
    begin
        insert into enrollments (enrollment_id, student_id, course_id)
        values (
            (select nvl(max(enrollment_id), 0) + 1 from enrollments),
            1016,
            v_course_110_id
        );
        run_err_test('G6', trg_support_pkg.c_err_gpa_too_low);
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_gpa_too_low then
                dbms_output.put_line('G6: PASS (' || sqlcode || ')');
            else
                dbms_output.put_line('G6: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
            end if;
    end;

    -- G7: Student status change from Active to Suspended cascades Dropped to active enrollments
    begin
        update students
        set status = 'Suspended'
        where student_id = 1049;
        dbms_output.put_line('G7: PASS (student 1049 suspended)');
    exception
        when others then
            dbms_output.put_line('G7: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
    end;

    -- G8: Enrolling non-active student 1049 (-20102)
    begin
        insert into enrollments (enrollment_id, student_id, course_id)
        values (
            (select nvl(max(enrollment_id), 0) + 1 from enrollments),
            1049,
            (select course_id from courses where course_code = 'CS105')
        );
        run_err_test('G8', trg_support_pkg.c_err_student_not_active);
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_student_not_active then
                dbms_output.put_line('G8: PASS (' || sqlcode || ')');
            else
                dbms_output.put_line('G8: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
            end if;
    end;

    -- G9: Set course 115 max_students to 3 (allowed if active <= 3)
    begin
        update courses
        set max_students = 3
        where course_id = v_course_115_id;
        dbms_output.put_line('G9: PASS (course 115 max_students = 3)');
    exception
        when others then
            dbms_output.put_line('G9: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
    end;

    -- G10: Insert into full course 115 (-20103)
    begin
        insert into enrollments (enrollment_id, student_id, course_id)
        values (
            (select nvl(max(enrollment_id), 0) + 1 from enrollments),
            1020,
            v_course_115_id
        );
        run_err_test('G10', trg_support_pkg.c_err_course_full);
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_course_full then
                dbms_output.put_line('G10: PASS (' || sqlcode || ')');
            else
                dbms_output.put_line('G10: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
            end if;
    end;

    -- G11: Lower course 115 max_students below active enrollments (-20107)
    begin
        update courses
        set max_students = 2
        where course_id = v_course_115_id;
        run_err_test('G11', trg_support_pkg.c_err_capacity_too_low);
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_capacity_too_low then
                dbms_output.put_line('G11: PASS (' || sqlcode || ')');
            else
                dbms_output.put_line('G11: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
            end if;
    end;

    -- G12: Update G5 enrollment score to 87.3 -> rounds to 87.5, grade B
    begin
        update enrollments
        set score = 87.3
        where enrollment_id = v_enr_g5_id;
        dbms_output.put_line('G12: PASS (updated enrollment ' || v_enr_g5_id || ' score = 87.3)');
    exception
        when others then
            dbms_output.put_line('G12: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
    end;

    -- G13: Invalid score 105 on enrollment 5 (-20104)
    begin
        update enrollments
        set score = 105
        where enrollment_id = 5;
        run_err_test('G13', trg_support_pkg.c_err_invalid_score);
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_invalid_score then
                dbms_output.put_line('G13: PASS (' || sqlcode || ')');
            else
                dbms_output.put_line('G13: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
            end if;
    end;

    -- G14: Direct grade update without score change on enrollment 5 (-20105)
    begin
        update enrollments
        set grade = 'A'
        where enrollment_id = 5;
        run_err_test('G14', trg_support_pkg.c_err_grade_change);
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_grade_change then
                dbms_output.put_line('G14: PASS (' || sqlcode || ')');
            else
                dbms_output.put_line('G14: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
            end if;
    end;

    -- G15: Delete course in use (-20106)
    begin
        delete from courses
        where course_id = v_course_101_id;
        run_err_test('G15', trg_support_pkg.c_err_course_in_use);
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_course_in_use then
                dbms_output.put_line('G15: PASS (' || sqlcode || ')');
            else
                dbms_output.put_line('G15: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
            end if;
    end;

    -- G16: Maintenance mode ON, attempt DELETE enrollment 75 (-20108), then OFF
    trg_support_pkg.set_maintenance_mode(true);
    begin
        delete from enrollments
        where enrollment_id = 75;
        run_err_test('G16', trg_support_pkg.c_err_maintenance_mode);
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_maintenance_mode then
                dbms_output.put_line('G16: PASS (' || sqlcode || ')');
            else
                dbms_output.put_line('G16: FAIL (' || sqlcode || ' - ' || sqlerrm || ')');
            end if;
    end;
    trg_support_pkg.set_maintenance_mode(false);

    -- G17: Count ENROLLMENT_AUDIT rows by action
    select count(*) into v_cnt_ins from enrollment_audit where action = 'I';
    select count(*) into v_cnt_upd from enrollment_audit where action = 'U';
    select count(*) into v_cnt_del from enrollment_audit where action = 'D';
    dbms_output.put_line('G17: I=' || v_cnt_ins || ', U=' || v_cnt_upd || ', D=' || v_cnt_del);
end;
/

-- Audit report before rollback
exec report_pkg.audit_report;

-- G18: Rollback test transaction and verify original counts/values
rollback;

select count(*) as enrollments_count from enrollments;
select count(*) as students_count from students;
select max_students as course_115_max_students from courses where course_id = 115;
select count(*) as audit_rows_count from enrollment_audit;