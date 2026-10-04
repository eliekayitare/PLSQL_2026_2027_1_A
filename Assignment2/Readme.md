# INSY 8311 - Assignment 2: PL/SQL Fundamentals
**Student Name:** Keza Ntirivamunda Belyse  
**Student ID:** 28953  
**Group:** A  
**Course:** Database Development with PL/SQL  

---

## 1. Project Overview
This repository contains the completed tasks for Assignment 2 of the Database Development with PL/SQL course. The assignment focuses on fundamental PL/SQL concepts, including anonymous blocks, variable declaration, `%TYPE` and `%ROWTYPE` attributes, `SELECT INTO` statements, conditional logic (`IF/ELSIF/ELSE` and `CASE`), and the three types of loops (`BASIC LOOP`, `WHILE LOOP`, and `FOR LOOP`). 

The tasks were performed against the university schema containing tables for `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`. 

## 2. Folder Structure
The submission folder (`Assignment2`) contains the following files:
*   `28953_keza_ntirivamunda_belyse_assignment2.pdf`: The PDF report containing all code, explanations, and output screenshots.
*   `28953_keza_ntirivamunda_belyse_assignment2.sql`: The complete SQL and PL/SQL script containing all code blocks.
*   `README.md`: This file, describing the approach, lessons learned, and challenges faced.
*   `log.png`: The university logo used in the report.
*   Screenshot files (`A1(output).PNG`, `B1(out).PNG`, etc.): All screenshots verifying the successful execution of the code.

## 3. Approach Used
My approach to this assignment was methodical and incremental. I followed these steps for each task:
1.  **Analyze the Requirements:** I carefully read each task to understand the required inputs, outputs, and specific PL/SQL constructs to be used (e.g., "use a WHILE loop" or "use a searched CASE").
2.  **Design the Logic:** Before writing code, I planned the logic. For example, for Task A1, I identified the need for a `LEFT JOIN` and a correlated subquery to avoid Cartesian products when counting employees and courses.
3.  **Write the Code:** I wrote the SQL and PL/SQL blocks directly in Oracle SQL Developer. I used `SET SERVEROUTPUT ON` before executing any PL/SQL block.
4.  **Test and Verify:** I executed each block against the database. I verified that the output matched the expected format and that the numbers were logically correct. I paid special attention to edge cases, such as handling `NULL` values (using `NVL` and `CASE`) and handling `NO_DATA_FOUND` exceptions.
5.  **Document:** For every task, I took a screenshot of the output and wrote a detailed explanation in the report to demonstrate my understanding of the code.

## 4. Lessons Learned
Through completing this assignment, I learned several valuable lessons:
*   **The Power of `%TYPE` and `%ROWTYPE`:** I learned that using `%TYPE` and `%ROWTYPE` makes code more robust and easier to maintain because the variables automatically adapt to any changes in the table structure.
*   **Conditional Logic:** I gained a deeper understanding of when to use `IF/ELSIF/ELSE` versus `CASE` statements. I found `CASE` to be more readable and concise for assigning values based on multiple conditions.
*   **Loop Selection:** I learned that choosing the right loop is crucial. A `FOR` loop is ideal for a known number of iterations (like looping through student IDs), a `WHILE` loop is perfect for cursor-based processing (like the department salary report), and a basic `LOOP` with an `EXIT WHEN` condition is useful for accumulating values until a threshold is reached.
*   **SQL vs. PL/SQL:** I learned that while PL/SQL is powerful for procedural logic, SQL is generally preferred for set-based operations due to its performance advantages.
*   **Exception Handling:** I learned the importance of including `EXCEPTION` blocks to gracefully handle unexpected errors like `NO_DATA_FOUND`.

## 5. Challenges Faced
During the assignment, I encountered several challenges:
*   **Avoiding Cartesian Products (Task A1):** My initial attempt to join `DEPARTMENTS`, `EMPLOYEES`, and `COURSES` in a single query resulted in incorrect counts due to a Cartesian product. I overcame this by using a `LEFT JOIN` for employees and a correlated subquery for courses.
*   **Handling NULL Values:** Calculating total earnings in Task C1 required careful handling of `NULL` commission values. I used the `NVL` function to treat `NULL` as 0, ensuring the calculation was accurate.
*   **Date Calculations:** Calculating age and years of service required me to research and correctly implement the `MONTHS_BETWEEN` and `TRUNC` functions.
*   **Loop Debugging:** Ensuring that loops exited correctly and that cursors were properly opened and closed was a challenge, especially in Task E2. I overcame this by adding `EXCEPTION` handlers and carefully reviewing the `WHILE` loop logic.
*   **Formatting Output:** Matching the exact layout required by the assignment, especially with thousands separators, required me to master the `TO_CHAR` function with format masks like `'999,999'`.

## 6. Testing and Verification
Every block was tested in Oracle SQL Developer. I verified the outputs by comparing them against the expected results and the sample outputs provided in the assignment. For Task E2, I cross-checked the results with the SQL query in Task G1 to ensure the totals matched. I also ensured that all screenshots clearly show the executed code and its corresponding output.
