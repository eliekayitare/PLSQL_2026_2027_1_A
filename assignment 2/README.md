# Assignment 2: PL/SQL Fundamentals (Variables, Conditions, and Loops)

- **Course:** INSY 8311 - Database Development with PL/SQL
- **Institution:** Adventist University of Central Africa (AUCA)
- **Student Name:** Eric Kayihura
- **Student ID:** 29719
- **Branch:** 29719_eric_kayihura_assignment2

---

## 1. Approach Used

### Section A: SQL Recap

- **Task A1(a):** Used a `LEFT JOIN` from `DEPARTMENTS` to `EMPLOYEES` to calculate headcounts, sum of salaries, and average salaries without omitting departments that have 0 employees. Integrated a correlated subquery on `COURSES` (`WHERE COURSES.department = DEPARTMENTS.department_name`) to independently count courses per department without causing a Cartesian explosion.
- **Task A1(b):** Grouped records by `department_name` and `budget`, applying a `HAVING` clause to filter only departments whose aggregated salary bill exceeded their defined operational budget (`SUM(salary) > budget`).

### Section B: Variables, %TYPE, %ROWTYPE, and DBMS_OUTPUT

- Initialized scalar variables for course metadata, converting boolean expressions to explicit strings (`'TRUE'`/`'FALSE'`) before printing since `DBMS_OUTPUT.PUT_LINE` cannot directly output booleans.
- Used `%TYPE` to anchor variables directly to column data definitions in `COURSES`, eliminating type-mismatch risks.
- Employed `%ROWTYPE` to fetch and store a full row from `EMPLOYEES` using a single `SELECT INTO`, then extracted date parts with `EXTRACT(YEAR FROM hire_date)`.

### Section C: IF/ELSIF/ELSE Conditions

- Handled nullable numeric columns with `NVL(commission_pct, 0)` to calculate total potential earnings safely and applied layered `IF/ELSIF/ELSE` branches to determine compensation tiers.
- Evaluated enrollment percentages against maximum capacity (`max_students * 0.5`, `max_students * 0.8`) to output course availability statuses.
- Calculated student age in whole years using `TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12)` and evaluated independent conditions for age classification and cohort verification.

### Section D: CASE Statements and Expressions

- Converted numerical grades to letter grades using searched `CASE` statements and compared calculated values against stored database grades.
- Mapped department names to physical facility codes using simple `CASE` statements and categorized budget levels using inline `CASE` expressions.
- Used pattern matching (`LIKE '%Developer%'`, `LIKE '%Admin%'`) inside a searched `CASE` block to assign academic and technical ranks to employees.

### Section E: Loops (Basic, WHILE, FOR)

- **Task E1 (Basic LOOP):** Controlled loop termination via `EXIT WHEN v_total_credits >= 15;` after accumulating course credits and tuition fees at RWF 150,000 per credit.
- **Task E2 (WHILE Loop):** Utilized an explicit cursor with the standard priming pattern (`OPEN`, initial `FETCH`, `WHILE c%FOUND LOOP`, advance `FETCH`, `CLOSE`) to iterate through Computer Science personnel, tracking gross payroll, high/low earners, and identifying the highest earner.
- **Task E3 (FOR Loop):** Ran a numeric `FOR` loop over IDs `1001..1010`, employing two separate `CASE` expressions to derive academic standing and enrollment workload labels, and formatted columnar output using `RPAD`.

### Section F: Combined Challenge

- Combined `%ROWTYPE`, conditional seniority classification (`IF/ELSIF`), custom pay scale grading (`CASE`), and a cursor `FOR` loop to aggregate department colleague benchmarks (headcount, top salary, colleagues earning more) into a formatted profile report for employee ID 5.

### Section G: Plain SQL Aggregates

- Translated procedural reporting logic into a single declarative SQL statement using `COUNT`, `SUM`, `AVG`, conditional aggregation (`CASE WHEN`), and Oracle's analytic `MAX(...) KEEP (DENSE_RANK LAST ORDER BY salary)` clause.

---

## 2. Technical Explanations

### Why Joining EMPLOYEES and COURSES in the Same Query Produces Incorrect Counts (Task A1 Note)

Joining `EMPLOYEES` and `COURSES` directly to `DEPARTMENTS` in a single query creates a Cartesian product between the employees and courses of that department. For example, if a department has 5 employees and 4 courses, a standard multi-table join produces $5 \times 4 = 20$ rows. Consequently, `COUNT(employee_id)` and `COUNT(course_id)` would both evaluate to 20, and `SUM(salary)` would multiply each employee's salary by 4. Using a correlated subquery for course counts evaluates the courses in an isolated sub-context, ensuring aggregate counts remain exact.

### PL/SQL Cursor vs. Plain SQL Approach in Production (Task G1 Note)

In production environments, the **plain SQL approach (Task G1)** is preferable over procedural cursor looping (Task E2). The Oracle SQL engine processes set-based operations natively inside the database kernel with optimized C-routines, avoiding the performance penalty of context switching between the SQL and PL/SQL engines. Cursor loops fetch and process data row-by-row, which increases CPU utilization, session memory usage, and execution latency on large datasets. PL/SQL is best reserved for complex procedural business rules, transactions requiring step-by-step validation, and data mutation routines that cannot be expressed declaratively.

---

## 3. Challenges Faced & Lessons Learned

1. **Explicit Cursor Lifecycle in WHILE Loops:**
   - _Challenge:_ `c%FOUND` evaluates to `NULL` before an initial fetch, which prevents a `WHILE c%FOUND` loop from executing if the cursor is not primed.
   - _Lesson:_ Applied the standard "prime and loop" sequence by placing an initial `FETCH` immediately after `OPEN`, followed by an advance `FETCH` at the bottom of the loop body.

2. **Columnar Formatting with Variable Data:**
   - _Challenge:_ Output columns with variable text lengths (such as employee and course names) became misaligned when displayed using standard string concatenation.
   - _Lesson:_ Utilized `RPAD(string, width)` to enforce consistent character padding across table rows, guaranteeing straight vertical separators (`|`).

3. **Handling Division by Zero:**
   - _Challenge:_ Calculating average salaries or costs per credit when counts or totals might be zero can cause runtime exceptions (`ORA-01476: divisor is equal to zero`).
   - _Lesson:_ Added defensive conditional checks (`IF v_total_employees > 0`) before executing division operations.
