

create or replace package registrar_pkg as

    procedure enroll_student(
        p_student_id in number,
        p_course_id in number,
        p_message out varchar2
    );

    procedure enroll_student(
        p_student_id in number,
        p_course_code in varchar2,
        p_message out varchar2
    );
    

    procedure record_score(
        p_enrollment_id in number,
        p_score in number,
        p_message out varchar2
    );

    procedure recalculate_gpa(
        p_student_id in number,
        p_old_gpa out number,
        p_new_gpa out number
    );



    procedure print_session_summary;

    procedure reset_session;

end registrar_pkg;
/
