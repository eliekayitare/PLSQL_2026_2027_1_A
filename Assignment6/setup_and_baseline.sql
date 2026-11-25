create table enrollment_audit (
    audit_id  number primary key,
    enrollment_id number,
    student_id number,
    course_id number,
    action char(1) check ( action in   ('I', 'U', 'D')),
    old_status  varchar2(20),
    new_status  varchar2(20),
    old_score number(5,2),
    new_score  number(5,2),
    old_grade varchar2(2),
    new_grade  varchar2(2),
    changed_by varchar2(30) default  user,
    changed_at  timestamp default  systimestamp
);

create sequence enrollment_audit_seq

start with 1


increment by 1;

--\\Check  mismatch grades

select enrollment_id,
       student_id,
       course_id,
       score,
       grade as current_grade,
       reg_util_pkg.letter_grade(score) as expected_grade
from enrollments

where score is not null

and (
    grade is null
    or grade != reg_util_pkg.letter_grade(score)

);

--Checking course capacity 


select c.course_id,
       c.course_code,
       c.max_students,
       count(e.enrollment_id) as active_students
from courses c

left join enrollments e

    on c.course_id = e.course_id
    and e.status = 'Active'
group by c.course_id,
         c.course_code,
         c.max_students
         
having count(e.enrollment_id) > c.max_students;