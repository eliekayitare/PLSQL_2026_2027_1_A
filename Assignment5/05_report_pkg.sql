-- ===========================================
-- package body : report_pkg
-- purpose     : tuition, transcript and course reports
-- rules       : r10
-- public      : tuition_for_student, tuition_for_credits,
--               student_transcript, course_report
-- author      : irakoze kabera bruno
-- id          : 20251sen296
-- ===========================================

create or replace package body report_pkg as

    -- ===========================================
    -- function : tuition_for_credits
    -- purpose  : calculates tuition using credit hours
    -- ===========================================

    function tuition_for_credits (
        p_credits in number
    )
    return number
    is
    begin
        return nvl(p_credits, 0) *
               reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;


    -- ===========================================
    -- function : tuition_for_student
    -- purpose  : calculates tuition for active enrollments
    -- rule     : r10
    -- ===========================================

    function tuition_for_student (
        p_student_id in number
    )
    return number
    is
        cr number;
    begin
        select nvl(sum(c.credits), 0)
        into cr
        from enrollments e
        join courses c
            on c.course_id = e.course_id
        where e.student_id = p_student_id
          and e.status = 'Active';

        return tuition_for_credits(cr);

    end tuition_for_student;


    -- ===========================================
    -- procedure : student_transcript
    -- purpose   : displays a student's transcript
    -- ===========================================

    procedure student_transcript (
        p_student_id in number
    )
    is
        cr number := 0;
        gp number;
    begin
        select gpa
        into gp
        from students
        where student_id = p_student_id;

        for r in (
            select c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            from enrollments e
            join courses c
                on c.course_id = e.course_id
            where e.student_id = p_student_id
            order by c.course_code
        )
        loop
            dbms_output.put_line(
                r.course_code || ' | ' ||
                r.course_name || ' | ' ||
                r.credits || ' | ' ||
                nvl(to_char(r.score), 'Not graded') || ' | ' ||
                nvl(r.grade, '-')
            );

            cr := cr + r.credits;
        end loop;

        dbms_output.put_line(
            'GPA=' || gp ||
            ' Credits=' || cr ||
            ' Tuition=' ||
            reg_util_pkg.format_rwf(
                tuition_for_student(p_student_id)
            )
        );

    end student_transcript;


    -- ===========================================
    -- procedure : course_report
    -- purpose   : displays course enrollment and grade summary
    -- ===========================================

    procedure course_report (
        p_department in varchar2 default null
    )
    is

        -- cursor for selecting courses
        cursor cc is
            select course_id,
                   course_code
            from courses
            where p_department is null
               or lower(department) = lower(p_department)
            order by course_code;

        -- cursor for selecting active enrollment scores
        cursor ee (
            pid number
        )
        is
            select score
            from enrollments
            where course_id = pid
              and status = 'Active';

        id number;
        cd varchar2(30);

        a number;
        b number;
        c number;
        d number;
        f number;
        u number;

        g varchar2(1);

    begin

        open cc;

        loop

            fetch cc
            into id, cd;

            exit when cc%notfound;

            -- reset counters for each course
            a := 0;
            b := 0;
            c := 0;
            d := 0;
            f := 0;
            u := 0;

            -- process enrollments for current course
            for x in ee(id)
            loop

                if x.score is null then

                    u := u + 1;

                else

                    g := reg_util_pkg.letter_grade(x.score);

                    -- ===========================================
                    -- count students by letter grade
                    -- ===========================================

                    case g

                        when 'A' then
                            a := a + 1;

                        when 'B' then
                            b := b + 1;

                        when 'C' then
                            c := c + 1;

                        when 'D' then
                            d := d + 1;

                        when 'F' then
                            f := f + 1;

                    end case;

                end if;

            end loop;

            -- ===========================================
            -- display course summary
            -- ===========================================

            dbms_output.put_line(
                cd ||
                ' seats=' || reg_util_pkg.seats_left(id) ||
                ' A:' || a ||
                ' B:' || b ||
                ' C:' || c ||
                ' D:' || d ||
                ' F:' || f ||
                ' Ungraded:' || u
            );

        end loop;

        close cc;

    exception
        when others then

            if cc%isopen then
                close cc;
            end if;

            raise;

    end course_report;

end report_pkg;
/