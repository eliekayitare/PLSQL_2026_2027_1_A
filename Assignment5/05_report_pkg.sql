-- ===========================================
-- Package : report_pkg
-- Purpose : Tuition calculations, student transcripts, and course reports (R3, R6, R10)
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report
-- Author  : Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
create or replace package report_pkg is
    function tuition_for_credits(p_credits in number) return number;
    function tuition_for_student(p_student_id in number) return number;
    procedure student_transcript(p_student_id in number);
    procedure course_report(p_department in varchar2 default null);
end report_pkg;
/

create or replace package body report_pkg is

    -- Purpose : Calculates tuition amount for a given credit count
    -- Params  : p_credits IN NUMBER
    -- Rules   : R10
    function tuition_for_credits(p_credits in number) return number is
    begin
        return nvl(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;

 -- Purpose : Calculates total tuition across a student's Active enrollments
-- Params  : p_student_id IN NUMBER
-- Rules   : R10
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

 -- Purpose : Prints a student's enrollment transcript, GPA, credits, and tuition
-- Params  : p_student_id IN NUMBER
 -- Rules   : R10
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
                ' | Grade: ' || nvl(r_enr.grade, '-')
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

-- Purpose : Prints seats left and grade distribution per course for a department
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Rules   : R3, R6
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

end report_pkg;
/

select
    s.student_id,
    reg_util_pkg.student_name(s.student_id) as full_name,
    report_pkg.tuition_for_student(s.student_id) as pkg_tuition_rwf,
    reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) as formatted_tuition
from students s
where s.student_id between 1001 and 1010
order by s.student_id;