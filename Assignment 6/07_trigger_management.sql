-- Nziza Ian | ID: 29188
SET SERVEROUTPUT ON
SET LINESIZE 200

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM user_triggers
ORDER BY table_name, trigger_name;

VARIABLE v_before NUMBER
VARIABLE v_after NUMBER

BEGIN
  SELECT COUNT(*) INTO :v_before FROM enrollment_audit WHERE enrollment_id = 1;
END;
/

ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

BEGIN
  SELECT COUNT(*) INTO :v_after FROM enrollment_audit WHERE enrollment_id = 1;
END;
/

SELECT :v_before AS audit_rows_before,
       :v_after  AS audit_rows_after,
       CASE WHEN :v_before = :v_after THEN 'NO AUDIT ROW WRITTEN' ELSE 'AUDIT ROW WRITTEN' END AS result
FROM dual;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
  AND (object_type <> 'TRIGGER' OR object_name LIKE 'TRG\_%' ESCAPE '\')
ORDER BY object_type, object_name;

SELECT trigger_name, status FROM user_triggers ORDER BY trigger_name;

SELECT *
FROM (SELECT e.enrollment_id,
             s.first_name || ' ' || s.last_name AS student_name,
             c.course_code,
             e.score,
             e.grade AS stored_grade,
             CASE WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
                  WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
                  WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
                  WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
                  ELSE 'F' END AS correct_grade
      FROM enrollments e
      JOIN students s ON s.student_id = e.student_id
      JOIN courses  c ON c.course_id  = e.course_id
      WHERE e.score IS NOT NULL)
WHERE NVL(stored_grade, '?') <> correct_grade;

SELECT c.course_id, c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

SELECT student_id, first_name, last_name, email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name  <> INITCAP(last_name);
