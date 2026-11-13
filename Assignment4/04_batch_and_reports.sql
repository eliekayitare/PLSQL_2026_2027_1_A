-- phase 4: batch processing and reports with cursors

-- ===========================================
-- procedure: pr_recalculate_all_gpas
-- purpose : recalculates GPA for Active students meeting the graded-course threshold.
-- params  : p_min_graded in number default 1,
--           p_changed out number, p_unchanged out number
-- returns : i provide the number of students whose GPA changed
--           and the number whose GPA remained unchanged
--           through output parameters.
-- rules   : r7, r8, r9
-- author  : author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace procedure pr_recalculate_all_gpas (
    p_min_graded in number default 1,
    p_changed    out number,
    p_unchanged  out number
)
is
    cursor c_active_students is
        select student_id
          from students
         where status = 'Active';

    v_graded_count number;
    v_old_gpa number;
    v_new_gpa number;
begin
    p_changed := 0;
    p_unchanged := 0;

    for r_student in c_active_students loop
        select count(*)
          into v_graded_count
          from enrollments
         where student_id = r_student.student_id
           and score is not null;

        if v_graded_count >= nvl(p_min_graded, 1) then
            pr_recalculate_gpa(
                r_student.student_id,
                v_old_gpa,
                v_new_gpa
            );

            if nvl(v_old_gpa, -1) <> nvl(v_new_gpa, -1) then
                p_changed := p_changed + 1;
            else
                p_unchanged := p_unchanged + 1;
            end if;
        end if;
    end loop;
end pr_recalculate_all_gpas;
/

declare
    v_changed number;
    v_unchanged number;
begin
    pr_recalculate_all_gpas(1, v_changed, v_unchanged);

    dbms_output.put_line('Default threshold: changed=' || v_changed ||', unchanged=' || v_unchanged);

    pr_recalculate_all_gpas(3, v_changed, v_unchanged);

    dbms_output.put_line('At least 3 graded: changed=' || v_changed ||', unchanged=' || v_unchanged);
end;
/

-- ===========================================
-- procedure: pr_course_report
-- purpose : prints course, enrollment, grade and department summaries.
-- params  : p_department in varchar2 default null
-- returns : i display course, enrollment, grade, and department
--           summaries using dbms_output.i display all departments when no department is supplied.
-- rules   : uses fn_seats_left; reports current Active enrollments.
-- author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace procedure pr_course_report (p_department in varchar2 default null)is
    cursor c_courses is
        select course_id, course_code, course_name, instructor, department
          from courses
         where p_department is null or department = p_department
         order by department, course_code;

    cursor c_enrollments (p_course_id courses.course_id%type) is
        select score, grade
          from enrollments
         where course_id = p_course_id
           and status = 'Active';

    v_course_id courses.course_id%type;
    v_course_code courses.course_code%type;
    v_course_name courses.course_name%type;
    v_instructor courses.instructor%type;
    v_course_department courses.department%type;

    v_score_sum number;
    v_graded number;
    v_total number;
    v_average number;

    v_a number;
    v_b number;
    v_c number;
    v_d number;
    v_f number;

    d_courses number := 0;
    d_graded number := 0;
    d_score_sum number := 0;
    d_a number := 0;
    d_b number := 0;
    d_c number := 0;
    d_d number := 0;
    d_f number := 0;

    v_bucket varchar2(1);
begin
    dbms_output.put_line(
        'COURSE REPORT: ' || nvl(p_department, 'ALL DEPARTMENTS')
    );

    dbms_output.put_line('------------------------------------------------------------');
    open c_courses;

    loop
        fetch c_courses into
            v_course_id,
            v_course_code,
            v_course_name,
            v_instructor,
            v_course_department;

        exit when c_courses%notfound;

        v_total := 0;
        v_graded := 0;
        v_score_sum := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        for r_enrollment in c_enrollments(v_course_id) loop
            v_total := v_total + 1;

            if r_enrollment.score is not null then
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + r_enrollment.score;
            end if;

            
            v_bucket := case
                when r_enrollment.grade = 'A' then 'A'
                when r_enrollment.grade = 'B' then 'B'
                when r_enrollment.grade = 'C' then 'C'
                when r_enrollment.grade = 'D' then 'D'
                when r_enrollment.grade = 'F' then 'F'
                else null
            end;

            case v_bucket
                when 'A' then v_a := v_a + 1;
                when 'B' then v_b := v_b + 1;
                when 'C' then v_c := v_c + 1;
                when 'D' then v_d := v_d + 1;
                when 'F' then v_f := v_f + 1;
                else null;
            end case;
        end loop;

        if v_graded > 0 then
            v_average := round(v_score_sum / v_graded, 2);
        else
            v_average := null;
        end if;

        dbms_output.put_line(
            v_course_code || ' - ' || v_course_name ||
            ' | Instructor: ' || nvl(v_instructor, 'N/A') ||
            ' | Seats left: ' || nvl(to_char(fn_seats_left(v_course_id)), 'N/A') ||
            ' | Graded: ' || v_graded || '/' || v_total ||
            ' | Average: ' || nvl(to_char(v_average), 'N/A') ||
            ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c ||
            ' D:' || v_d || ' F:' || v_f
        );

        d_courses := d_courses + 1;
        d_graded := d_graded + v_graded;
        d_score_sum := d_score_sum + nvl(v_score_sum, 0);

        d_a := d_a + v_a;
        d_b := d_b + v_b;
        d_c := d_c + v_c;
        d_d := d_d + v_d;
        d_f := d_f + v_f;
    end loop;

    close c_courses;

    dbms_output.put_line('------------------------------------------------------------');

    dbms_output.put_line(
        'Department total: courses=' || d_courses ||
        ', graded=' || d_graded ||
        ', average=' ||
        case
            when d_graded > 0 then
                to_char(round(d_score_sum / d_graded, 2))
            else 'N/A'
        end ||
        ', A:' || d_a || ' B:' || d_b || ' C:' || d_c ||
        ' D:' || d_d || ' F:' || d_f
    );

exception
    when others then
        if c_courses%isopen then
            close c_courses;
        end if;
        raise;
end pr_course_report;
/

begin
    dbms_output.put_line('===== COMPUTER SCIENCE (positional notation) =====');
    pr_course_report('Computer Science');

    dbms_output.put_line('===== ENGLISH (positional notation) =====');
    pr_course_report('English');

    dbms_output.put_line('===== ALL DEPARTMENTS (default argument) =====');
    pr_course_report;
end;
/


