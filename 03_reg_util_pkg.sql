-- ===========================================
-- package : reg_util_pkg
-- purpose : shared read-only helper functions (r5, r6)
-- public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf, course_fee
-- author  : [Alliance] | id: [28756]
-- ===========================================

create or replace package reg_util_pkg as
    function letter_grade(p_score in number) return varchar2;
    function round_score(p_score in number) return number;
    function student_name(p_student_id in number) return varchar2;
    function student_name(p_first_name in varchar2, p_last_name in varchar2) return varchar2;
    function seats_left(p_course_id in number) return number;
    function seats_left(p_course_code in varchar2) return number;
    function format_rwf(p_amount in number) return varchar2;
    function course_fee(p_credits in number) return varchar2;
end reg_util_pkg;
/
show errors

create or replace package body reg_util_pkg as

    -- ---------------------------------------------------------
    -- letter_grade
    -- ---------------------------------------------------------
    function letter_grade(p_score in number) return varchar2 is
    begin
        return case
            when p_score is null then null
            when p_score >= reg_constants_pkg.c_grade_a_min then 'A'
            when p_score >= reg_constants_pkg.c_grade_b_min then 'B'
            when p_score >= reg_constants_pkg.c_grade_c_min then 'C'
            when p_score >= reg_constants_pkg.c_grade_d_min then 'D'
            else 'F'
        end;
    end letter_grade;

    -- ---------------------------------------------------------
    -- round_score
    -- ---------------------------------------------------------
    function round_score(p_score in number) return number is
    begin
        return round(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
    end round_score;

    -- ---------------------------------------------------------
    -- student_name (version 1)
    -- ---------------------------------------------------------
    function student_name(p_student_id in number) return varchar2 is
        v_name varchar2(200);
    begin
        select first_name || ' ' || last_name
          into v_name
          from students
         where student_id = p_student_id;

        return v_name;
    exception
        when no_data_found then
            return 'Unknown student';
    end student_name;

    -- ---------------------------------------------------------
    -- student_name (version 2)
    -- ---------------------------------------------------------
    function student_name(p_first_name in varchar2, p_last_name in varchar2) return varchar2 is
    begin
        return initcap(trim(p_first_name)) || ' ' || initcap(trim(p_last_name));
    end student_name;

    -- ---------------------------------------------------------
    -- seats_left (version 1)
    -- ---------------------------------------------------------
    function seats_left(p_course_id in number) return number is
        v_max    number;
        v_active number;
    begin
        select max_students
          into v_max
          from courses
         where course_id = p_course_id;

        select count(*)
          into v_active
          from enrollments
         where course_id = p_course_id
           and status = reg_constants_pkg.c_enroll_active;

        return v_max - v_active;
    exception
        when no_data_found then
            return null;
    end seats_left;

    -- ---------------------------------------------------------
    -- seats_left (version 2)
    -- ---------------------------------------------------------
    function seats_left(p_course_code in varchar2) return number is
        v_course_id number;
    begin
        select course_id
          into v_course_id
          from courses
         where upper(course_code) = upper(trim(p_course_code));

        return seats_left(v_course_id);
    exception
        when no_data_found then
            return null;
    end seats_left;

    -- ---------------------------------------------------------
    -- format_rwf
    -- ---------------------------------------------------------
    function format_rwf(p_amount in number) return varchar2 is
    begin
        return 'RWF ' || trim(to_char(nvl(p_amount, 0), 'fm999,999,999,990'));
    end format_rwf;

    -- ---------------------------------------------------------
    -- course_fee (reads constant inside PL/SQL so SQL can use it)
    -- ---------------------------------------------------------
    function course_fee(p_credits in number) return varchar2 is
    begin
        return format_rwf(p_credits * reg_constants_pkg.c_tuition_per_credit);
    end course_fee;

end reg_util_pkg;
/
show errors

-- ===========================================
-- proof: every function used inside one select, on real rows
-- ===========================================
select s.student_id,
       reg_util_pkg.student_name(s.student_id) as name_v1,
       reg_util_pkg.student_name(s.first_name, s.last_name) as name_v2,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id) as seats_by_id,
       reg_util_pkg.seats_left(c.course_code) as seats_by_code,
       e.score,
       reg_util_pkg.round_score(e.score) as rounded_score,
       reg_util_pkg.letter_grade(e.score) as letter,
       reg_util_pkg.course_fee(c.credits) as course_fee
  from enrollments e
  join students s on s.student_id = e.student_id
  join courses c  on c.course_id  = e.course_id
 where s.student_id between 1001 and 1010
 order by s.student_id, c.course_code;

-- ===========================================
-- extra checks
-- ===========================================
select reg_util_pkg.student_name(999999) as unknown_student,
       reg_util_pkg.student_name('  aLICE ', ' mUGISHA  ') as proper_case,
       reg_util_pkg.round_score(87.3) as round_87_3,
       reg_util_pkg.letter_grade(null) as null_grade,
       reg_util_pkg.seats_left(103) as seats_103,
       reg_util_pkg.seats_left('CS202') as seats_cs202,
       reg_util_pkg.seats_left('XX999') as seats_missing,
       reg_util_pkg.format_rwf(1500000) as rwf
  from dual;
