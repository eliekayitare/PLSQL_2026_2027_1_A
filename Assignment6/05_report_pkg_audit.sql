-- ===========================================
-- package body : report_pkg
-- purpose : assignment 5 reporting plus audit reporting
-- rules   : r10 and audit requirements
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

create or replace package body report_pkg as

    -- ===========================================
    -- function : tuition_for_credits
    -- purpose  : calculate tuition using total credits
    -- ===========================================

    function tuition_for_credits(p_credits in number)
    return number is
    begin
        return nvl(p_credits, 0) *
               reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;


    -- ===========================================
    -- function : tuition_for_student
    -- purpose  : calculate tuition for active enrollments
    -- ===========================================

    function tuition_for_student(p_student_id in number)
    return number is
        n number;
    begin
        select nvl(sum(c.credits), 0)
        into n
        from enrollments e
        join courses c
            on c.course_id = e.course_id
        where e.student_id = p_student_id
        and e.status = 'Active';

        return tuition_for_credits(n);
    end tuition_for_student;


    -- ===========================================
    -- procedure : student_transcript
    -- purpose  : display student's transcript and tuition
    -- ===========================================

    procedure student_transcript(p_student_id in number) is
    begin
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
        end loop;

        dbms_output.put_line(
            'Tuition: ' ||
            reg_util_pkg.format_rwf(
                tuition_for_student(p_student_id)
            )
        );
    end student_transcript;


    -- ===========================================
    -- procedure : course_report
    -- purpose  : report course seats and grade counts
    -- ===========================================

    procedure course_report(p_department in varchar2 default null) is

        cursor c1 is
            select course_id,
                   course_code
            from courses
            where p_department is null
            or lower(department) = lower(p_department);

        cursor c2(pid number) is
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
        open c1;

        loop
            fetch c1
            into id, cd;

            exit when c1%notfound;

            a := 0;
            b := 0;
            c := 0;
            d := 0;
            f := 0;
            u := 0;

            for x in c2(id)
            loop
                if x.score is null then
                    u := u + 1;
                else
                    g := reg_util_pkg.letter_grade(x.score);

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

            dbms_output.put_line(
                cd ||
                ' seats=' || reg_util_pkg.seats_left(id) ||
                ' A:' || a ||
                ' B:' || b ||
                ' C:' || c ||
                ' D:' || d ||
                ' F:' || f ||
                ' U:' || u
            );
        end loop;

        close c1;

    exception
        when others then
            if c1%isopen then
                close c1;
            end if;

            raise;
    end course_report;


    -- ===========================================
    -- procedure : audit_report
    -- purpose  : display enrollment audit history
    -- ===========================================

    procedure audit_report(
        p_since in timestamp default trunc(systimestamp)
    ) is

        cursor c1 is
            select distinct enrollment_id
            from enrollment_audit
            where changed_at >= p_since
            order by enrollment_id;

        cursor c2(pid number) is
            select action,
                   old_score,
                   new_score,
                   old_grade,
                   new_grade,
                   changed_by,
                   changed_at
            from enrollment_audit
            where enrollment_id = pid
            and changed_at >= p_since
            order by changed_at, audit_id;

        id number;
        sid number;
        cid number;
        code varchar2(30);

        ins number := 0;
        upd number := 0;
        del number := 0;

    begin
        open c1;

        loop
            fetch c1
            into id;

            exit when c1%notfound;

            select student_id,
                   course_id
            into sid,
                 cid
            from enrollment_audit
            where enrollment_id = id
            and changed_at >= p_since
            and rownum = 1;

            select course_code
            into code
            from courses
            where course_id = cid;

            dbms_output.put_line(
                'Enrollment ' || id ||
                ' | ' || reg_util_pkg.student_name(sid) ||
                ' | ' || code
            );

            for x in c2(id)
            loop
                dbms_output.put_line(
                    x.action ||
                    ' | score ' ||
                    nvl(to_char(x.old_score), '-') ||
                    ' -> ' ||
                    nvl(to_char(x.new_score), '-') ||
                    ' | grade ' ||
                    nvl(x.old_grade, '-') ||
                    ' -> ' ||
                    nvl(x.new_grade, '-') ||
                    ' | ' || x.changed_by ||
                    ' ' || to_char(x.changed_at, 'HH24:MI:SS')
                );

                case x.action
                    when 'I' then
                        ins := ins + 1;

                    when 'U' then
                        upd := upd + 1;

                    when 'D' then
                        del := del + 1;
                end case;
            end loop;
        end loop;

        close c1;

        dbms_output.put_line(
            'Audit totals I=' || ins ||
            ' U=' || upd ||
            ' D=' || del
        );

    exception
        when others then
            if c1%isopen then
                close c1;
            end if;

            raise;
    end audit_report;

end report_pkg;
/