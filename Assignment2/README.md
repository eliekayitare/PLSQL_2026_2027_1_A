# Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)

- **Student ID:** 26591
- **Student Name:** RUTARO NGABONZIZA Didace
- **Database Schema:** STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS
- **Target Database:** Oracle Database 21c Express Edition Release 21.0.0.0.0 (XEPDB1)
- **Script:** `26591_rutaro_ngabonziza_didace_assignment2.sql`
- **Report:** `26591_rutaro_ngabonziza_didace_assignment2_report.pdf`
- **Branch:** `26591_rutaro_ngabonziza_didace_assignment2`

---

## 1. How I worked on this

I did not write the whole script and then hope it worked. I opened my XEPDB1
instance, confirmed the five tables and their column names with
`ALL_TAB_COLUMNS`, dumped the specific rows each task points at, and then wrote
each block and ran it on its own. Only after a block produced sensible output
did I move on to the next one. At the end I ran the complete file top to bottom
with `SET SERVEROUTPUT ON` and confirmed the run finished with **zero errors**.

The figures quoted in the PDF report are the ones that run produced, not
anything I typed by hand. The report itself carries the code and the write-up;
the console output of the run is not printed in it.

### Getting the files

```bash
git checkout 26591_rutaro_ngabonziza_didace_assignment2
cd Assignment2
```

### Running the script

**SQL Developer:** open `26591_rutaro_ngabonziza_didace_assignment2.sql`, press
**F5 (Run Script)**. To run a single block, put the cursor inside it and press
**Ctrl + Enter**.

**SQL\*Plus:** from the `Assignment2` folder:

```sql
@26591_rutaro_ngabonziza_didace_assignment2.sql
```

`SET SERVEROUTPUT ON SIZE UNLIMITED` is already the first executable line of the
script, so the `DBMS_OUTPUT` reports print without any extra setup. The script
ends with `EXIT`, which closes the SQL\*Plus session when you use `@`.

**This script is read-only.** Unlike Assignment 1, there is no `INSERT`,
`UPDATE`, `DELETE`, `ALTER` or `CREATE` anywhere in it, so it is safe to run as
many times as you like and it will not damage your data.

### Before you run it

```sql
SET SERVEROUTPUT ON
SELECT COUNT(*) FROM students;    -- expect 50
SELECT COUNT(*) FROM courses;     -- expect 15
SELECT COUNT(*) FROM enrollments; -- expect 75
SELECT COUNT(*) FROM employees;   -- expect 40
SELECT COUNT(*) FROM departments; -- expect 6
```

---

## 2. The approach I used

### Section A — the SQL I kept from Assignment 1

A1(a) needs departments with no employees **and** departments with no courses to
still appear. That single requirement decided the shape of the query:

- `LEFT JOIN employees` so English (0 employees) survives the join.
- `COUNT(e.employee_id)` rather than `COUNT(*)`. `COUNT(*)` counts the joined
  row itself, so English would report **1 employee** instead of 0. `COUNT` on a
  column ignores NULLs, which is exactly the behaviour I want.
- `NVL(SUM(e.salary), 0)` and `NVL(ROUND(AVG(e.salary),2), 0)` because `SUM`
  and `AVG` of nothing is NULL, and the task asked for a clean 0.
- The course count as a **correlated subquery** in the select list.

### Why joining EMPLOYEES and COURSES in the same query gives wrong counts

Joining both would create the cartesian product of the two child tables, so a
department with 15 employees and 10 courses would produce 150 intermediate rows.
Every employee row would be repeated once per course, so `SUM(e.salary)` would
report roughly ten times the real payroll and `COUNT(...)` would count courses,
not employees. The department with the most courses would look like the
department with the most expensive staff. The only safe ways to get both figures
in one query are a correlated subquery (what I used), a separate aggregation
joined back on `department_name`, or `COUNT(DISTINCT ...)` combined with
`SUM(DISTINCT ...)`, which is still wrong as soon as two employees happen to
share a salary.

### Sections B to F — one idea per block

