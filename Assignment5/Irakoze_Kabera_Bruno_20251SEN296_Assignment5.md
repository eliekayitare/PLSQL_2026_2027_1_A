# Assignment 5 

**Student:** Irakoze Kabera Bruno  
**Student ID:** 20251SEN296  

## 1. Database baseline

The testing database initially contained:
- 50 students
- 75 enrollments
- Semester: Fall 2024
- Registrar log table and sequence
- Existing student, course, enrollment, and department data

The baseline was used to test rollback. After the rollback test, the enrollment count returned to 75 and registrar log rows returned to 50.

## 2. Business rules

| Rule | Requirement |
|---|---|
| R1 | Only students whose status is `Active` may enroll. |
| R2 | A student cannot be enrolled twice in the same course. |
| R3 | Active enrollments cannot exceed a course's `max_students`. |
| R4 | 500-level courses require a student GPA of at least 3.0. |
| R5 | Scores must be between 0 and 100 and are rounded to the nearest 0.5 before storing. |
| R6 | Letter grades: A ≥ 90; B ≥ 80; C ≥ 70; D ≥ 60; F < 60. |
| R7 | GPA is calculated from graded scores using the assignment formula, rounded to 2 decimals, and recalculated only when the student has graded work. |
| R8 | Enrollment attempts, score changes/rejections, and GPA changes are logged. |
| R9 | Procedures do not commit or roll back; the caller manages transactions. |
| R10 | Tuition is RWF 150,000 per credit for Active enrollments only. |

## 3. Implementation summary

I implemented and tested the Registrar Module functionality for:

- **Enrollment:** validates student and course existence, active student status, duplicate enrollment, course capacity, and the GPA requirement for 500-level courses.
- **Score recording:** validates score range, rounds scores to the nearest 0.5, stores the score, and assigns a letter grade.
- **GPA recalculation:** recalculates individual student GPA and supports batch recalculation with a graded-course threshold.
- **Logging:** records enrollment and score actions, rejected attempts, and GPA changes in the registrar log.
- **Course reports:** summarizes course enrollment and graded-score information, including averages and grade counts.
- **Tuition:** calculates tuition using active enrollment credits at RWF 150,000 per credit.
- **Session summary and reset:** displays session counters and resets them when requested.
- **Transaction control:** package/procedure logic leaves commit and rollback decisions to the caller.

## 4. Enrollment and score integration tests

The following results were during the integration test:

| Test | Request | Actual result |
|---|---|---|
| P1 | Student 1010, course 103 | Enrolled: Jack Anderson in CS202 |
| P2 | Student 1001, course 101 | Rejected: already enrolled |
| P3 | Student 1016, course 110 | Rejected: GPA too low |
| P4 | Student 1049, course 104 | Rejected: student not active |
| P5 | Student 1020, course 115 | Rejected: course full |
| P6 | Student 1030, course 999 | Rejected: course not found |
| P7 | CS202 capacity check | 14 seats left in that  test |
| P8 | Record score 87.3 | Stored as 87.5; grade B |
| P9 | Record invalid score 105 | Rejected: out of range |
| P10 | Recalculate GPA for student 1010 | 2.82 → 3.05 |
| P11 | Tuition check (earlier integration snapshot) | Student 1001: RWF 2,100,000; student 1010: RWF 1,500,000 |
| P12 | Session summary | Enrolled 1; rejected 5; score saved 1; score rejected 1; GPA updates 1 |
| P13 | Reset session counters | Counters returned to zero |
| Rollback | Roll back test transaction | Enrollments returned to 75; registrar log rows returned to 50 |

## 5. GPA batch recalculation

output:

- Default graded-course threshold: `changed = 50`, `unchanged = 0`.
- Threshold of 3 graded courses: `changed = 0`, `unchanged = 6`.

## 6. Course report results

results:

| Department | Courses | Graded scores | Average | A | B | C | D | F |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Computer Science | 10 | 54 | 84.79 | 23 | 22 | 9 | 0 | 0 |
| English | 1 | 3 | 93.00 | 3 | 0 | 0 | 0 | 0 |
| All departments | 15 | 71 | 85.10 | 32 | 28 | 11 | 0 | 0 |

Additional course examples from the output:
- CS202: 8 graded out of 10 enrollments; average 86.06.
- CS501: average 93.75.
- MATH101: average 88.88.
- PSY101: average 76.17.

## 7. Tuition report —  top 10 students

The execution output showed:

| Student ID | Student | Active enrollments | Credits | Tuition (RWF) |
|---:|---|---:|---:|---:|
| 1001 | Alice Johnson | 4 | 14 | 2,100,000 |
| 1002 | Bob Smith | 3 | 10 | 1,500,000 |
| 1003 | Carol White | 3 | 10 | 1,500,000 |
| 1004 | David Green | 3 | 9 | 1,350,000 |
| 1005 | Emma Davis | 3 | 10 | 1,500,000 |
| 1006 | Frank Miller | 3 | 11 | 1,650,000 |
| 1007 | Grace Wilson | 3 | 10 | 1,500,000 |
| 1008 | Henry Moore | 3 | 9 | 1,350,000 |
| 1009 | Ivy Taylor | 3 | 10 | 1,500,000 |
| 1010 | Jack Anderson | 2 | 7 | 1,050,000 |

The tuition calculation in this output is consistent with RWF 150,000 per credit.

## 8. Grade distribution — Computer Science courses

The grade-distribution output:

| Course | A | B | C | D | F | Ungraded |
|---|---:|---:|---:|---:|---:|---:|
| CS101 | 2 | 5 | 3 | 0 | 0 | 0 |
| CS201 | 4 | 4 | 1 | 0 | 0 | 0 |
| CS202 | 2 | 5 | 1 | 0 | 0 | 2 |
| CS301 | 1 | 4 | 1 | 0 | 0 | 0 |
| CS302 | 3 | 2 | 1 | 0 | 0 | 0 |
| CS401 | 1 | 2 | 1 | 0 | 0 | 0 |
| CS402 | 0 | 2 | 1 | 0 | 0 | 1 |
| CS403 | 1 | 2 | 1 | 0 | 0 | 0 |
| CS404 | 0 | 1 | 1 | 0 | 0 | 1 |
| CS501 | 2 | 0 | 0 | 0 | 0 | 0 |

