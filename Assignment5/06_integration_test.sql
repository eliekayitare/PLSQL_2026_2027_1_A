-- ===========================================
-- SCRIPT  : 06_integration_test.sql
-- Purpose : exercises all four packages end to end and prints PASS/FAIL
--           lines. Everything is rolled back at the end, so the data and
--           REGISTRAR_LOG are left exactly as they were.
-- Covers  : reg_constants_pkg, reg_util_pkg, registrar_pkg, report_pkg
-- Note    : test rows are picked from your data with queries, so the
--           script does not depend on fixed IDs (except student 1001
--           for the report checks, as in the Phase 0 baseline).
-- Author  : Karengera Fred | ID: 28372
-- ===========================================

set serveroutput on size unlimited;
set linesize 200;

-- ---------------------------------------------------------------
-- Part A: reg_constants_pkg and reg_util_pkg
-- ---------------------------------------------------------------
declare
  v_code  courses.course_code%type;
  v_id    courses.course_id%type;
  v_sid   students.student_id%type;
  v_first students.first_name%type;
  v_last  students.last_name%type;

  procedure check_eq(p_label in varchar2, p_actual in varchar2, p_expected in varchar2) is
  begin
    dbms_output.put_line(
      case when p_actual = p_expected or (p_actual is null and p_expected is null)
           then 'PASS  ' else 'FAIL  ' end
      || p_label || ' -> got [' || p_actual || '] expected [' || p_expected || ']');
  end;
