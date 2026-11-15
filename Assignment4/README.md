 assignment 4



Names: Ntwari Bukombe Fiston

student_id: 29703


1.) why fn_can_enroll returns VARCHAR2 instead of BOOLEAN?  
            answer

fn_can_enroll returns varchar2 because there we have six where  enrollment can including student not found, student not active, course not found, already enrolled, course full and a Boolean returns true or false, so we had many possibilities


2) what would happen if you tried to use a BOOLEAN function in a SELECT statement?

             answer

Boolean exists only in pl/sql not in sql; sql cannot read or display a Boolean value unless is a varchar.
Also varchar2function can be called inside a 'select', and that's what phase 1 requires whereas a Boolean cannot.

    3) Error Handling

           answer

 I used NO_DATA_FOUND exception handlers so the system never crashes if an ID does not exist. Instead, it returns a messages like Unknown student or course not found.

 4) How the assignment is organized

 At first i created REGISTRAR_LOG and its sequence
 At second i created 5 functions as follows fn_letter_grade, fn_student_name, fn_seats_left, fn_student_average, fn_can_enroll.
 At third i created 5 procedures including pr_log_action, pr_round_score, pr_enroll_student, pr_record_score, pr_recalculate_gpa. and then pr_recalculate_all_gpas and pr_course_report.
 lastly on phase 4  which is about registration day test the full test, ending with ROLLBACK.
  so probably pr_enroll_student calls fn_can_enroll, which calls fn_seats_left. Every procedure logs through pr_log_action.



5) challenges Faced and Lessons Learned
fn_student_name first had OUT parameters, so it was invalid in a SELECT. I fixed it by using only the IN parameter.
Small typing errors, such as a missing quote or bracket, stopped the code from compiling. I learned to read the error line and column.
ORDER BY with an alias failed in the loop over UNION ALL. Using ORDER BY 1 fixed it.
Running the test twice before the rollback gave 10 log rows instead of 5. I learned to run it once, or roll back between runs.





