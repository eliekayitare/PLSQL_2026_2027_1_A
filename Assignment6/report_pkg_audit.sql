create or replace package report_pkg as

    function tuition_for_credits(p_credits number)
     return number deterministic;


    function tuition_for_student(p_student_id number)
     return number;


    procedure student_transcript(p_student_id in number);


    procedure course_report(p_department in varchar2 default null);


    procedure audit_report(p_since in timestamp default trunc(systimestamp));


end report_pkg;
/