-- ===========================================
-- Package : reg_util_pkg
-- Purpose : Helper functions and loading (R3, R5, R6, R10)
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
create or replace package reg_util_pkg is
    function letter_grade(p_score in number) return varchar2;
    function round_score(p_score in number) return number;
    function student_name(p_student_id in number) return varchar2;
    function student_name(p_first_name in varchar2, p_last_name in varchar2) return varchar2;
    function seats_left(p_course_id in number) return number;
    function seats_left(p_course_code in varchar2) return number;
    function format_rwf(p_amount in number) return varchar2;
end reg_util_pkg;
/

create or replace package body reg_util_pkg is

    -- Purpose : Converts a numeric score into a letter grade (A-F) or NULL
    -- Params  : p_score IN NUMBER
    -- Rules   : R6
    function letter_grade(p_score in number) return varchar2 is
    begin
        if p_score is null then
            return null;
        elsif p_score >= reg_constants_pkg.c_grade_a then
            return 'A';
        elsif p_score >= reg_constants_pkg.c_grade_b then
            return 'B';
        elsif p_score >= reg_constants_pkg.c_grade_c then
            return 'C';
        elsif p_score >= reg_constants_pkg.c_grade_d then
            return 'D';
        else
            return 'F';
        end if;
    end letter_grade;

    -- Purpose : Rounds a score to the nearest rounding step
    -- Params  : p_score IN NUMBER
    -- Rules   : R5
    function round_score(p_score in number) return number is
    begin
        if p_score is null then
            return null;
        end if;
        return round(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
    end round_score;

    -- Purpose : Retrieves a student's formatted full name by student ID
    -- Params  : p_student_id IN NUMBER
    -- Rules   : Helper
    function student_name(p_student_id in number) return varchar2 is
        v_first students.first_name%type;
        v_last  students.last_name%type;
    begin
        select first_name, last_name
        into v_first, v_last
        from students
        where student_id = p_student_id;

        return initcap(trim(v_first)) || ' ' || initcap(trim(v_last));
    exception
        when no_data_found then
            return 'Unknown student';
    end student_name;

    -- Purpose : Trims and formats first and last name into proper case
    -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    -- Rules   : Helper
    function student_name(p_first_name in varchar2, p_last_name in varchar2) return varchar2 is
    begin
        return initcap(trim(p_first_name)) || ' ' || initcap(trim(p_last_name));
    end student_name;

    -- Purpose : Calculates remaining seats in a course by course ID
    -- Params  : p_course_id IN NUMBER
    -- Rules   : R3
    function seats_left(p_course_id in number) return number is
        v_max    courses.max_students%type;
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
          and status = reg_constants_pkg.c_status_active;

        return v_max - v_active;
    exception
        when no_data_found then
            return null;
    end seats_left;

    -- Purpose : Calculates remaining seats by course code via seats_left(course_id)
    -- Params  : p_course_code IN VARCHAR2
    -- Rules   : R3
    function seats_left(p_course_code in varchar2) return number is
        v_course_id courses.course_id%type;
    begin
        select course_id
        into v_course_id
        from courses
        where course_code = p_course_code;

        return seats_left(v_course_id);
    exception
        when no_data_found then
            return null;
    end seats_left;

    -- Purpose : Formats a numeric currency amount as RWF text
    -- Params  : p_amount IN NUMBER
    -- Rules   : R10
    function format_rwf(p_amount in number) return varchar2 is
    begin
        if p_amount is null then
            return 'RWF 0';
        end if;
        return 'RWF ' || trim(to_char(round(p_amount), '999,999,999,999'));
    end format_rwf;

end reg_util_pkg;
/

-- Explanation:
-- Oracle determines which overloaded version of student_name or seats_left to run
-- by matching the number and data types of the arguments passed in the call.
-- Two versions that both accept a single NUMBER parameter would have identical
-- parameter signatures, causing a compile-time ambiguity error (PLS-00307) because
-- Oracle could not tell which routine the caller intended to invoke.

select
    s.student_id,
    reg_util_pkg.student_name(s.student_id) as name_by_id,
    reg_util_pkg.student_name(s.first_name, s.last_name) as name_by_parts,
    c.course_id,
    c.course_code,
    reg_util_pkg.seats_left(c.course_id) as seats_by_id,
    reg_util_pkg.seats_left(c.course_code) as seats_by_code,
    e.score as raw_score,
    reg_util_pkg.round_score(e.score) as rounded_score,
    reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) as calc_grade,
    reg_util_pkg.format_rwf(c.credits * reg_constants_pkg.c_tuition_per_credit) as course_tuition
from enrollments e
join students s on e.student_id = s.student_id
join courses c on e.course_id = c.course_id
where rownum <= 5;