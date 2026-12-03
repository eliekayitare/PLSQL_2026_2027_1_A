--=======================================
--TEST
--=======================================
--4.1
SELECT
    student_id,
    first_name || ' ' || last_name AS student_name,
    report_pkg.tuition_for_student(student_id) AS tuition
FROM students
WHERE student_id BETWEEN 1001 AND 1010
ORDER BY student_id;

--4.2
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.student_transcript(1001);
END;
/

--4.3
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.course_report('Computer Science');
END;
/

--Test 4.4 – Check compilation status

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY object_name, object_type;


