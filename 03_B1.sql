SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Student: AHISHAKIYE Levis | ID: 27972
-- ============================================
-- The Mathematics courses are found with a subquery, no course id is typed.
-- Both attributes are used right after the UPDATE, before any other SQL runs.
-- The block ends with ROLLBACK. With COMMIT the 'Completed' status would
-- become permanent for every student.
BEGIN
  UPDATE enrollments
  SET    status = 'Completed'
  WHERE  score IS NOT NULL
  AND    course_id IN (SELECT course_id FROM courses
                       WHERE  department = 'Mathematics');

  IF SQL%FOUND THEN
    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
  ELSE
    DBMS_OUTPUT.PUT_LINE('No enrollments updated');
  END IF;

  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/
