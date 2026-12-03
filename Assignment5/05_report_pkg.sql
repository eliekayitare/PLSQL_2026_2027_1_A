-- =============================================
-- PACKAGE : report_pkg
-- Purpose : tuition and reports
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : Rugema Bill Gates | ID: 28293
-- The two tuition functions change no data, so they can be used in a SELECT (R9)
-- =============================================
create or replace package report_pkg is

  function tuition_for_student(p_student_id in number) return number;

  function tuition_for_credits(p_credits in number) return number;

  procedure student_transcript(p_student_id in number);

  procedure course_report(p_department in varchar2 default null);

end report_pkg;
/

create or replace package body report_pkg is

  -- =============================================
  -- FUNCTION: tuition_for_credits
  -- Purpose : tuition for a number of credits (rate comes from the constants package)
  -- Params  : p_credits IN NUMBER
  -- Rules   : R10
  -- =============================================
  function tuition_for_credits(p_credits in number) return number is
  begin
    return nvl(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  end tuition_for_credits;


  -- =============================================
  -- FUNCTION: tuition_for_student
  -- Purpose : tuition of a student, counted over the Active enrollments
  -- Params  : p_student_id IN NUMBER
  -- Rules   : R10
  -- =============================================
  function tuition_for_student(p_student_id in number) return number is
    v_credits number;
  begin
    select nvl(sum(c.credits), 0)
    into v_credits
    from enrollments e
    join courses c on c.course_id = e.course_id
    where e.student_id = p_student_id
    and e.status = reg_constants_pkg.c_enrollment_active;

    return tuition_for_credits(v_credits);
  end tuition_for_student;


  -- =============================================
  -- PROCEDURE: student_transcript
  -- Purpose  : prints one line per course of a student, then GPA, credits and tuition
  -- Params   : p_student_id IN NUMBER
  -- Rules    : R7, R10
  -- =============================================
  procedure student_transcript(p_student_id in number) is
    v_gpa     students.gpa%type;
    v_credits number := 0;
  begin
    begin
      select gpa
      into v_gpa
      from students
      where student_id = p_student_id;
    exception
      when no_data_found then
        dbms_output.put_line('Unknown student ' || p_student_id);
        return;
    end;

    dbms_output.put_line('===== Transcript: ' || reg_util_pkg.student_name(p_student_id) ||
                         ' (' || p_student_id || ') =====');

    for rec in (select c.course_code, c.course_name, c.credits, e.score, e.grade, e.status
                from enrollments e
                join courses c on c.course_id = e.course_id
                where e.student_id = p_student_id
                order by c.course_code) loop
      dbms_output.put_line(rec.course_code || ' | ' || rec.course_name || ' | ' ||
                           rec.credits || ' credits | ' ||
                           nvl(to_char(rec.score), 'Not graded') || ' | ' ||
                           nvl(rec.grade, '-'));

      -- only Active enrollments count for the credits (same as the tuition)
      if rec.status = reg_constants_pkg.c_enrollment_active then
        v_credits := v_credits + rec.credits;
      end if;
    end loop;

    dbms_output.put_line('GPA          : ' || v_gpa);
    dbms_output.put_line('Total credits: ' || v_credits);
    dbms_output.put_line('Tuition      : ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  end student_transcript;


  -- =============================================
  -- PROCEDURE: course_report
  -- Purpose  : prints a report per course (seats left, graded, average, grade
  --            distribution) and a total for the department
  -- Params   : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
  -- Rules    : R3, R6
  -- =============================================
  procedure course_report(p_department in varchar2 default null) is
    -- outer cursor: the courses of the department (or all)
    cursor c_courses is
      select course_id, course_code, course_name, instructor
      from courses
      where p_department is null or department = p_department
      order by course_code;

    -- inner cursor with a parameter: the enrollments of one course
    cursor c_enrollments (p_course_id courses.course_id%type) is
      select score
      from enrollments
      where course_id = p_course_id;

    v_course c_courses%rowtype;

    v_graded number;
    v_sum    number;
    v_a      number;
    v_b      number;
    v_c      number;
    v_d      number;
    v_f      number;

    v_courses_done number := 0;
    v_total_enrol  number := 0;
    v_total_graded number := 0;
    v_total_sum    number := 0;
  begin
    dbms_output.put_line('===== Course report: ' || nvl(p_department, 'All departments') || ' =====');

    open c_courses;
    loop
      fetch c_courses into v_course;
      exit when c_courses%notfound;

      v_graded := 0;
      v_sum := 0;
      v_a := 0;
      v_b := 0;
      v_c := 0;
      v_d := 0;
      v_f := 0;

      for rec in c_enrollments(v_course.course_id) loop
        v_total_enrol := v_total_enrol + 1;

        if rec.score is not null then
          v_graded := v_graded + 1;
          v_sum := v_sum + rec.score;

          -- case on the letter from the shared function
          case reg_util_pkg.letter_grade(rec.score)
            when 'A' then v_a := v_a + 1;
            when 'B' then v_b := v_b + 1;
            when 'C' then v_c := v_c + 1;
            when 'D' then v_d := v_d + 1;
            when 'F' then v_f := v_f + 1;
            else null;
          end case;
        end if;
      end loop;

      v_courses_done := v_courses_done + 1;
      v_total_graded := v_total_graded + v_graded;
      v_total_sum := v_total_sum + v_sum;

      dbms_output.put_line(v_course.course_code || ' - ' || v_course.course_name);
      dbms_output.put_line('  Instructor : ' || v_course.instructor);
      dbms_output.put_line('  Seats left : ' || reg_util_pkg.seats_left(v_course.course_id));
      dbms_output.put_line('  Graded     : ' || v_graded);
      if v_graded > 0 then
        dbms_output.put_line('  Average    : ' || round(v_sum / v_graded, 1));
      else
        dbms_output.put_line('  Average    : no scores yet');
      end if;
      dbms_output.put_line('  Grades     : A=' || v_a || ' B=' || v_b || ' C=' || v_c ||
                           ' D=' || v_d || ' F=' || v_f);
    end loop;
    close c_courses;

    if v_courses_done = 0 then
      dbms_output.put_line('No courses found for ' || p_department);
    else
      dbms_output.put_line('TOTAL ' || nvl(p_department, 'All departments') || ': ' ||
                           v_courses_done || ' courses, ' || v_total_enrol ||
                           ' enrollments, ' || v_total_graded || ' graded, average ' ||
                           case when v_total_graded > 0
                                then to_char(round(v_total_sum / v_total_graded, 1))
                                else 'n/a' end);
    end if;
  end course_report;

end report_pkg;
/


-- tuition from the package for students 1001 to 1010, compare with the Phase 0 baseline
select s.student_id,
       reg_util_pkg.student_name(s.student_id) as student_name,
       report_pkg.tuition_for_student(s.student_id) as tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) as tuition_text
from students s
where s.student_id between 1001 and 1010
order by s.student_id;
