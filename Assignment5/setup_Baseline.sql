/*Tuition for students */

select s.student_id, s.first_name, s.last_name,
    nvl(sum(
        case
            when e.status = 'Active' then c.credits

            else 0

        end
    ), 0) as total_credits,
    nvl(sum(
        case
            when e.status = 'Active' then c.credits * 150000
            else 0
        end
    ), 0) as tuition_rwf
from students s

left join enrollments e
    on s.student_id = e.student_id
left join courses c
    on e.course_id = c.course_id

where s.student_id between 1001 and 1010

group by s.student_id, s.first_name, s.last_name

order by s.student_id;

/*Grade distribution for Computer Science courses*/


select

    case
        when e.score >= 90 then 'A'
        when e.score >= 80 then 'B'
        when e.score >= 70 then 'C'
        when e.score >= 60 then 'D'
        when e.score is not null then 'F'
        else 'Not Graded'
    end as grade,
    count(*) as total_students
from enrollments e
join courses c
    on e.course_id = c.course_id
where upper(c.department) = 'COMPUTER SCIENCE'
group by
    case
        when e.score >= 90 then 'A'
        when e.score >= 80 then 'B'
        when e.score >= 70 then 'C'
        when e.score >= 60 then 'D'
        when e.score is not null then 'F'
        else 'Not Graded'
    end
order by grade;

/* Existing standalone functions and procedures */


select object_name, object_type,
    status
from user_objects

where object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;
