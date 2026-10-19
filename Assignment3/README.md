Course: INSY 8311 – Database Development with PL/SQL
Assignment 3 — Cursors and Advanced Data Processing

Name: CYUBAHIRO IVAN 28314
Name: ATUHEIRE JEAN FIACRE 27391

         Files

- 28314_27391__assignment3.sql — SQL query and PL/SQL blocks for Tasks A1–G1.
- 28314_27391_assignment3_report.pdf — report structure for documenting tests and screenshots.

         Requirements

Oracle SQL Developer connected to the lecturer schema in XEPDB1, with the assignment's supplied tables and data. Enable DBMS Output and run SET SERVEROUTPUT ON.

          How to run

1. Open SQL Developer and connect to the correct lecturer schema.
2. Open the SQL file in a worksheet.
3. Enable the DBMS Output panel for that connection.
4. Run A1 as a SQL statement. Run each PL/SQL block separately with Run Script (F5).
5. For E1, change v_report to HONOURS, PROBATION, NEW_INTAKE, and UNKNOWN; run the block and capture each output.
6. Confirm that B1, both B2 runs, and F1 end with ROLLBACK.
7. Save a screenshot of each query/block's actual output and insert it into the report.
8. Record any errors encountered and the corrections you personally made.

         Task overview

- A1: SQL aggregation and RANK() for students with average graded score ≥ 85.
- A2: Numeric FOR loop, %TYPE, SELECT INTO, CASE, and IF counters.
- B1–B2: Implicit cursor attributes and safe rollback of data changes.
- C1–C2: Explicit cursor lifecycle and cursor attributes.
- D1–D2: Parameterized cursors and cursor FOR loops.
- E1: One SYS_REFCURSOR variable used for three reports and an invalid report choice.
- F1: FOR UPDATE and WHERE CURRENT OF with rollback.
- G1: Combined course-performance report.

         Results to fill in after testing

- A1 returned: [enter the number observed in your own output] students.
- A2 demand-label counts: [enter observed counts].
- E1: record the number of rows for each of the four report choices.
- G1: record the number of Computer Science courses processed and the highest-average course shown by your run.
