---========================================
-- REGISTRATION DAY INTERGRATION TEST 
---========================================
set serveroutput on;
declare
CURSOR enroll_cursor IS 
SELECT 1010 as student_id, 103 as course_id from dual
union all
select 1001, 101 from dual
union all
select 1016, 110 from dual
union all
select 1049, 104 from dual
union all
select 1020, 115 from dual
union all
select 9999, 101 from dual
union all
select 1030, 999 from dual;

v_enrollment_id enrollments.enrollment_id%TYPE;
v_message VARCHAR2(200);

v_old_gpa students.gpa%TYPE;
v_new_gpa students.gpa%TYPE;

begin

-- ===========================================
-- STEP 1: TEST CONDITIONS
-- ===========================================

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

---==============
--STEP 2
---==============

FOR req IN enroll_cursor LOOP
pr_enroll_student(req.student_id, req.course_id, v_message);
DBMS_OUTPUT.PUT_LINE(v_message);
end loop;

-- ===========================================
-- STEP 3: RECORD SCORES
-- ===========================================

-- Find the new enrollment ID for student 1010 in course 103
BEGIN
SELECT enrollment_id
INTO v_enrollment_id
FROM enrollments
WHERE student_id = 1010
AND course_id = 103;

pr_record_score(v_enrollment_id, 87.3, v_message);
DBMS_OUTPUT.PUT_LINE(v_message);

EXCEPTION
WHEN NO_DATA_FOUND THEN
DBMS_OUTPUT.PUT_LINE('Enrollment for student 1010 in course 103 was not found.');
END;

-- Record score for enrollment 3
pr_record_score(3, 91.2, v_message);
DBMS_OUTPUT.PUT_LINE(v_message);

-- Record invalid score for enrollment 5
pr_record_score(5, 105, v_message);
DBMS_OUTPUT.PUT_LINE(v_message);

-- Record score for non-existing enrollment 9999
pr_record_score(9999, 80, v_message);
DBMS_OUTPUT.PUT_LINE(v_message);

-- ===========================================
-- STEP 4: RECALCULATE GPA
-- ===========================================

-- Recalculate GPA for student 1001
pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

DBMS_OUTPUT.PUT_LINE(
'Student 1001 - Old GPA: ' || v_old_gpa ||
', New GPA: ' || v_new_gpa
);

-- Recalculate GPA for student 1010
pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

DBMS_OUTPUT.PUT_LINE(
'Student 1010 - Old GPA: ' || v_old_gpa ||
', New GPA: ' || v_new_gpa
);

-- ===========================================
-- STEP 5: COURSE REPORT
-- ===========================================

pr_course_report('Computer Science');

end;
/



-- ===========================================
-- STEP 6: VERIFICATION
-- ===========================================

--6.1 Check logs records

SELECT action, COUNT(*) AS total
FROM registrar_log
WHERE logged_at >= TRUNC(SYSDATE)
AND logged_at < TRUNC(SYSDATE) + 1
GROUP BY action
ORDER BY action;

--6.2 Check PL/SQL object status
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;


-- ===========================================
-- STEP 7: ROLLBACK()
-- ===========================================

ROLLBACK;

--7.2 Verify enrollment records
SELECT COUNT(*) AS total_enrollments
FROM enrollments;

--7.3 Verify registrar logs
SELECT COUNT(*) AS total_logs
FROM registrar_log;

