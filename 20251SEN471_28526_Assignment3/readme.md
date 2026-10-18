Assignment 3 — Cursors and Advanced Data Processing
Before submitting: Edit this README in your own words so it describes the tests you personally ran. The assignment instructions require the README and PDF report to reflect your own verification process. Replace all placeholders and do not claim a task passed until you have rerun it successfully.

1. Files
- [20251SEN471_28526_assignment3].sql — SQL query and PL/SQL blocks for tasks A1–G1.
- [20251SEN471_28526_assignment3].pdf — report with the final code, screenshots, approach, lessons learned, and challenges.
- README.md — steps for running and checking the SQL file.
2. Requirements
- Oracle SQL Developer connected to the correct XEPDB1 schema.
- The assignment tables: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS.
- Enable output before running PL/SQL blocks:
SET SERVEROUTPUT ON;
3. How to run the SQL file
4. Open Oracle SQL Developer and connect to the lecturer schema used for the assignment.
5. Open [20251SEN471_28526_assignment3].sql.
6. Check that every task has a comment header (A1, A2, B1, B2, C1, C2, D1, D2, E1, F1, G1) and comments explaining the main logic.
7. Run SET SERVEROUTPUT ON;.
8. Execute each task separately in the order A1, A2, B1, B2, C1, C2, D1, D2, E1, F1, G1. For anonymous PL/SQL blocks in SQL Developer, use Run Script (F5) so DBMS_OUTPUT and script output are visible.
9. For A1, confirm that the result contains students with at least one non-NULL score and average score of at least 85. In my supplied run, the query returned 23 rows.
10. For A2, check that course IDs 101–115 are handled and that the final counts for Low, Moderate, and High Demand match the printed course classifications.
11. For B1 and B2, verify the message and row count. These tasks must end with ROLLBACK, so test changes do not remain in the database.
12. For C1 and C2, verify the rows, ordering, cursor attributes, totals, and that explicit cursors are closed.
13. For D1, check all three requested course rosters, including NULL scores, graded counts, and averages.
14. For D2, inspect the real table columns first with DESC EMPLOYEES and DESC DEPARTMENTS if column-name errors occur. Update the code to use the actual schema columns, then rerun it.
15. For E1, run the block four times: HONOURS, PROBATION, NEW_INTAKE, and an invalid report type. Save the output for all four runs.
16. For F1, confirm the score and grade changes, the number of updated enrollments, and the final rollback message.
17. For G1, confirm that every Computer Science course is printed in course_code order and that the summary values are calculated by the block.
18. Save screenshots of the actual output for every task and include them in the PDF report.
19. If any block raises an error, correct it and rerun it before treating the task as complete.
20. Notes on the A2 approach
A2 uses a numeric FOR loop and SELECT INTO, so it runs a separate query for each course ID. A cursor FOR loop with a query that returns the required course rows could process the rows more efficiently, but A2 specifically asks for the no-cursor approach.
5. Testing issues to resolve before submission
- A2: One run raised ORA-01403: no data found for a course ID that did not return a row. Another attempted exception-handler version raised a syntax error. Fix and rerun the final block.
- D2: The supplied run raised invalid-column errors for EMPLOYEES.DEPARTMENT_ID and DEPARTMENTS.DEPARTMENT_NAME. Use DESC EMPLOYEES and DESC DEPARTMENTS to check the actual schema, revise the code, and rerun.
- B2: Include actual output for both required cases: student 1050/course 999 and student 1050/course 105.
- E1: Include output from all four report types.
6. Results recorded from the test output supplied so far
- A1: 23 rows selected.
- A2: Low Demand = 9, Moderate Demand = 5, High Demand = 0; however, the block needs a clean final rerun.
- B1: 7 enrollment(s) marked as Completed; changes rolled back.
- B2: Student 1050/course 999 returned No enrollment found.
- C2: 5 rows fetched.
- D1: Course roster averages shown were 83.6, 88.1, and 93.8 for the three printed courses.
- F1: 2 enrollments curved; changes rolled back.
- G1: 10 courses processed; highest average was CS404 – Operating Systems (93.8); 25 below-average student records were reported.
- D2: Not verified successfully yet.
7. Git submission reminder
Follow the class repository instructions exactly:
1. Work on the dedicated assignment branch named student_id1_student_id2_assignment3 (replace with the actual student IDs required by your group).
2. Keep the assignment files in one Assignment3 folder.
3. Use the same naming convention for the .sql file and PDF report.
4. Commit the work with a clear message and push the dedicated branch to the class repository.
5. Do not push to main, create a separate personal repository for this work, or submit through another channel if the lecturer's instructions prohibit it.