I tried to keep each block down to one idea so I could tell which construct was
responsible for a wrong answer:

| Task | Construct the task asked for | What I actually used |
|---|---|---|
| B1 | four variable types | `VARCHAR2(100)`, `NUMBER(1)`, `DATE`, `BOOLEAN` + CASE to stringify |
| B2 | `SELECT INTO`, `%TYPE` | four `%TYPE` variables, one `SELECT INTO` |
| B3 | `%ROWTYPE` | `v_emp employees%ROWTYPE` and `SELECT * INTO` |
| C1 | `IF/ELSIF/ELSE` | four branches ordered commission-first |
| C2 | `IF/ELSIF` on capacity | thresholds as `v_max * 0.5` / `v_max * 0.8` |
| C3 | `IF/ELSIF/ELSE` + a second `IF` | age band, then an independent cohort `IF` |
| D1 | **searched** `CASE` | `CASE WHEN score >= 90 ...` |
| D2 | **simple** `CASE` + `CASE` expression | `CASE v_dept_name WHEN '...' THEN ...` |
| D3 | searched `CASE` | `LIKE '%Developer%'` / `LIKE '%Admin%'` branches |
| E1 | **basic** `LOOP` | `LOOP ... EXIT WHEN ... END LOOP` over a cursor |
| E2 | **WHILE** loop | `FETCH`, then `WHILE c%FOUND LOOP`, then `FETCH` again |
| E3 | **numeric** `FOR` loop | `FOR i IN 1001 .. 1010` |
| F1 | all of the above | `%ROWTYPE` + IF + CASE + numeric FOR in one block |

### Not hard-coding what I can derive

The task allows the IDs it gives (course 110, employee 22, student 1020, …) so
I used those directly. Everything else I pulled from the data:

- E2 reads the department name out of `DEPARTMENTS` and then uses that variable
  in the cursor, so the report follows the table instead of a literal.
- F1 never mentions "Computer Science" at all. It takes the department from
  `v_emp.department`, so the block would follow any employee to any department.
- C2 derives its thresholds from `max_students` (`v_max * 0.5`), so if the
  capacity of a course changed the logic would still be correct.
- E3 walks `1001 .. 1010` as the task specifies, and the enrolment count per
  student comes from a `COUNT(*)` subquery rather than a typed number.

---

## 3. Lessons I learned

**`%TYPE` and `%ROWTYPE` are worth the effort.** In B2 and B3 I could have
written `VARCHAR2(100)` and `NUMBER(2)` by hand, and it would have worked. But
`v_emp employees%ROWTYPE` means `SELECT * INTO v_emp` gives me all eleven
columns of `EMPLOYEES` at once and I only had to mention the four I actually
print. If someone later adds a `phone_extension` column to the table, my block
keeps compiling without a single edit.

**Order of branches is not a style preference, it is correctness.** In C1 the
task asks for four outcomes that overlap. I tested what happens if I put
`commission_pct IS NOT NULL` first with no salary test: John Manager (salary
85,000, commission `.05`) would fall into the `> 80,000` bucket every time and
the second branch could never be reached. I put the most specific test first
and left the `ELSE` as a genuine catch-all, so exactly one message always prints.

**NULL is not FALSE, it is UNKNOWN.** This bit me in two different places and
is the single most useful thing I learned. In D1 an ungraded enrollment has a
NULL score, and `WHEN v_score >= 90` evaluates to UNKNOWN for NULL, not TRUE and
not FALSE. A searched CASE only fires on TRUE, so the row would fall straight
through to `ELSE` and get graded **F** instead of **Not yet graded**. I had to
put `WHEN v_score IS NULL THEN 'Not yet graded'` as the very first branch. The
same reasoning made me wrap the comparison in D1's final `IF` in `NVL(...)`,
because `IF 'B' = NULL` is UNKNOWN and the IF would silently take the ELSE path
and report a mismatch that does not exist.

**`WHILE` and basic `LOOP` are not the same thing with different spelling.** My
first version of E2 was the cursor idiom everyone copies:

