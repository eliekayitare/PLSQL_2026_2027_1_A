-- ===========================================
-- package : registrar_pkg
-- purpose : enrollment, scores and gpa (r1-r9)
-- rules   : r1-r9
-- public  : enroll_student (2 versions), record_score, recalculate_gpa, print_session_summary, reset_session
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

create or replace package registrar_pkg as
procedure enroll_student(p_student_id in number,p_course_id in number,p_message out varchar2);
procedure enroll_student(p_student_id in number,p_course_code in varchar2,p_message out varchar2);
procedure record_score(p_enrollment_id in number,p_score in number,p_message out varchar2);
procedure recalculate_gpa(p_student_id in number,p_old_gpa out number,p_new_gpa out number);
procedure print_session_summary;
procedure reset_session;
end registrar_pkg;
/
create or replace package body registrar_pkg as
g_enrolled number:=0;
g_rejected number:=0;
g_saved number:=0;
g_score_rejected number:=0;
g_gpa_updates number:=0;
g_started timestamp;
g_semester courses.semester%type;
function can_enroll(p_student_id number,p_course_id number)
return varchar2 is
st students.status%type;
gp students.gpa%type;
cd courses.course_code%type;
n number;
begin
    begin
        select status,gpa
        into st,gp
        from students
        where student_id=p_student_id;
    exception
when no_data_found then
return 'STUDENT NOT FOUND';
end;
if st<>'Active' then
    return 'STUDENT NOT ACTIVE';
end if;
begin
    select course_code
    into cd
    from courses
    where course_id=p_course_id;
exception
when no_data_found then
return 'COURSE NOT FOUND';
end;
select count(*)
into n
from enrollments
where student_id=p_student_id and course_id=p_course_id;
if n>0 then
    return 'ALREADY ENROLLED';
end if;
if nvl(reg_util_pkg.seats_left(p_course_id),0)<=0 then
    return 'COURSE FULL';
end if;
if substr(cd,3,1)='5' and nvl(gp,0)<reg_constants_pkg.c_gpa_500_min then
    return 'GPA TOO LOW';
end if;
return 'OK';
end;
procedure log_action(a varchar2,s number,c number,d varchar2) is
begin
    insert
    into registrar_log(log_id,action,student_id,course_id,details)
    values(registrar_log_seq.nextval,a,s,c,d);
end;
procedure enroll_student(p_student_id in number,p_course_id in number,p_message out varchar2) is
why varchar2(40);
cd courses.course_code%type;
begin
    why:=can_enroll(p_student_id,p_course_id);
    if why='OK' then
        insert
        into enrollments(enrollment_id,student_id,course_id,enrollment_date,status,score,grade)
        values(enrollment_seq.nextval,p_student_id,p_course_id,sysdate,'Active',null,null);
        select course_code
        into cd
        from courses
        where course_id=p_course_id;
        log_action(reg_constants_pkg.c_log_enroll,p_student_id,p_course_id,'enrolled in '||cd);
        p_message:='Enrolled: '||reg_util_pkg.student_name(p_student_id)||' in '||cd||' ('||nvl(g_semester,'N/A')||')';
        g_enrolled:=g_enrolled+1;
    else
        log_action(reg_constants_pkg.c_log_enroll_rejected,p_student_id,p_course_id,why);
        p_message:='Rejected: '||why;
        g_rejected:=g_rejected+1;
    end if;
end;
procedure enroll_student(p_student_id in number,p_course_code in varchar2,p_message out varchar2) is id number;
begin
    select course_id
    into id
    from courses
    where upper(course_code)=upper(trim(p_course_code));
    enroll_student(p_student_id,id,p_message);
exception
when no_data_found then
log_action(reg_constants_pkg.c_log_enroll_rejected,p_student_id,null,'COURSE NOT FOUND');
p_message:='Rejected: COURSE NOT FOUND';
g_rejected:=g_rejected+1;
end;
procedure record_score(p_enrollment_id in number,p_score in number,p_message out varchar2) is
st number;
co number;
sc number;
gr varchar2(1);
begin
    if p_score is null or p_score<0 or p_score>100 then
        begin
            select student_id,course_id
            into st,co
            from enrollments
            where enrollment_id=p_enrollment_id;
        exception
    when no_data_found then
    st:=null;
    co:=null;
end;
log_action(reg_constants_pkg.c_log_score_rejected,st,co,'invalid score');
p_message:='Rejected: score must be between 0 and 100';
g_score_rejected:=g_score_rejected+1;
return;
end if;
begin
    select student_id,course_id
    into st,co
    from enrollments
    where enrollment_id=p_enrollment_id;
exception
when no_data_found then
log_action(reg_constants_pkg.c_log_score_rejected,null,null,'enrollment not found');
p_message:='Rejected: enrollment not found';
g_score_rejected:=g_score_rejected+1;
return;
end;
sc:=reg_util_pkg.round_score(p_score);
gr:=reg_util_pkg.letter_grade(sc);
update enrollments
set score=sc,grade=gr
where enrollment_id=p_enrollment_id;
log_action(reg_constants_pkg.c_log_score,st,co,'score='||sc||' grade='||gr);
p_message:='Score saved: '||sc||' ('||gr||')';
g_saved:=g_saved+1;
end;
procedure recalculate_gpa(p_student_id in number,p_old_gpa out number,p_new_gpa out number) is av number;
begin
    select gpa
    into p_old_gpa
    from students
    where student_id=p_student_id;
    p_new_gpa:=p_old_gpa;
    select avg(score)
    into av
    from enrollments
    where student_id=p_student_id and score is not null;
    if av is null then
        return;
    end if;
p_new_gpa:=least(reg_constants_pkg.c_gpa_max,round(av/reg_constants_pkg.c_gpa_divisor,2));
if nvl(p_old_gpa,-1)<>nvl(p_new_gpa,-1) then
    update students
    set gpa=p_new_gpa
    where student_id=p_student_id;
    log_action(reg_constants_pkg.c_log_gpa_update,p_student_id,null,'GPA updated');
    g_gpa_updates:=g_gpa_updates+1;
end if;
exception
when no_data_found then
p_old_gpa:=null;
p_new_gpa:=null;
end;
procedure print_session_summary is
begin
    dbms_output.put_line('Started: '||to_char(g_started,'YYYY-MM-DD HH24:MI:SS'));
    dbms_output.put_line('Enrolled='||g_enrolled||' Rejected='||g_rejected||' Scores saved='||g_saved||
    ' Scores rejected='||g_score_rejected||' GPA updates='||g_gpa_updates);
end;
procedure reset_session is
begin g_enrolled:=0;
    g_rejected:=0;
    g_saved:=0;
    g_score_rejected:=0;
    g_gpa_updates:=0;
end;
begin
    g_started:=systimestamp;
    select max(semester)
    into g_semester
    from courses;
    dbms_output.put_line('registrar_pkg loaded for '||nvl(g_semester,'N/A'));
end registrar_pkg;
/
