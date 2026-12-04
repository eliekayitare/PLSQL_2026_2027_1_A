create or replace package report_pkg is
    function tuition_for_credits(p_credits in number) return number;
    function tuition_for_student(p_student_id in number) return number;
    procedure student_transcript(p_student_id in number);
    procedure course_report(p_department in varchar2 default null);
    procedure audit_report(p_since in timestamp default trunc(systimestamp));
end report_pkg;
/

create or replace package body report_pkg is
    function tuition_for_credits(p_credits in number) return number is
    begin
        return nvl(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;

    function tuition_for_student(p_student_id in number) return number is
        v_credits number;
    begin
        select nvl(sum(c.credits), 0)
        into v_credits
        from enrollments e
        join courses c on e.course_id = c.course_id
        where e.student_id = p_student_id
          and e.status = reg_constants_pkg.c_status_active;

        return tuition_for_credits(v_credits);
    end tuition_for_student;

    procedure student_transcript(p_student_id in number) is
        v_gpa           students.gpa%type;
        v_total_credits number := 0;
        v_tuition       number;
    begin
        select nvl(gpa, 0)
        into v_gpa
        from students
        where student_id = p_student_id;

        dbms_output.put_line('==================================================');
        dbms_output.put_line('Transcript: ' || reg_util_pkg.student_name(p_student_id) || ' (ID: ' || p_student_id || ')');
        dbms_output.put_line('==================================================');

        for r_enr in (
            select
                c.course_code,
                c.course_name,
                c.credits,
                e.score,
                e.grade,
                e.status
            from enrollments e
            join courses c on e.course_id = c.course_id
            where e.student_id = p_student_id
            order by c.course_code
        ) loop
            dbms_output.put_line(
                r_enr.course_code || ' | ' ||
                r_enr.course_name || ' | Credits: ' || r_enr.credits ||
                ' | Score: ' || nvl(to_char(r_enr.score), 'Not graded') ||
                ' | Grade: ' || nvl(r_enr.grade, '-') ||
                ' | Status: ' || r_enr.status
            );
            if r_enr.status = reg_constants_pkg.c_status_active then
                v_total_credits := v_total_credits + nvl(r_enr.credits, 0);
            end if;
        end loop;

        v_tuition := tuition_for_student(p_student_id);
        dbms_output.put_line('--------------------------------------------------');
        dbms_output.put_line('GPA: ' || to_char(v_gpa, '0.00'));
        dbms_output.put_line('Total Active Credits: ' || v_total_credits);
        dbms_output.put_line('Tuition: ' || reg_util_pkg.format_rwf(v_tuition));
        dbms_output.put_line('==================================================');
    exception
        when no_data_found then
            dbms_output.put_line('Student not found: ' || p_student_id);
    end student_transcript;

    procedure course_report(p_department in varchar2 default null) is
        cursor c_courses is
            select course_id, course_code, course_name, department
            from courses
            where p_department is null or department = p_department
            order by course_code;

        cursor c_enrollments(cp_course_id number) is
            select score
            from enrollments
            where course_id = cp_course_id;

        v_course_rec courses%rowtype;
        v_score      enrollments.score%type;
        v_grade      varchar2(2);
        v_seats      number;
        v_cnt_a      number;
        v_cnt_b      number;
        v_cnt_c      number;
        v_cnt_d      number;
        v_cnt_f      number;
        v_ungraded   number;
    begin
        dbms_output.put_line('==================================================');
        dbms_output.put_line('Course Report: ' || nvl(p_department, 'ALL DEPARTMENTS'));
        dbms_output.put_line('==================================================');

        open c_courses;
        loop
            fetch c_courses into
                v_course_rec.course_id,
                v_course_rec.course_code,
                v_course_rec.course_name,
                v_course_rec.department;
            exit when c_courses%notfound;

            v_seats    := reg_util_pkg.seats_left(v_course_rec.course_id);
            v_cnt_a    := 0;
            v_cnt_b    := 0;
            v_cnt_c    := 0;
            v_cnt_d    := 0;
            v_cnt_f    := 0;
            v_ungraded := 0;

            open c_enrollments(v_course_rec.course_id);
            loop
                fetch c_enrollments into v_score;
                exit when c_enrollments%notfound;

                if v_score is null then
                    v_ungraded := v_ungraded + 1;
                else
                    v_grade := reg_util_pkg.letter_grade(reg_util_pkg.round_score(v_score));
                    case v_grade
                        when 'A' then v_cnt_a := v_cnt_a + 1;
                        when 'B' then v_cnt_b := v_cnt_b + 1;
                        when 'C' then v_cnt_c := v_cnt_c + 1;
                        when 'D' then v_cnt_d := v_cnt_d + 1;
                        when 'F' then v_cnt_f := v_cnt_f + 1;
                    end case;
                end if;
            end loop;
            close c_enrollments;

            dbms_output.put_line(
                v_course_rec.course_code || ' | ' || v_course_rec.course_name ||
                ' | Seats Left: ' || nvl(to_char(v_seats), 'N/A')
            );
            dbms_output.put_line(
                '  A:' || v_cnt_a || ' B:' || v_cnt_b || ' C:' || v_cnt_c ||
                ' D:' || v_cnt_d || ' F:' || v_cnt_f || ' Ungraded:' || v_ungraded
            );
        end loop;
        close c_courses;
        dbms_output.put_line('==================================================');
    end course_report;

    procedure audit_report(p_since in timestamp default trunc(systimestamp)) is
        cursor c_enrollments_audited is
            select distinct
                a.enrollment_id,
                a.student_id,
                a.course_id
            from enrollment_audit a
            where a.changed_at >= p_since
            order by a.enrollment_id;

        cursor c_audit_rows(p_enrollment_id number) is
            select
                action,
                old_status,
                new_status,
                old_score,
                new_score,
                old_grade,
                new_grade,
                changed_by,
                changed_at
            from enrollment_audit
            where enrollment_id = p_enrollment_id
              and changed_at >= p_since
            order by changed_at, audit_id;

        v_enr_id      enrollment_audit.enrollment_id%type;
        v_stu_id      enrollment_audit.student_id%type;
        v_crs_id      enrollment_audit.course_id%type;
        v_course_code courses.course_code%type;
        v_ins_cnt     number := 0;
        v_upd_cnt     number := 0;
        v_del_cnt     number := 0;
    begin
        dbms_output.put_line('==================================================');
        dbms_output.put_line('Enrollment Audit Report (Since: ' || to_char(p_since, 'YYYY-MM-DD HH24:MI:SS') || ')');
        dbms_output.put_line('==================================================');

        open c_enrollments_audited;
        loop
            fetch c_enrollments_audited into v_enr_id, v_stu_id, v_crs_id;
            exit when c_enrollments_audited%notfound;

            begin
                select course_code
                into v_course_code
                from courses
                where course_id = v_crs_id;
            exception
                when no_data_found then
                    v_course_code := 'Course#' || v_crs_id;
            end;

            dbms_output.put_line(
                'Enrollment ' || v_enr_id || ' | ' ||
                reg_util_pkg.student_name(v_stu_id) || ' | ' ||
                v_course_code
            );

            for r_aud in c_audit_rows(v_enr_id) loop
                case r_aud.action
                    when 'I' then v_ins_cnt := v_ins_cnt + 1;
                    when 'U' then v_upd_cnt := v_upd_cnt + 1;
                    when 'D' then v_del_cnt := v_del_cnt + 1;
                end case;

                dbms_output.put_line(
                    '  ' || r_aud.action ||
                    ' status ' || nvl(r_aud.old_status, 'NULL') || ' -> ' || nvl(r_aud.new_status, 'NULL') ||
                    ' score ' || nvl(to_char(r_aud.old_score), 'NULL') || ' -> ' || nvl(to_char(r_aud.new_score), 'NULL') ||
                    ' grade ' || nvl(r_aud.old_grade, 'NULL') || ' -> ' || nvl(r_aud.new_grade, 'NULL') ||
                    ' | by ' || r_aud.changed_by ||
                    ' at ' || to_char(r_aud.changed_at, 'HH24:MI:SS')
                );
            end loop;
        end loop;
        close c_enrollments_audited;

        dbms_output.put_line('--------------------------------------------------');
        dbms_output.put_line('Summary -> Inserts: ' || v_ins_cnt || ', Updates: ' || v_upd_cnt || ', Deletes: ' || v_del_cnt);
        dbms_output.put_line('==================================================');
    end audit_report;
end report_pkg;
/