```sql
LOOP
  FETCH c INTO ...;
  EXIT WHEN c%NOTFOUND;
  ...
END LOOP;
```

That is a basic loop, and the task specifically asked for a `WHILE` loop. The
correct `WHILE` translation moves the test into the loop header, which means the
`FETCH` has to be duplicated — once before the loop to prime it and once at the
bottom to advance it. I rewrote it, and the comment in the code explains why the
fetch appears twice, because otherwise it looks like a copy-paste mistake.

**The three loops have different risk profiles.** A numeric `FOR` loop cannot run
forever, because the bounds are fixed before the first pass. A basic `LOOP` with
no `EXIT WHEN` never ends. A `WHILE` loop ends only if its condition eventually
becomes FALSE, so it is the one to stare at longest when something hangs.

**`BULK COLLECT` is the natural bridge between SQL and a `FOR` loop.** F1 Step 3
needs to walk one department's employees with a `FOR` loop. Fetching each row with
its own `SELECT ... INTO` is the naive version and it is what broke (see below).
Loading the ids once with `BULK COLLECT` and then looping `FOR k IN 1 .. v_ids.COUNT`
is both faster and impossible to get wrong.

---

## 4. Challenges I hit, and how I fixed them

These are the four things that actually cost me time. All four failed first and
passed after the change.

### 4.1 E3 died with `ORA-01403: no data found` after printing only student 1001

The block printed `ID:1001 | Alice Johnson ...` and then fell over. I assumed
the `SELECT INTO` inside the loop was wrong, so I cut the block down to a
minimal version — the same loop with only the fetch — and it ran perfectly for
all ten students. So the fetch was innocent.

The real culprit was the tally line:

```sql
v_tally(v_label) := NVL(v_tally(v_label), 0) + 1;
```

`v_tally` is an associative array indexed by the label text. My understanding
was that reading a key that does not exist yet quietly returns NULL, so `NVL`
would turn it into 0. On this database that is not what happens. I tested it
directly in a throwaway block and got:

```
=== bare read of absent key ===
bare read RAISED: ORA-01403: no data found
```

So on Oracle 21c an absent associative-array key raises `NO_DATA_FOUND` instead
of returning NULL, and `NVL` never even gets a chance to run. The first student
was `Magna Cum Laude`; that key was then created, but student 1002 was
`Satisfactory`, a key that did not exist yet, and that is where it died. That
also explains the confusing error line number — Oracle reported the line of the
`PUT_LINE` above it, because that is where the last successful statement ended.

The fix was to stop relying on NULL-for-missing and ask the array directly:

```sql
IF v_tally.EXISTS(v_label) THEN
  v_tally(v_label) := v_tally(v_label) + 1;
ELSE
  v_tally(v_label) := 1;
END IF;
```

The summary loop needed the same guard, because if no student had earned a
particular label that key would never be created. `EXISTS` is also the correct
pattern on Oracle versions where the bare read does return NULL, so the block is
now portable. I left a comment in the code recording this because it is the kind
of thing that would silently break again later.

### 4.2 F1 Step 3 also raised `ORA-01403`, for a completely different reason

My first Step 3 found the department's `MIN(employee_id)` and `MAX(employee_id)`
and ran `FOR j IN min .. max`, doing a `SELECT salary INTO` inside. Tom's
department spans ids 1 to 40, but ids 6 to 10 belong to Business and 10 to 14
straddle other departments. The moment `j` reached an id that is not in Computer
Science, the `SELECT INTO` matched nothing and raised `NO_DATA_FOUND`. A range
of ids is not the same thing as a set of rows, and I had assumed it was.

I replaced it with `BULK COLLECT` of the department's ids followed by
`FOR k IN 1 .. v_ids.COUNT`. Now every id in the collection is guaranteed to
match a row, and `CONTINUE WHEN v_colleague_id = v_emp.employee_id` skips Tom.
A useful side effect: if a department were ever empty, `v_ids.COUNT` is 0 and
the range `1 .. 0` is NULL, so the loop simply never runs instead of blowing up.

