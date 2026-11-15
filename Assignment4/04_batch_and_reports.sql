-- INSY 8311 - Assignment 4: Registrar Module
-- Phase 3: Batch processing and reports with cursors
-- Author: Rugema Bill Gates | ID: 28293

set serveroutput on;

-- =============================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : recalculates the gpa of every Active student with enough
--            graded courses and counts how many changed
-- Params   : p_min_graded IN NUMBER DEFAULT 1, p_changed OUT NUMBER,
--            p_unchanged OUT NUMBER
-- Rules    : R7, R8, R9
-- Author   : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace procedure pr_recalculate_all_gpas(
  p_min_graded in number default 1,
  p_changed out number,
  p_unchanged out number
) is
  cursor c_active_students is
    select student_id
    from students
    where status = 'Active';

  v_graded number;
  v_old students.gpa%type;
  v_new students.gpa%type;
begin
  p_changed := 0;
  p_unchanged := 0;

  for stu in c_active_students loop
    select count(*) into v_graded
    from enrollments
    where student_id = stu.student_id and score is not null;

    if v_graded >= p_min_graded then
      pr_recalculate_gpa(stu.student_id, v_old, v_new);

      if v_new <> v_old then
        p_changed := p_changed + 1;
      else
        p_unchanged := p_unchanged + 1;
      end if;
    end if;
  end loop;
end;
/


-- test: once with the default, once with named notation (p_min_graded => 3)
-- the procedure really updates the gpas so I rollback after each call here
-- in the test block (not inside the procedure, R9), this way both calls
-- start from the same data
declare
  v_changed number;
  v_unchanged number;
begin
  -- default p_min_graded, named notation to skip it
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  dbms_output.put_line('Default (min 1 graded) -> changed: ' || v_changed ||
                       ', unchanged: ' || v_unchanged);
  rollback;

  pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed,
                          p_unchanged => v_unchanged);
  dbms_output.put_line('p_min_graded => 3 -> changed: ' || v_changed ||
                       ', unchanged: ' || v_unchanged);
  rollback;
end;
/


-- =============================================
-- PROCEDURE: pr_course_report
-- Purpose  : prints a report for each course (seats left, graded,
--            average, grade distribution) and a department total
-- Params   : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
-- Rules    : R3, R6, R9
-- Author   : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace procedure pr_course_report(
  p_department in courses.department%type default null
) is
  -- outer cursor: courses of the department (or all)
  cursor c_courses is
    select course_id, course_code, course_name, instructor
    from courses
    where p_department is null or department = p_department
    order by course_code;

  -- inner cursor with a parameter: enrollments of one course
  cursor c_enrollments (p_course_id courses.course_id%type) is
    select score
    from enrollments
    where course_id = p_course_id;

  v_course c_courses%rowtype;

  v_graded number;
  v_sum number;
  v_a number;
  v_b number;
  v_c number;
  v_d number;
  v_f number;

  v_courses_done number := 0;
  v_total_enrol number := 0;
  v_total_graded number := 0;
  v_total_sum number := 0;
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

        -- case to count the grade distribution
        case fn_letter_grade(rec.score)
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
    dbms_output.put_line('  Seats left : ' || fn_seats_left(v_course.course_id));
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
end;
/


-- test calls
begin
  pr_course_report('Computer Science');          -- positional
end;
/

begin
  pr_course_report(p_department => 'English');   -- named
end;
/

begin
  pr_course_report;                              -- no argument = all
end;
/
