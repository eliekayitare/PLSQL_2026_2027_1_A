--Phase 5: Go-Live Test and Trigger Management
--G1 Recalculate grades for existing scores
UPDATE enrollments
SET score = score
WHERE score IS NOT NULL;

--G2
INSERT INTO students (student_id, first_name, last_name, email) VALUES (
    9003, ' jane ', ' DOE', 'Jane.Doe@Email.com');
SELECT student_id, first_name, last_name, email, status
FROM students WHERE student_id = 9003;

--G3
INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (9004, 'Peter', 'Smith', 'jane.doe-at-email');
    
--G4
UPDATE students SET status = 'Expelled'
 WHERE student_id = 1001;
 
--G5
INSERT INTO enrollments ( enrollment_id, student_id, course_id)
VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
    1010,103);
    
SELECT enrollment_id, student_id, course_id, enrollment_date, status
FROM enrollments WHERE student_id = 1010 AND course_id = 103;

--G6
INSERT INTO enrollments ( enrollment_id, student_id, course_id)
VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
        1016, 110);

--G7
UPDATE students SET status = 'Suspended'
WHERE student_id = 1049;

SELECT enrollment_id,
       student_id,
       course_id,
       status
FROM enrollments
WHERE student_id = 1049;

--G8
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
        1049,
        105
    );
    
--G9
UPDATE courses SET max_students = 3
WHERE course_id = 115;

SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
   AND e.status = 'Active'
WHERE c.course_id = 115
GROUP BY c.course_id, c.course_code, c.max_students;

--G10
INSERT INTO enrollments (enrollment_id, student_id, course_id)
VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
        1020,115);

--G11
UPDATE courses SET max_students = 2
WHERE course_id = 115;

--G12
UPDATE enrollments SET score = 87.3
WHERE enrollment_id = (SELECT MAX(enrollment_id)
FROM enrollments WHERE student_id = 1010
AND course_id = 103);

SELECT enrollment_id, student_id, course_id, score, grade
FROM enrollments
WHERE student_id = 1010
  AND course_id = 103;
  
--G13
UPDATE enrollments SET score = 105
WHERE enrollment_id = 5;
    
--G14
UPDATE enrollments SET grade = 'A'
WHERE enrollment_id = 5;
--G15
DELETE FROM courses WHERE course_id = 101;

--G16
DELETE FROM enrollments
WHERE enrollment_id = 75;

--G17
SELECT action, COUNT(*) AS total_changes
FROM enrollment_audit GROUP BY action
ORDER BY action;

--G18
Rollback;

SELECT COUNT(*) AS total_students
FROM students;

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT max_students
FROM courses
WHERE course_id = 115;