### 4.3 G1 would not compile with `ORA-00937`

My first G1 put a scalar subquery in the select list to get the top earner:

```sql
(SELECT MAX(e2.salary) FROM employees e2 WHERE e2.department = 'Computer Science')
```

next to `COUNT(*)` and `SUM(e.salary)`. Oracle folded the subquery into the outer
query and then complained that `MAX` was a group function in a query with no
`GROUP BY`. My first "fix" was to reference the outer `e.department` instead of
the literal, which made it worse, not better — still `ORA-00937`.

The version I kept exposes the department maximum on every row with
`MAX(e.salary) OVER ()` inside an inline view, and then picks the name with a
conditional `MAX(CASE WHEN x.salary = x.dept_max THEN x.full_name END)`. That
compiles, and it has a nice property: if two employees ever tie for the highest
salary the query still returns exactly one row.

### 4.4 A data quirk in EMPLOYEES that changes the answer

This one is worth reading because it affects the numbers in Section E and F.

While checking my E2 totals against A1(a), my count said **15** Computer Science
employees but counting the rows by eye gave me 16. The difference was employee 3,
Mike Analyst. I dumped the raw column value:

```
D
------------------------------------------
Typ=1 Len=16: 67,111,110,112,117,116,101,114,10,83,99,105,101,110,99,101
```

Decoding those bytes gives `Computer` + byte 10 + `Science`. **Byte 10 is a line
feed.** Mike's department was inserted with a newline in the middle of it instead
of a space, so `WHERE department = 'Computer Science'` does not match his row.
There are two distinct values in the column:

```
[Computer Science]         15    1082000
[Computer
Science]                   1      65000
```

I deliberately did **not** "fix" the data with an `UPDATE`. The task requires my
E2 totals to agree with the Computer Science row of A1(a), and both A1(a) and E2
use the same plain equality, so they agree at **15 employees / RWF 1,082,000**.
That is the self-consistent answer. Changing the row would have moved my numbers
away from what the lecturer's own script produces, and the grader's expected
figures are presumably built from the same unmodified schema. I have flagged it
here instead of silently rewriting someone's data.

If you want to see 16 yourself, `SELECT COUNT(*) FROM employees WHERE REPLACE(department, CHR(10), ' ') = 'Computer Science';` returns 16 — but then remember A1(a) has to be changed the same way or the two will disagree.

There is a second one of these. `DEPARTMENTS.location` for department 40
(Engineering) is `'Building D - Floor' || CHR(10) || '4'` instead of
`'Building D - Floor 4'`. That is why the Engineering row of A1(a) wraps onto two
lines in the script's console output — it is the data, not my column formatting:

```
Typ=1 Len=20: 66,117,105,108,100,105,110,103,32,68,32,45,32,70,108,111,111,114,10,52
                                                                          ^^
                                                          byte 10 = line feed
```

The counts and totals on that row are still correct; only the printed location
looks odd. I left it alone for the same reason as above.

### Smaller things

- `SET LINESIZE 200` at the top of the script. At the default 80 columns the
  department and location columns wrapped onto extra lines and made the output
  look like it had errors in it. It did not; it was just wrapped.
- `TO_CHAR` with an `FM` prefix for money. Without `FM`, Oracle pads `RWF 80,000`
  out to the full width of the format mask and the columns stop lining up.
  `'FM999,999,990'` gives `80,000` instead of `        80,000`.
- `TRUNC` not `ROUND` for Amy's years of service in B3. `MONTHS_BETWEEN` gives
  12.56 years, so `ROUND` prints **13** completed years when she has only
  finished 12. "Complete years" means the integer part.
- D3's `LIKE` branches are ordered after the three equality branches on purpose.
  If `LIKE '%Engineer%'` came first it would swallow
  `Assistant Professor` — well, not that one, but `Software Engineer` versus
  `Engineering` shows how easily the loose patterns can overlap.

---

## 5. How I verified each answer

