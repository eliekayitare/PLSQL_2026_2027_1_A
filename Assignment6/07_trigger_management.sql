-- ============================================================================
-- SCRIPT  : 07_trigger_management.sql
-- Purpose : Phase 5 - Repair legacy grade mismatches using controlled trigger
--           management, verify all 8 triggers ENABLED, and re-run baseline checks
-- Author  : Kelly Tuyisenge | ID: 28417
-- ============================================================================
set serveroutput on size unlimited
set linesize 220

-- 1. Temporarily disable audit/score triggers during controlled legacy data repair,
--    re-enable immediately, and commit clean baseline state
alter trigger trg_enrollments_score disable;
alter trigger trg_enrollments_audit disable;

update enrollments
   set score = reg_util_pkg.round_score(score),
       grade = reg_util_pkg.letter_grade(reg_util_pkg.round_score(score))
 where score is not null
   and (score <> reg_util_pkg.round_score(score)
        or nvl(grade, '~') <> reg_util_pkg.letter_grade(reg_util_pkg.round_score(score)));

alter trigger trg_enrollments_score enable;
alter trigger trg_enrollments_audit enable;

commit;

-- 2. Verify all 8 Assignment 6 triggers are ENABLED and VALID
select trigger_name, table_name, trigger_type, triggering_event, status
from user_triggers
where trigger_name in (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_MAINTENANCE',
    'TRG_ENROLLMENTS_CAPACITY'
)
order by table_name, trigger_name;

-- 3. Re-run Phase 0 Baseline Queries (all three must now return 0 rows)
prompt === AFTER CLEANUP - BASELINE 1: GRADE MISMATCHES ===
select e.enrollment_id,
       s.first_name || ' ' || s.last_name as student_name,
       c.course_code,
       e.score,
       e.grade as stored_grade,
       reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) as correct_grade
from enrollments e
join students s on s.student_id = e.student_id
join courses c on c.course_id = e.course_id
where e.score is not null
  and nvl(e.grade, '~') <> reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score))
order by e.enrollment_id;

prompt === AFTER CLEANUP - BASELINE 2: CAPACITY CHECK ===
select c.course_id,
       c.course_code,
       c.course_name,
       c.max_students,
       count(e.enrollment_id) as active_enrolled
from courses c
join enrollments e on e.course_id = c.course_id
where e.status = 'Active'
group by c.course_id, c.course_code, c.course_name, c.max_students
having count(e.enrollment_id) > c.max_students
order by c.course_code;

prompt === AFTER CLEANUP - BASELINE 3: STUDENT FORMATTING CHECK ===
select student_id, first_name, last_name, email, status
from students
where email <> lower(trim(email))
   or first_name <> initcap(trim(first_name))
   or last_name <> initcap(trim(last_name))
order by student_id;
