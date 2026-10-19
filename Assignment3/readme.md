Assignment 3: Cursors

This assignment practises PL/SQL cursors on the lecturer schema in XEPDB1. All solutions are in assignment3_cursors.sql, and the output of the blocks is in report.pdf.

Section A revises earlier chapters. The A1 query joins students and enrollments, keeps students whose average score is 85 or above and ranks them with RANK(); A2 uses a FOR loop with SELECT INTO, which runs one query per course, so a cursor would do the same work more efficiently by running the query once and fetching the rows.

Section B uses implicit cursors: SQL%FOUND, SQL%ROWCOUNT and SQL%NOTFOUND report the result of an UPDATE and a DELETE. 

Section C uses explicit cursors with OPEN, FETCH and CLOSE, %ROWTYPE and the attributes  and %ROWCOUNT. 

Section D uses cursor FOR loops and parameterised cursors for course rosters and above-average salaries. 

Section E uses a SYS_REFCURSOR to produce three different reports with one loop. 
Section F uses FOR UPDATE with WHERE CURRENT OF to apply a score curve. Section G combines an outer cursor, an inner parameterised cursor and a CASE label in one performance report.

All data-changing blocks end with ROLLBACK, so the database stays unchanged, and every explicit cursor is closed, including in the exception section.