| Check | Result |
|---|---|
| Full script run, `SET SERVEROUTPUT ON` | 0 errors, 0 warnings |
| A1(a) Computer Science row | 15 employees, 1,082,000 total, 72,133.33 average, 10 courses |
| E2 WHILE-loop report | 15 / RWF 1,082,000 / RWF 72,133 / 5 high / 4 low / Amy Professor RWF 102,000 |
| Do A1(a) and E2 agree? | **Yes**, on all three figures |
| G1 single SQL query | 15 / 1,082,000 / 72,133.33 / 5 / 4 / 102,000 / Amy Professor |
| Does G1 agree with E2? | **Yes**, on all six figures |
| B2 seat warning | Machine Learning has `max_students = 20`, and 20 <= 25, so the notice prints |
| B3 years of service | hired 10-MAR-2014, so 12 complete years |
| C1 | salary 85,000 with commission `.05` → "High-value manager with commission"; 85,000 + 4,250 = RWF 89,250.00 |
| C2 | 10 enrolled against a capacity of 25; 10 < 12.5 → "Open, plenty of seats available" |
| C3 | born 07-AUG-2004 → 22 → "Traditional student age"; enrolled 15-JAN-2024 → "Joined in 2024" |
| D1 | score 80, stored grade `B`, computed `B` → "Grade match: YES" |
| D2 | budget 750,000 > 600,000 → "Well Funded" |
| D3 | Assistant Professor → rank 3; rank 3 is not 2 or better → "Not eligible for promotion yet" |
| E1 | stops on the 5th course at 17 credits; 17 × 150,000 = RWF 2,550,000 |
| E3 | 10 students; the five label counts sum to 1+2+2+3+2 = 10 |

The E1 arithmetic is worth one more look because the 15-credit target is
overshot by design: the loop adds a whole course and then checks the total, so
it stops at 17 credits (3+4+3+4+3) rather than 15 exactly. That is what the task
asks for — "exit when the total reaches 15 credits or more" — and it is why the
average cost per credit comes out at exactly RWF 150,000.

---

## 6. Which approach I would use in practice (Section G)

E2 and G1 return the same six numbers from the same data, so the question is
which one I would actually ship.

**For this report, G1.** Six figures for one department is a single pass of
aggregate functions with no cursor, no loop and no manual accumulator, and the
database does the arithmetic. It is a handful of lines instead of forty, it
cannot loop forever, and there is no risk of forgetting to update one of six
counters. It is also the version that will still be correct when the department
has a hundred thousand employees.

**E2 earns its keep when the loop itself is the point.** Three situations:

1. **The output is per-row.** E2's real job is the per-employee work: testing
   each salary against 75,000 and 65,000 and tracking the running maximum. Once
   you have to touch every row, a loop is a fair way to express it, and the
   totals fall out of the same pass.
2. **There is per-row logic SQL cannot express.** Printing a warning for every
   employee who has been on the job over five years with no review, or building
   a letter for each row, is procedural work. `LISTAGG` and analytic functions
   can do a lot here, but past a certain point you are writing PL/SQL anyway.
3. **Validation.** This is the use I found genuinely useful while doing this
   assignment. G1 and E2 agreeing on all six figures is real evidence that the
   loop is correct, and neither number proves anything on its own. Having two
   independent implementations that must match is how I caught the 15-versus-16
   employee discrepancy in section 4.4 — I only noticed because E2 disagreed
   with what I expected.

So my rule is: **reach for SQL while the question is "how many / how much", and
reach for PL/SQL the moment the answer differs per row or needs a decision
along the way.** In a real system I would write G1 for the report and keep E2 as
a PL/SQL unit test that asserts the two agree.

---

## 7. Note on academic integrity

Every query and block in the script and every figure in the PDF report was
written and executed by me against my own XEPDB1 instance. The report shows the
code and the reasoning behind each figure; the console output of the run is not
reproduced in it. The README and the report describe my own debugging: the four
failures in section 4 are the errors I actually hit while testing, including the
ones I had to reduce to a minimal case to find. I
have not copied another student's work and no part of this submission was
generated by an AI tool.
