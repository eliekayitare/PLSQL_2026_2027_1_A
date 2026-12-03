-- ============================================================
-- Assignment 6 | Phase 4: report_pkg with audit_report
-- Author: Rugema Bill Gates | ID: 28293
-- This RE-CREATES report_pkg with the new procedure added.
-- The Assignment 5 procedures stay exactly as they were.
-- ============================================================
set serveroutput on;

create or replace package report_pkg as

  function tuition_for_student(p_student_id in number) return number;
  function tuition_for_credits(p_credits in number) return number;
  procedure student_transcript(p_student_id in number);
  procedure course_report(p_department in varchar2 default null);

  -- NEW for Assignment 6
  procedure audit_report(p_since in timestamp default trunc(systimestamp));

end report_pkg;
/

create or replace package body report_pkg as

  -- ============ Assignment 5 procedures (unchanged) ============

  function tuition_for_credits(p_credits in number) return number is
  begin
    return nvl(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  end tuition_for_credits;

  function tuition_for_student(p_student_id in number) return number is
    v_credits number;
  begin
    select nvl(sum(c.credits), 0) into v_credits
    from   enrollments e
    join   courses c on c.course_id = e.course_id
    where  e.student_id = p_student_id
    and    e.status = reg_constants_pkg.c_enrollment_active;
    return tuition_for_credits(v_credits);
  end tuition_for_student;

  procedure student_transcript(p_student_id in number) is
    v_gpa     students.gpa%type;
    v_credits number := 0;
  begin
    begin
      select gpa into v_gpa from students where student_id = p_student_id;
    exception when no_data_found then
      dbms_output.put_line('Unknown student ' || p_student_id);
      return;
    end;

    dbms_output.put_line('===== Transcript: ' ||
                         reg_util_pkg.student_name(p_student_id) ||
                         ' (' || p_student_id || ') =====');

    for rec in (select c.course_code, c.course_name, c.credits,
                       e.score, e.grade, e.status
                from   enrollments e
                join   courses c on c.course_id = e.course_id
                where  e.student_id = p_student_id
                order  by c.course_code) loop
      dbms_output.put_line(rec.course_code || ' | ' || rec.course_name || ' | ' ||
                           rec.credits || ' credits | ' ||
                           nvl(to_char(rec.score), 'Not graded') || ' | ' ||
                           nvl(rec.grade, '-'));
      if rec.status = reg_constants_pkg.c_enrollment_active then
        v_credits := v_credits + rec.credits;
      end if;
    end loop;

    dbms_output.put_line('GPA          : ' || v_gpa);
    dbms_output.put_line('Total credits: ' || v_credits);
    dbms_output.put_line('Tuition      : ' ||
      reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  end student_transcript;

  procedure course_report(p_department in varchar2 default null) is
    cursor c_courses is
      select course_id, course_code, course_name, instructor
      from   courses
      where  p_department is null or department = p_department
      order  by course_code;

    cursor c_enrollments (p_course_id courses.course_id%type) is
      select score from enrollments where course_id = p_course_id;

    v_course  c_courses%rowtype;
    v_graded  number;
    v_sum     number;
    v_a       number;
    v_b       number;
    v_c       number;
    v_d       number;
    v_f       number;
    v_done    number := 0;
    v_tot_e   number := 0;
    v_tot_g   number := 0;
    v_tot_s   number := 0;
  begin
    dbms_output.put_line('===== Course report: ' ||
                         nvl(p_department, 'All departments') || ' =====');

    open c_courses;
    loop
      fetch c_courses into v_course;
      exit when c_courses%notfound;

      v_graded := 0; v_sum := 0;
      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

      for rec in c_enrollments(v_course.course_id) loop
        v_tot_e := v_tot_e + 1;
        if rec.score is not null then
          v_graded := v_graded + 1;
          v_sum    := v_sum + rec.score;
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

      v_done  := v_done + 1;
      v_tot_g := v_tot_g + v_graded;
      v_tot_s := v_tot_s + v_sum;

      dbms_output.put_line(v_course.course_code || ' - ' || v_course.course_name);
      dbms_output.put_line('  Instructor : ' || v_course.instructor);
      dbms_output.put_line('  Seats left : ' ||
        reg_util_pkg.seats_left(v_course.course_id));
      dbms_output.put_line('  Graded     : ' || v_graded);
      if v_graded > 0 then
        dbms_output.put_line('  Average    : ' || round(v_sum / v_graded, 1));
      else
        dbms_output.put_line('  Average    : no scores yet');
      end if;
      dbms_output.put_line('  Grades     : A=' || v_a || ' B=' || v_b ||
                           ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);
    end loop;
    close c_courses;

    if v_done = 0 then
      dbms_output.put_line('No courses found for ' || p_department);
    else
      dbms_output.put_line('TOTAL ' || nvl(p_department, 'All departments') || ': ' ||
        v_done || ' courses, ' || v_tot_e || ' enrollments, ' ||
        v_tot_g || ' graded, average ' ||
        case when v_tot_g > 0 then to_char(round(v_tot_s / v_tot_g, 1))
             else 'n/a' end);
    end if;
  end course_report;

  -- ============ NEW: audit_report (Phase 4) ============

  procedure audit_report(p_since in timestamp default trunc(systimestamp)) is
    cursor c_enrollments is
      select distinct a.enrollment_id
      from   enrollment_audit a
      where  a.changed_at >= p_since
      order  by a.enrollment_id;

    cursor c_changes(p_enrollment_id number) is
      select a.action, a.old_score, a.new_score,
             a.old_grade, a.new_grade, a.changed_by, a.changed_at, a.audit_id
      from   enrollment_audit a
      where  a.enrollment_id = p_enrollment_id
      and    a.changed_at >= p_since
      order  by a.changed_at, a.audit_id;

    v_eid    number;
    v_name   varchar2(101);
    v_code   varchar2(10);
    v_ins    number := 0;
    v_upd    number := 0;
    v_del    number := 0;
  begin
    open c_enrollments;
    loop
      fetch c_enrollments into v_eid;
      exit when c_enrollments%notfound;

      begin
        select s.first_name || ' ' || s.last_name, c.course_code
        into   v_name, v_code
        from   enrollments e
        join   students s on s.student_id = e.student_id
        join   courses  c on c.course_id  = e.course_id
        where  e.enrollment_id = v_eid;
      exception when no_data_found then
        v_name := '(deleted)';
        v_code := '(deleted)';
      end;

      dbms_output.put_line('Enrollment ' || v_eid || ' | ' ||
                           v_name || ' | ' || v_code);

      for r in c_changes(v_eid) loop
        v_ins := v_ins + case when r.action = 'I' then 1 else 0 end;
        v_upd := v_upd + case when r.action = 'U' then 1 else 0 end;
        v_del := v_del + case when r.action = 'D' then 1 else 0 end;

        dbms_output.put_line(
          r.action || ' | score ' || nvl(to_char(r.old_score),'-') || ' -> ' ||
          nvl(to_char(r.new_score),'-') || ' | grade ' ||
          nvl(r.old_grade,'-') || ' -> ' || nvl(r.new_grade,'-') ||
          ' | by ' || r.changed_by || ' at ' ||
          to_char(r.changed_at, 'HH24:MI:SS'));
      end loop;
    end loop;
    close c_enrollments;

    dbms_output.put_line('Inserts: ' || v_ins ||
                         ' Updates: ' || v_upd ||
                         ' Deletes: ' || v_del);
  end audit_report;

end report_pkg;
/