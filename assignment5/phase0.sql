

-- phase 0.1: registrar log table and sequence


declare
    v_table_count number;
    v_seq_count   number;
    v_next_id     number;
begin
    select count(*)
    into v_table_count
    from USER_TABLES
    where TABLE_NAME = 'REGISTRAR_LOG';

    if v_table_count = 0 then

        execute immediate '
            create table REGISTRAR_LOG (
                LOG_ID number primary key,
                ACTION varchar2(30) not null,
                STUDENT_ID number,
                COURSE_ID number,
                DETAILS varchar2(400),
                LOGGED_BY varchar2(128) default USER,
                LOGGED_AT date default SYSDATE,
                constraint chk_registrar_log_action
                check (ACTION in (
                    ''ENROLL'',
                    ''ENROLL_REJECTED'',
                    ''SCORE'',
                    ''SCORE_REJECTED'',
                    ''GPA_UPDATE''
                ))
            )';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table created.');

    else
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists.');
    end if;

    
    select count(*)
    into v_seq_count
    from USER_SEQUENCES
    where SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

    if v_seq_count = 0 then

        select nvl(max(LOG_ID), 0) + 1
        into v_next_id
        from REGISTRAR_LOG;

        execute immediate
            'create sequence REGISTRAR_LOG_SEQ
             start with ' || v_next_id || '
             increment by 1
             nocache';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');

    else
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists.');
    end if;

end;
/
-- 0.2(a)

select
    s.STUDENT_ID,
    s.FIRST_NAME || ' ' || s.LAST_NAME as FULL_NAME,
    count(e.ENROLLMENT_ID) as ACTIVE_ENROLLMENTS,
    nvl(sum(c.CREDITS), 0) as TOTAL_CREDITS,
    nvl(sum(c.CREDITS), 0) * 150000 as TUITION
from STUDENTS s
left join ENROLLMENTS e
    on s.STUDENT_ID = e.STUDENT_ID
    and e.STATUS = 'Active'
left join COURSES c
    on e.COURSE_ID = c.COURSE_ID
where s.STUDENT_ID between 1001 and 1010
group by
    s.STUDENT_ID,
    s.FIRST_NAME,
    s.LAST_NAME
order by s.STUDENT_ID;



-- 0.2 (b)

select
    c.COURSE_CODE,

    sum(case
        when e.SCORE >= 90 then 1
        else 0
    end) as GRADE_A,

    sum(case
        when e.SCORE >= 80 and e.SCORE < 90 then 1
        else 0
    end) as GRADE_B,

    sum(case
        when e.SCORE >= 70 and e.SCORE < 80 then 1
        else 0
    end) as GRADE_C,

    sum(case
        when e.SCORE >= 60 and e.SCORE < 70 then 1
        else 0
    end) as GRADE_D,

    sum(case
        when e.SCORE < 60 then 1
        else 0
    end) as GRADE_F,

    sum(case
        when e.ENROLLMENT_ID is not null
         and e.SCORE is null then 1
        else 0
    end) as UNGRADED_ENROLLMENTS

from COURSES c
left join ENROLLMENTS e
    on c.COURSE_ID = e.COURSE_ID
where upper(trim(c.DEPARTMENT)) = 'COMPUTER SCIENCE'
group by c.COURSE_CODE
order by c.COURSE_CODE;
--0.2(c)
select
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
from USER_OBJECTS
where OBJECT_TYPE in ('FUNCTION', 'PROCEDURE')
order by OBJECT_TYPE, OBJECT_NAME;


