SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================
-- TASK B2: SQL%NOTFOUND (run 1: student 1050, course 999)
-- Student: AHISHAKIYE Levis | ID: 27972
-- ============================================
-- SQL%ISOPEN is always FALSE for an implicit cursor, because Oracle opens the
-- implicit cursor, runs the statement and closes it by itself before the next
-- statement. There is no moment when the program could see it open.
DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE  := 999;
BEGIN
  DELETE FROM enrollments
  WHERE  student_id = v_student_id AND course_id = v_course_id;

  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
                         ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;

  ROLLBACK;     -- COMMIT would make the DELETE permanent
END;
/
