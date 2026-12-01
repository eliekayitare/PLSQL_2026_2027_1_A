-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition calculation and printed reports
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report,
--           audit_report (new in Assignment 6)
-- Rules   : R3, R6, R7, R10
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
set serveroutput on size unlimited
set linesize 200

create or replace package report_pkg is

  function tuition_for_credits (p_credits in number) return number;

  function tuition_for_student (p_student_id in number) return number;

  procedure student_transcript (p_student_id in number);

  procedure course_report (p_department in varchar2 default null);

  procedure audit_report (p_since in timestamp default trunc(systimestamp));

end report_pkg;
/

create or replace package body report_pkg is

  -- ---------------------------------------------
  -- FUNCTION tuition_for_credits
  -- Purpose : credits * the tuition rate constant
  -- Params  : p_credits IN NUMBER
  -- Rules   : R10
  -- ---------------------------------------------
  function tuition_for_credits (p_credits in number) return number is
  begin
    return nvl(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  end tuition_for_credits;

  -- ---------------------------------------------
  -- FUNCTION tuition_for_student
  -- Purpose : tuition of the student's Active enrollments; it calls
  --           tuition_for_credits. Reads only, usable in a SELECT.
  -- Params  : p_student_id IN NUMBER
  -- Rules   : R10
  -- ---------------------------------------------
  function tuition_for_student (p_student_id in number) return number is
    v_credits number;
  begin
    select nvl(sum(c.credits), 0) into v_credits
    from   enrollments e
    join   courses c on c.course_id = e.course_id
    where  e.student_id = p_student_id
    and    e.status     = reg_constants_pkg.c_enrollment_active;

    return tuition_for_credits(v_credits);
  end tuition_for_student;

  -- ---------------------------------------------
  -- PROCEDURE student_transcript
  -- Purpose : one line per course of the student, then GPA, total credits
  --           (Active enrollments) and tuition
  -- Params  : p_student_id IN NUMBER
  -- Rules   : R10 (through tuition_for_student)
  -- ---------------------------------------------
  procedure student_transcript (p_student_id in number) is
    v_gpa     students.gpa%type;
    v_credits number := 0;
    v_found   boolean := false;
  begin
    begin
      select gpa into v_gpa from students where student_id = p_student_id;
    exception
      when no_data_found then
        dbms_output.put_line('Student ' || p_student_id || ' not found.');
        return;
    end;

    dbms_output.put_line('===== TRANSCRIPT: ' ||
                         reg_util_pkg.student_name(p_student_id) ||
                         ' (' || p_student_id || ') =====');

    for r in (select c.course_code, c.course_name, c.credits,
                     e.score, e.status
              from   enrollments e
              join   courses c on c.course_id = e.course_id
              where  e.student_id = p_student_id
              order by c.course_code) loop
      v_found := true;
      dbms_output.put_line(rpad(r.course_code, 9) || rpad(r.course_name, 32) ||
                           lpad(r.credits, 2) || ' cr  ' ||
                           rpad(nvl(to_char(r.score), 'Not graded'), 11) ||
                           nvl(reg_util_pkg.letter_grade(r.score), '-'));
      if r.status = reg_constants_pkg.c_enrollment_active then
        v_credits := v_credits + nvl(r.credits, 0);
      end if;
    end loop;

    if not v_found then
      dbms_output.put_line('(no enrollments)');
    end if;

    dbms_output.put_line('GPA           : ' || nvl(to_char(v_gpa, 'FM0.00'), 'n/a'));
    dbms_output.put_line('Total credits : ' || v_credits);
    dbms_output.put_line('Tuition       : ' ||
                         reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  end student_transcript;

  -- ---------------------------------------------
  -- PROCEDURE course_report
  -- Purpose : per course: seats left and the A-F distribution (plus the
  --           ungraded count); NULL department means all departments
  -- Params  : p_department IN VARCHAR2 DEFAULT NULL
  -- Rules   : R3 (through seats_left), R6 (through letter_grade)
  -- ---------------------------------------------
  procedure course_report (p_department in varchar2 default null) is

    -- explicit outer cursor
    cursor c_courses is
      select course_id, course_code, course_name
      from   courses
      where  p_department is null or department = p_department
      order by course_code;

    -- inner cursor with a parameter
    cursor c_enr (p_course_id courses.course_id%type) is
      select score from enrollments where course_id = p_course_id;

    v_course  c_courses%rowtype;
    v_a number; v_b number; v_c number; v_d number; v_f number; v_none number;
    t_courses number := 0;
  begin
    dbms_output.put_line('===== COURSE REPORT: ' ||
                         nvl(p_department, 'ALL DEPARTMENTS') || ' =====');
    open c_courses;
    loop
      fetch c_courses into v_course;
      exit when c_courses%notfound;

      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_none := 0;

      for r in c_enr(v_course.course_id) loop
        case reg_util_pkg.letter_grade(r.score)
          when 'A' then v_a := v_a + 1;
          when 'B' then v_b := v_b + 1;
          when 'C' then v_c := v_c + 1;
          when 'D' then v_d := v_d + 1;
          when 'F' then v_f := v_f + 1;
          else          v_none := v_none + 1;       -- NULL score: not graded
        end case;
      end loop;

      dbms_output.put_line(rpad(v_course.course_code, 9) ||
                           rpad(v_course.course_name, 30) ||
                           ' Seats left: ' || reg_util_pkg.seats_left(v_course.course_id) ||
                           ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c ||
                           ' D:' || v_d || ' F:' || v_f || ' | Ungraded: ' || v_none);
      t_courses := t_courses + 1;
    end loop;
    close c_courses;

    dbms_output.put_line('--- ' || t_courses || ' course(s) ---');
  exception
    when others then
      if c_courses%isopen then close c_courses; end if;
      raise;
  end course_report;

  -- ---------------------------------------------
  -- PROCEDURE audit_report
  -- Purpose : prints the ENROLLMENT_AUDIT rows written since p_since, grouped by
  --           enrollment, then the number of inserts, updates and deletes.
  -- Params  : p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP) (today, 00:00)
  -- Rules   : R7
  -- ---------------------------------------------
  procedure audit_report (p_since in timestamp default trunc(systimestamp)) is

    -- explicit outer cursor: the distinct enrollments with audit rows since p_since
    cursor c_enr is
      select distinct a.enrollment_id, a.student_id, a.course_id, c.course_code
      from   enrollment_audit a
      left join courses c on c.course_id = a.course_id
      where  a.changed_at >= p_since
      order by a.enrollment_id;

    -- inner cursor with a parameter: the audit rows of one enrollment, in the order they happened
    cursor c_chg (p_enrollment_id enrollment_audit.enrollment_id%type) is
      select audit_id, action, old_status, new_status, old_score, new_score,
             old_grade, new_grade, changed_by, changed_at
      from   enrollment_audit
      where  enrollment_id = p_enrollment_id
      and    changed_at   >= p_since
      order by changed_at, audit_id;

    v_enr        c_enr%rowtype;
    v_status_txt varchar2(60);
    v_inserts    number := 0;
    v_updates    number := 0;
    v_deletes    number := 0;
    v_enrolls    number := 0;
  begin
    dbms_output.put_line('===== AUDIT REPORT since ' ||
                         to_char(p_since, 'YYYY-MM-DD HH24:MI:SS') || ' =====');
    open c_enr;
    loop
      fetch c_enr into v_enr;
      exit when c_enr%notfound;

      v_enrolls := v_enrolls + 1;
      dbms_output.put_line('Enrollment ' || v_enr.enrollment_id || ' | ' ||
                           reg_util_pkg.student_name(v_enr.student_id) || ' | ' ||
                           nvl(v_enr.course_code, '?'));

      for r in c_chg(v_enr.enrollment_id) loop
        -- the status is shown only when it changed
        v_status_txt := case when nvl(r.old_status, '~') <> nvl(r.new_status, '~')
                             then 'status ' || nvl(r.old_status, '-') || ' -> ' ||
                                  nvl(r.new_status, '-') || ' | '
                        end;
        dbms_output.put_line('  ' || r.action || ' | ' || v_status_txt ||
          'score ' || nvl(to_char(r.old_score, 'FM990.0'), '-') || ' -> ' ||
                      nvl(to_char(r.new_score, 'FM990.0'), '-') ||
          ' | grade ' || nvl(r.old_grade, '-') || ' -> ' || nvl(r.new_grade, '-') ||
          ' | by ' || r.changed_by || ' at ' || to_char(r.changed_at, 'HH24:MI:SS'));

        v_inserts := v_inserts + case when r.action = 'I' then 1 else 0 end;
        v_updates := v_updates + case when r.action = 'U' then 1 else 0 end;
        v_deletes := v_deletes + case when r.action = 'D' then 1 else 0 end;
      end loop;
    end loop;
    close c_enr;

    if v_enrolls = 0 then
      dbms_output.put_line('(no audit rows since this time)');
    end if;
    dbms_output.put_line('--- Enrollments: ' || v_enrolls || ' | Inserts: ' || v_inserts ||
                         ' | Updates: ' || v_updates || ' | Deletes: ' || v_deletes || ' ---');
  exception
    when others then
      if c_enr%isopen then close c_enr; end if;
      raise;
  end audit_report;

end report_pkg;
/

show errors

-- ===== Checks =====
-- The old routines still work after the package was re-created
select report_pkg.tuition_for_student(1001) as tuition_1001 from dual;

-- audit_report with the default start time (the audit table is empty at this point)
begin report_pkg.audit_report; end;
/

-- status of the package after the change
column object_name format a20
select object_name, object_type, status
from   user_objects
where  object_name = 'REPORT_PKG'
order by object_type;