begin
  dbms_output.put_line('===== A. constants and utilities =====');

  check_eq('tuition_per_credit()', to_char(reg_constants_pkg.tuition_per_credit), '150000');

  -- R6: boundaries of every letter grade
  check_eq('letter_grade(100)',  reg_util_pkg.letter_grade(100),  'A');
  check_eq('letter_grade(90)',   reg_util_pkg.letter_grade(90),   'A');
  check_eq('letter_grade(89.5)', reg_util_pkg.letter_grade(89.5), 'B');
  check_eq('letter_grade(80)',   reg_util_pkg.letter_grade(80),   'B');
  check_eq('letter_grade(79.5)', reg_util_pkg.letter_grade(79.5), 'C');
  check_eq('letter_grade(70)',   reg_util_pkg.letter_grade(70),   'C');
  check_eq('letter_grade(69.5)', reg_util_pkg.letter_grade(69.5), 'D');
  check_eq('letter_grade(60)',   reg_util_pkg.letter_grade(60),   'D');
  check_eq('letter_grade(59.5)', reg_util_pkg.letter_grade(59.5), 'F');
  check_eq('letter_grade(0)',    reg_util_pkg.letter_grade(0),    'F');
  check_eq('letter_grade(NULL)', reg_util_pkg.letter_grade(null), null);

  -- R5: rounding to the nearest 0.5
  check_eq('round_score(87.3)', to_char(reg_util_pkg.round_score(87.3)), '87.5');
  check_eq('round_score(87.2)', to_char(reg_util_pkg.round_score(87.2)), '87');
  check_eq('round_score(90)',   to_char(reg_util_pkg.round_score(90)),   '90');

  -- student_name: both overloads
  check_eq('student_name(999999)', reg_util_pkg.student_name(999999), 'Unknown student');
  check_eq('student_name(''  alice '', ''JOHNSON'')',
           reg_util_pkg.student_name('  alice ', 'JOHNSON'), 'Alice Johnson');

  select student_id, first_name, last_name
  into v_sid, v_first, v_last
  from students
  order by student_id
  fetch first 1 row only;
  check_eq('student_name(' || v_sid || ') = first + last',
           reg_util_pkg.student_name(v_sid), v_first || ' ' || v_last);

  -- R3: both seats_left overloads must agree
  select course_id, course_code
  into v_id, v_code
  from courses
  order by course_id
  fetch first 1 row only;
  check_eq('seats_left(' || v_id || ') = seats_left(''' || v_code || ''')',
           to_char(reg_util_pkg.seats_left(v_id)), to_char(reg_util_pkg.seats_left(v_code)));
  check_eq('seats_left(999999) unknown course',   to_char(reg_util_pkg.seats_left(999999)), null);
  check_eq('seats_left(''NOPE000'') unknown code', to_char(reg_util_pkg.seats_left('NOPE000')), null);

  -- format_rwf
  check_eq('format_rwf(1500000)', reg_util_pkg.format_rwf(1500000), 'RWF 1,500,000');
  check_eq('format_rwf(0)',       reg_util_pkg.format_rwf(0),       'RWF 0');
  check_eq('format_rwf(NULL)',    reg_util_pkg.format_rwf(null),    null);
end;
/

-- ---------------------------------------------------------------
-- Part B: registrar_pkg (enroll, score, GPA, session counters)
-- ---------------------------------------------------------------
declare
  v_sid     students.student_id%type;
  v_cid     courses.course_id%type;
  v_code    courses.course_code%type;
  v_eid     enrollments.enrollment_id%type;
  v_msg     varchar2(400);
  v_old_gpa number;
  v_new_gpa number;
  v_logs0   number;
  v_logs1   number;

  procedure show(p_label in varchar2, p_msg in varchar2) is
  begin
    dbms_output.put_line(rpad(p_label, 42) || ' -> ' || p_msg);
  end;
begin
  dbms_output.put_line('===== B. registrar_pkg =====');
  registrar_pkg.reset_session;

  select count(*) into v_logs0 from registrar_log;

  -- Rejections (R1/R2 order: student, course ...)
  registrar_pkg.enroll_student(999999, 1, v_msg);
  show('enroll unknown student (expect STUDENT NOT FOUND)', v_msg);

  registrar_pkg.enroll_student(1001, 'NOPE000', v_msg);
  show('enroll unknown code (expect COURSE NOT FOUND)', v_msg);

  registrar_pkg.enroll_student(1001, 999999, v_msg);
  show('enroll unknown course ID (expect COURSE NOT FOUND)', v_msg);

  -- Find an Active student and a non-restricted course with a free seat
  -- and no existing enrollment, so a valid enrollment can be tested.
  select s.student_id, c.course_id, c.course_code
  into v_sid, v_cid, v_code
  from students s
  cross join courses c
  where s.status = reg_constants_pkg.c_student_active
  and not exists (select 1 from enrollments e
                  where e.student_id = s.student_id and e.course_id = c.course_id)
  and nvl(reg_util_pkg.seats_left(c.course_id), 0) > 0
  and regexp_substr(c.course_code, '[0-9]') <> reg_constants_pkg.c_restricted_level
  order by s.student_id, c.course_id
  fetch first 1 row only;

  registrar_pkg.enroll_student(v_sid, v_cid, v_msg);
  show('enroll ' || v_sid || ' in ' || v_code || ' (expect Enrolled)', v_msg);

  registrar_pkg.enroll_student(v_sid, v_code, v_msg);
  show('enroll again by code (expect ALREADY ENROLLED)', v_msg);

  -- Scores
  select enrollment_id into v_eid
  from enrollments
  where student_id = v_sid and course_id = v_cid;

  registrar_pkg.record_score(v_eid, 87.3, v_msg);
  show('record_score 87.3 (expect 87.5 (B))', v_msg);

  registrar_pkg.record_score(v_eid, 101, v_msg);
  show('record_score 101 (expect Rejected)', v_msg);

  registrar_pkg.record_score(v_eid, -1, v_msg);
  show('record_score -1 (expect Rejected)', v_msg);

  registrar_pkg.record_score(v_eid, null, v_msg);
  show('record_score NULL (expect Rejected)', v_msg);

  registrar_pkg.record_score(999999999, 80, v_msg);
  show('record_score unknown enrollment (expect not found)', v_msg);

  -- GPA
  registrar_pkg.recalculate_gpa(v_sid, v_old_gpa, v_new_gpa);
  show('recalculate_gpa ' || v_sid,
       'old=' || nvl(to_char(v_old_gpa), 'none') || ' new=' || nvl(to_char(v_new_gpa), 'none'));

  registrar_pkg.recalculate_gpa(999999, v_old_gpa, v_new_gpa);
  show('recalculate_gpa unknown student (expect none/none)',
       'old=' || nvl(to_char(v_old_gpa), 'none') || ' new=' || nvl(to_char(v_new_gpa), 'none'));

  -- R8: every call above must have left a log row
  select count(*) into v_logs1 from registrar_log;
  dbms_output.put_line(case when v_logs1 - v_logs0 >= 10 then 'PASS  ' else 'FAIL  ' end ||
                       'log rows added: ' || (v_logs1 - v_logs0) || ' (expected at least 10)');

  -- Session counters. Expected: enrolled 1, rejected 4, scores saved 1, scores rejected 4.
  registrar_pkg.print_session_summary;
  registrar_pkg.reset_session;
  dbms_output.put_line('-- after reset_session (all counters should be 0):');
  registrar_pkg.print_session_summary;
end;
/

-- ---------------------------------------------------------------
-- Part C: report_pkg
-- ---------------------------------------------------------------
declare
  v_expected number;

  procedure check_eq(p_label in varchar2, p_actual in varchar2, p_expected in varchar2) is
  begin
    dbms_output.put_line(
      case when p_actual = p_expected or (p_actual is null and p_expected is null)
           then 'PASS  ' else 'FAIL  ' end
      || p_label || ' -> got [' || p_actual || '] expected [' || p_expected || ']');
  end;
begin
  dbms_output.put_line('===== C. report_pkg =====');

  check_eq('tuition_for_credits(12)',   to_char(report_pkg.tuition_for_credits(12)), '1800000');
  check_eq('tuition_for_credits(NULL)', to_char(report_pkg.tuition_for_credits(null)), '0');

  -- Same figure as the Phase 0 baseline query (Active enrollments only, R10)
  select nvl(sum(c.credits), 0) * reg_constants_pkg.tuition_per_credit
  into v_expected
  from enrollments e
  join courses c on c.course_id = e.course_id
  where e.student_id = 1001
  and e.status = 'Active';
  check_eq('tuition_for_student(1001) = baseline',
           to_char(report_pkg.tuition_for_student(1001)), to_char(v_expected));

  check_eq('tuition_for_student(999999)', to_char(report_pkg.tuition_for_student(999999)), '0');

  report_pkg.student_transcript(1001);
  report_pkg.student_transcript(999999);      -- expect: Unknown student 999999
  report_pkg.course_report('Computer Science');
  report_pkg.course_report('No Such Department');  -- expect: No courses found
  report_pkg.course_report;                    -- all departments
end;
/

-- Compare the Computer Science block above with the Phase 0 baseline
-- grade distribution (the A..F and ungraded counts must match).
select c.course_code,
       count(case when e.score >= 90 then 1 end) as a_count,
       count(case when e.score >= 80 and e.score < 90 then 1 end) as b_count,
       count(case when e.score >= 70 and e.score < 80 then 1 end) as c_count,
       count(case when e.score >= 60 and e.score < 70 then 1 end) as d_count,
       count(case when e.score < 60 then 1 end) as f_count,
       count(case when e.enrollment_id is not null and e.score is null then 1 end) as ungraded
from courses c
left join enrollments e on e.course_id = c.course_id
where c.department = 'Computer Science'
group by c.course_id, c.course_code
order by c.course_code;

-- ---------------------------------------------------------------
-- Clean-up: undo every change made by this test (R9: the packages
-- never commit, so a rollback removes enrollments, scores, GPA
-- changes and log rows).
-- ---------------------------------------------------------------
rollback;
