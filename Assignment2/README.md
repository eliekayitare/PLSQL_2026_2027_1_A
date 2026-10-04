# INSY 8311 - Assignment 2: PL/SQL Fundamentals

* **Student Name:** Mutangana Benoni
* **Student ID:** 20252SEN412
* **Department:** Department of Information Technology
* **Institution:** Adventist University of Central Africa (AUCA)

---

## 1. Approach Used

For this assignment, I started by writing standard SQL queries for Section A to recap group functions. From Section B through Section F, I switched to PL/SQL anonymous blocks to practice procedural programming.

I used explicit table attributes like `%TYPE` and `%ROWTYPE` to declare my variables so they match the database columns exactly. For conditional logic, I built standard `IF / ELSIF / ELSE` blocks and searched `CASE` statements to handle things like grading ranges and budgets. Finally, I implemented all three loop types (basic `LOOP`, a `WHILE` loop driven by a cursor, and a numeric `FOR` loop) before writing a final plain SQL query in Section G to verify my cursor's logic.

---

## 2. Why the Section A1 Combined Join Fails

In Task A1(a), if you try to join both the `EMPLOYEES` table and the `COURSES` table directly to the `DEPARTMENTS` table in the same query, it creates a severe row multiplication error (a Cartesian product).

Because one department has many employees and also offers many courses, SQL multiplies every employee row by every course row. This causes the `COUNT()` and `SUM()` aggregates to output completely wrong, inflated numbers. To keep the counts accurate, I used a `LEFT JOIN` just for the employees and handled the course count inside a completely separate, isolated correlated subquery.

---

## 3. Challenges Faced

* **The `########` Format Buffer Error:** My initial outputs for Tasks E1 and E2 printed out `########` symbols instead of actual numbers. This happened because the total salary bill for the Computer Science department came out to 1,147,000 RWF, but my format string mask was only set to `'999,999'`. The number was too big for the display space. I fixed this formatting error by expanding the mask to `'FM9,999,999'`.
* **Infinite Loops in the WHILE Block:** In Task E2, I initially forgot to add the second `FETCH` statement at the very bottom of the loop body. Because the cursor state never changed, `c_cs_employees%FOUND` stayed permanently true, causing the script to lock up in an infinite loop. Adding the trailing fetch right before the `END LOOP;` statement solved the bug.
* **Result Pollution:** I ran my blocks multiple times without cleaning the workspace environment, which caused old outputs from Task C3 to show up right above Task D1 in my screenshots. I had to explicitly clear the panel before running the final capture.

---

## 4. Lessons Learned

* **The Safety of Attributes:** Using `%TYPE` and `%ROWTYPE` makes code much easier to maintain. If the administrator changes a column's data type or size in the future, my PL/SQL code will update automatically without breaking.
* **SQL vs. PL/SQL Efficiency:** Comparing Task E2 and Task G1 showed me the core difference between procedural and declarative languages. Writing a cursor loop in PL/SQL takes a lot of lines of code to calculate a total, whereas a single plain SQL query with `GROUP BY` gets the exact same result instantly in much fewer lines.
