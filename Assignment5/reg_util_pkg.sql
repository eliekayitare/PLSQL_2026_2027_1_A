
create or replace package reg_util_pkg as

    function letter_grade(p_score number)
        return varchar2 deterministic;

    function round_score(p_score number)
        return number deterministic;

    function student_name(p_student_id number)
        return varchar2;

    function student_name(
        p_first_name varchar2,
        p_last_name varchar2
    ) return varchar2 deterministic;

    function seats_left(p_course_id number)
        return number;

    function seats_left(p_course_code varchar2)
        return number;

    function format_rwf(p_amount number)
        return varchar2 deterministic;

end reg_util_pkg;
/

create or replace package body reg_util_pkg as

    function letter_grade(p_score number)
        return varchar2 deterministic
    is
    begin
        if p_score is null then
            return null;
        elsif p_score >= reg_constants_pkg.c_min_grade_a then
            return 'A';
        elsif p_score >= reg_constants_pkg.c_min_grade_b then
            return 'B';
        elsif p_score >= reg_constants_pkg.c_min_grade_c then
            return 'C';
        elsif p_score >= reg_constants_pkg.c_min_grade_d then
            return 'D';
        else
            return 'F';
        end if;
    end letter_grade;

    function round_score(p_score number)
        return number deterministic
    is
    begin
        if p_score is null then
            return null;
        end if;

        return round(
            p_score / reg_constants_pkg.c_score_step
        ) * reg_constants_pkg.c_score_step;
    end round_score;

    function student_name(p_student_id number)
        return varchar2
    is
        v_first_name students.first_name%type;
        v_last_name students.last_name%type;
    begin
        select first_name, last_name
        into v_first_name, v_last_name
        from students
        where student_id = p_student_id;

        return student_name(v_first_name, v_last_name);
    end student_name;

    function student_name(
        p_first_name varchar2, p_last_name varchar2
    ) return varchar2 deterministic
    is
    begin
        return initcap( trim(p_first_name) || ' ' || trim(p_last_name));

    end student_name;

    function seats_left(p_course_id number)
        return number
    is
        v_max_students number; v_enrolled number;
    begin
        select max_students
        into v_max_students
        from courses
        where course_id = p_course_id;

        select count(*)
        into v_enrolled
        from enrollments
        where course_id = p_course_id
          and status = reg_constants_pkg.c_status_active;

        return greatest(v_max_students - v_enrolled, 0);
    end seats_left;

    function seats_left(p_course_code varchar2)
        return number
    is
        v_course_id courses.course_id%type;
    begin
        select course_id
        into v_course_id
        from courses
        where upper(course_code) = upper(p_course_code);

        return seats_left(v_course_id);
    end seats_left;

    function format_rwf(p_amount number)
        return varchar2 deterministic
    is
    begin
        if p_amount is null then
            return null;
        end if;

        return 'RWF ' || trim(
            to_char(
                p_amount,
                'FM999,999,999,999,990'
            )

            
        );
    end format_rwf;



end reg_util_pkg;
/
