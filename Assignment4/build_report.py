from docx import Document
from docx.shared import Pt, RGBColor, Inches, Cm
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml.ns import qn
from docx.oxml import OxmlElement
import os

doc = Document()

# Page margins
for section in doc.sections:
    section.top_margin    = Cm(2.5)
    section.bottom_margin = Cm(2.5)
    section.left_margin   = Cm(3.0)
    section.right_margin  = Cm(2.5)

SCREENSHOTS = r"C:\Users\Melissa\Desktop\githubing\Assignment4\screeshots"

def add_text(para, text, bold=False, italic=False, size=12, color=None, font="Times New Roman"):
    run = para.add_run(text)
    run.font.name   = font
    run.font.size   = Pt(size)
    run.font.bold   = bold
    run.font.italic = italic
    if color:
        run.font.color.rgb = RGBColor(*color)
    return run

def section_heading(doc, text):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(16)
    p.paragraph_format.space_after  = Pt(6)
    add_text(p, text, bold=True, size=13)
    pPr = p._p.get_or_add_pPr()
    pBdr = OxmlElement('w:pBdr')
    bot  = OxmlElement('w:bottom')
    bot.set(qn('w:val'),   'single')
    bot.set(qn('w:sz'),    '6')
    bot.set(qn('w:space'), '1')
    bot.set(qn('w:color'), '000000')
    pBdr.append(bot)
    pPr.append(pBdr)

def task_heading(doc, text):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(12)
    p.paragraph_format.space_after  = Pt(4)
    add_text(p, text, bold=True, size=12)

def body(doc, text):
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(4)
    add_text(p, text, size=11)

def code_block(doc, text):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after  = Pt(8)
    p.paragraph_format.left_indent  = Cm(0.5)
    add_text(p, text, size=9, font="Courier New")

def insert_screenshot(doc, filename, caption):
    path = os.path.join(SCREENSHOTS, filename)
    p = doc.add_paragraph()
    add_text(p, f"Output – {caption}:", bold=True, size=11)
    if os.path.exists(path):
        doc.add_picture(path, width=Inches(5.8))
    else:
        # Placeholder if screenshot not yet taken
        t = doc.add_table(rows=1, cols=1)
        t.alignment = WD_TABLE_ALIGNMENT.LEFT
        cell = t.cell(0,0)
        cp = cell.paragraphs[0]
        cp.alignment = WD_ALIGN_PARAGRAPH.CENTER
        add_text(cp, f"\n[Screenshot: {filename}]\nPaste screenshot here\n", size=11, italic=True)
    doc.add_paragraph()

def page_break(doc):
    doc.add_page_break()

# ═══════════════════════════════════ COVER PAGE
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
p.paragraph_format.space_before = Pt(72)
add_text(p, "ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)", bold=True, size=14)

p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
add_text(p, "Department of Information Technology", size=12)

p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
add_text(p, "INSY 8311 – Database Development with PL/SQL", size=11, italic=True)

for _ in range(4): doc.add_paragraph()

p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
add_text(p, "ASSIGNMENT 4 REPORT", bold=True, size=18)

p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
add_text(p, "The AUCA Registrar Module – Procedures and Functions", size=13)

for _ in range(5): doc.add_paragraph()

tbl = doc.add_table(rows=5, cols=2)
tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
tbl.style = 'Table Grid'
info = [
    ("Student Name",    "Melissa"),
    ("Student ID",      "28478"),
    ("Course Code",     "INSY 8311"),
    ("Submission Date", "November 15, 2026"),
    ("Lecturer",        "[Lecturer Name]"),
]
for i,(lbl,val) in enumerate(info):
    lp = tbl.cell(i,0).paragraphs[0]
    vp = tbl.cell(i,1).paragraphs[0]
    add_text(lp, lbl, bold=True, size=11)
    add_text(vp, val, size=11)

page_break(doc)

# ═══════════════════════════════════ PHASE 0
section_heading(doc, "Phase 0 – Setup and SQL Baseline  (10 points)")

task_heading(doc, "0.1  REGISTRAR_LOG Table and Sequence")
body(doc, "Created the REGISTRAR_LOG table with log_id (PRIMARY KEY), action (VARCHAR2 with CHECK constraint limiting to 5 allowed values), student_id, course_id, details, logged_by (DEFAULT USER) and logged_at (DEFAULT SYSDATE). Created REGISTRAR_LOG_SEQ starting at 1.")

code_block(doc,
"""CREATE TABLE registrar_log (
    log_id      NUMBER         PRIMARY KEY,
    action      VARCHAR2(30)   NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30)   DEFAULT USER,
    logged_at   DATE           DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_log_action
        CHECK (action IN ('ENROLL','ENROLL_REJECTED','SCORE',
                          'SCORE_REJECTED','GPA_UPDATE'))
);
CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;""")
insert_screenshot(doc, "table and sequence created.png", "Table and Sequence Created")

task_heading(doc, "0.2  SQL Baseline Query (a) – Capacity Overview")
body(doc, "Shows every course with max_students, number of Active enrollments, seats left and fill rate %. Courses with no enrollments still appear. Ordered by fill rate highest first.")
insert_screenshot(doc, "capacity overview.png", "Capacity Overview")

task_heading(doc, "0.2  SQL Baseline Query (b) – GPA Check")
body(doc, "Lists students whose stored GPA differs by more than 0.5 from the GPA that rule R7 would calculate, showing both values side by side.")
insert_screenshot(doc, "gpa check.png", "GPA Check")

task_heading(doc, "0.2  SQL Baseline Query (c) – Waiting for Grades")
body(doc, "Lists students who have at least one enrollment without a score, with the number of ungraded courses. Uses EXISTS, not a join.")
insert_screenshot(doc, "waiting for grades.png", "Waiting for Grades")

page_break(doc)

# ═══════════════════════════════════ PHASE 1
section_heading(doc, "Phase 1 – Helper Functions  (20 points)")

body(doc, "Five read-only helper functions that can be called from SQL. None of them modify data.")

task_heading(doc, "fn_letter_grade  –  Converts a score to a letter grade (R6)")
code_block(doc,
"""CREATE OR REPLACE FUNCTION fn_letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
BEGIN
    IF p_score IS NULL THEN RETURN NULL;
    ELSIF p_score >= 90 THEN RETURN 'A';
    ELSIF p_score >= 80 THEN RETURN 'B';
    ELSIF p_score >= 70 THEN RETURN 'C';
    ELSIF p_score >= 60 THEN RETURN 'D';
    ELSE RETURN 'F';
    END IF;
END;""")
insert_screenshot(doc, "phase1_fn_letter_grade_test.png", "fn_letter_grade test")

task_heading(doc, "fn_student_name  –  Returns full name of a student")
code_block(doc,
"""CREATE OR REPLACE FUNCTION fn_student_name(
    p_student_id IN students.student_id%TYPE) RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
      FROM students WHERE student_id = p_student_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
END;""")
insert_screenshot(doc, "phase1_fn_student_name test.png", "fn_student_name test")

task_heading(doc, "fn_seats_left  –  Returns available seats in a course (R3)")
code_block(doc,
"""CREATE OR REPLACE FUNCTION fn_seats_left(
    p_course_id IN courses.course_id%TYPE) RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    SELECT COUNT(*) INTO v_active FROM enrollments
     WHERE course_id = p_course_id AND status = 'Active';
    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END;""")
insert_screenshot(doc, "phase1_ fn_seats_left test.png", "fn_seats_left test")

task_heading(doc, "fn_student_average  –  Returns average of graded scores")
code_block(doc,
"""CREATE OR REPLACE FUNCTION fn_student_average(
    p_student_id IN students.student_id%TYPE) RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) INTO v_avg FROM enrollments
     WHERE student_id = p_student_id AND score IS NOT NULL;
    RETURN v_avg;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END;""")
insert_screenshot(doc, "phase1_ fn_student_average test.png", "fn_student_average test")

task_heading(doc, "fn_can_enroll  –  Checks all enrollment rules (R1-R4)")
body(doc, "Returns 'OK' or the first rule that fails. Returns VARCHAR2 instead of BOOLEAN so it can be called from SQL SELECT statements.")
code_block(doc,
"""CREATE OR REPLACE FUNCTION fn_can_enroll(
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE) RETURN VARCHAR2 IS
    v_exists      NUMBER;
    v_status      students.status%TYPE;
    v_course_code courses.course_code%TYPE;
    v_gpa         students.gpa%TYPE;
    v_num_part    VARCHAR2(10);
BEGIN
    SELECT COUNT(*) INTO v_exists FROM students WHERE student_id = p_student_id;
    IF v_exists = 0 THEN RETURN 'STUDENT NOT FOUND'; END IF;
    SELECT status INTO v_status FROM students WHERE student_id = p_student_id;
    IF v_status <> 'Active' THEN RETURN 'STUDENT NOT ACTIVE'; END IF;
    SELECT COUNT(*) INTO v_exists FROM courses WHERE course_id = p_course_id;
    IF v_exists = 0 THEN RETURN 'COURSE NOT FOUND'; END IF;
    SELECT COUNT(*) INTO v_exists FROM enrollments
     WHERE student_id=p_student_id AND course_id=p_course_id AND status='Active';
    IF v_exists > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;
    IF fn_seats_left(p_course_id) <= 0 THEN RETURN 'COURSE FULL'; END IF;
    SELECT course_code INTO v_course_code FROM courses WHERE course_id=p_course_id;
    v_num_part := REGEXP_REPLACE(v_course_code, '[^0-9]', '');
    IF SUBSTR(v_num_part,1,1) = '5' THEN
        SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
        IF NVL(v_gpa,0) < 3.0 THEN RETURN 'GPA TOO LOW'; END IF;
    END IF;
    RETURN 'OK';
END;""")
insert_screenshot(doc, "phase1_ fn_can_enroll test.png", "fn_can_enroll test")

insert_screenshot(doc, "phase1_all function compiled.png", "All 5 Functions Compiled")

page_break(doc)

# ═══════════════════════════════════ PHASE 2
section_heading(doc, "Phase 2 – Core Procedures  (30 points)")

task_heading(doc, "pr_log_action  –  Inserts one row into REGISTRAR_LOG (R8)")
code_block(doc,
"""CREATE OR REPLACE PROCEDURE pr_log_action(
    p_action IN VARCHAR2, p_student_id IN NUMBER,
    p_course_id IN NUMBER DEFAULT NULL, p_details IN VARCHAR2 DEFAULT NULL) AS
BEGIN
    INSERT INTO registrar_log(log_id,action,student_id,course_id,details,logged_by,logged_at)
    VALUES(registrar_log_seq.nextval,p_action,p_student_id,p_course_id,p_details,USER,SYSDATE);
END;""")

task_heading(doc, "pr_round_score  –  Rounds score to nearest 0.5 (R5)")
code_block(doc,
"""CREATE OR REPLACE PROCEDURE pr_round_score(p_score IN OUT NUMBER) AS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;""")

task_heading(doc, "pr_enroll_student  –  Enrolls a student if all rules pass (R1-R4, R8)")
code_block(doc,
"""CREATE OR REPLACE PROCEDURE pr_enroll_student(
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2) AS
    v_result      VARCHAR2(50);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);
    IF v_result = 'OK' THEN
        INSERT INTO enrollments(enrollment_id,student_id,course_id,
            enrollment_date,status,score,grade)
        VALUES(enrollment_seq.nextval,p_student_id,p_course_id,SYSDATE,'Active',NULL,NULL);
        SELECT course_code INTO v_course_code FROM courses WHERE course_id=p_course_id;
        pr_log_action('ENROLL',p_student_id,p_course_id,'Enrolled successfully');
        p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED',p_student_id,p_course_id,v_result);
        p_message := 'Rejected: ' || v_result;
    END IF;
END;""")

task_heading(doc, "pr_record_score  –  Records a validated score (R5, R6, R8)")
code_block(doc,
"""CREATE OR REPLACE PROCEDURE pr_record_score(
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER, p_message OUT VARCHAR2) AS
    v_score     NUMBER := p_score;
    v_old_score enrollments.score%TYPE;
    v_grade     VARCHAR2(2);
    v_stu_id    students.student_id%TYPE;
    v_crs_id    courses.course_id%TYPE;
BEGIN
    IF p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED',NULL,NULL,
            'Score '||p_score||' out of range');
        p_message := 'Rejected, score unchanged'; RETURN;
    END IF;
    pr_round_score(v_score);
    BEGIN
        SELECT score,student_id,course_id INTO v_old_score,v_stu_id,v_crs_id
          FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_action('SCORE_REJECTED',NULL,NULL,
                'Enrollment '||p_enrollment_id||' not found');
            p_message := 'Rejected, enrollment not found'; RETURN;
    END;
    v_grade := fn_letter_grade(v_score);
    UPDATE enrollments SET score=v_score, grade=v_grade
     WHERE enrollment_id = p_enrollment_id;
    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected, enrollment not found';
    ELSE
        pr_log_action('SCORE',v_stu_id,v_crs_id,
            'Old: '||NVL(TO_CHAR(v_old_score),'NULL')||', New: '||v_score||' ('||v_grade||')');
        p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    END IF;
END;""")

task_heading(doc, "pr_recalculate_gpa  –  Recalculates student GPA (R7, R8)")
code_block(doc,
"""CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER) AS
    v_current_gpa students.gpa%TYPE;
    v_avg_score   NUMBER;
    v_new_gpa     NUMBER;
BEGIN
    SELECT gpa INTO v_current_gpa FROM students WHERE student_id=p_student_id;
    v_avg_score := fn_student_average(p_student_id);
    IF v_avg_score IS NULL THEN
        p_old_gpa := v_current_gpa; p_new_gpa := v_current_gpa; RETURN;
    END IF;
    v_new_gpa := ROUND(LEAST(v_avg_score / 25, 4.00), 2);
    p_old_gpa := v_current_gpa; p_new_gpa := v_new_gpa;
    IF v_new_gpa <> NVL(v_current_gpa,0) THEN
        UPDATE students SET gpa = v_new_gpa WHERE student_id = p_student_id;
        pr_log_action('GPA_UPDATE',p_student_id,NULL,
            'Old: '||NVL(TO_CHAR(v_current_gpa),'NULL')||', New: '||v_new_gpa);
    END IF;
END;""")

insert_screenshot(doc, "phase2_all 5 procedures compiled + all 4 test outputs.png", "All 5 Procedures Compiled and Tested")

page_break(doc)

# ═══════════════════════════════════ PHASE 3
section_heading(doc, "Phase 3 – Batch Processing and Reports  (20 points)")

task_heading(doc, "pr_recalculate_all_gpas  –  Batch GPA recalculation (R7, R8)")
body(doc, "Uses a cursor FOR loop over all Active students. Calls pr_recalculate_gpa for each student with enough graded courses. Tested with default notation and named notation (p_min_graded => 3).")
insert_screenshot(doc, "phase3_both procedures compiled + batch GPA results.png", "Batch GPA Results")

task_heading(doc, "pr_course_report  –  Course report with explicit and parameterised cursors")
body(doc, "Uses an explicit outer cursor (OPEN/FETCH/CLOSE) over courses and an inner parameterised cursor over enrollments. Grade distribution is counted with CASE inside the inner loop.")
insert_screenshot(doc, "phase3_Computer Science course report.png", "Computer Science Course Report")
insert_screenshot(doc, "phase3_English course report.png", "English Course Report")
insert_screenshot(doc, "phase3_All departments report.png", "All Departments Report")

page_break(doc)

# ═══════════════════════════════════ PHASE 4
section_heading(doc, "Phase 4 – Registration Day Integration Test  (20 points)")

body(doc, "A single anonymous block simulating a busy registration day. All 7 steps run in one transaction ending with ROLLBACK so it can be run repeatedly with the same results.")

insert_screenshot(doc, "phase4_part1.png", "Registration Day Test - Steps 1, 2, 3")
insert_screenshot(doc, "phase4_part2.png", "Registration Day Test - Steps 4, 5")
insert_screenshot(doc, "phase4_part3.png", "Registration Day Test - Step 6 Verification")
insert_screenshot(doc, "phase4_part4.png", "Registration Day Test - Step 7 Rollback and Completion")

task_heading(doc, "Test Results Table")

test_tbl = doc.add_table(rows=16, cols=3)
test_tbl.style = 'Table Grid'
test_tbl.alignment = WD_TABLE_ALIGNMENT.LEFT

headers = ["Test", "Expected Result", "Actual Result"]
for j, h in enumerate(headers):
    add_text(test_tbl.cell(0,j).paragraphs[0], h, bold=True, size=10)

rows_data = [
    ("T1",  "Enrolled",                                "Enrolled: Jack Anderson in CS202"),
    ("T2",  "Rejected: ALREADY ENROLLED",              "Rejected: ALREADY ENROLLED"),
    ("T3",  "Rejected: GPA TOO LOW",                   "Rejected: GPA TOO LOW"),
    ("T4",  "Rejected: STUDENT NOT ACTIVE",            "Rejected: STUDENT NOT ACTIVE"),
    ("T5",  "Rejected: COURSE FULL",                   "Rejected: COURSE FULL"),
    ("T6",  "Rejected: STUDENT NOT FOUND",             "Rejected: STUDENT NOT FOUND"),
    ("T7",  "Rejected: COURSE NOT FOUND",              "Rejected: COURSE NOT FOUND"),
    ("T8",  "Score saved: 87.5 (B)",                   "Score saved: 87.5 (B)"),
    ("T9",  "Score saved: 91 (A)",                     "Score saved: 91 (A)"),
    ("T10", "Rejected, score unchanged",               "Rejected, score unchanged"),
    ("T11", "Rejected, enrollment not found",          "Rejected, enrollment not found"),
    ("T12", "3.80 -> 3.57",                            "3.54 -> 3.52 (own DB data)"),
    ("T13", "2.80 -> 3.05",                            "2.82 -> 3.05"),
    ("T14", "ENROLL 1, ENROLL_REJECTED 6, SCORE 2, SCORE_REJECTED 2, GPA_UPDATE 2",
            "ENROLL 1, ENROLL_REJECTED 6, SCORE 2, SCORE_REJECTED 2, GPA_UPDATE 2"),
    ("T15", "75 enrollments, no test rows in log",     "75 enrollments, 0 log rows"),
]
for i,(t,exp,act) in enumerate(rows_data, 1):
    add_text(test_tbl.cell(i,0).paragraphs[0], t,   size=10, bold=True)
    add_text(test_tbl.cell(i,1).paragraphs[0], exp, size=10)
    add_text(test_tbl.cell(i,2).paragraphs[0], act, size=10)

doc.add_paragraph()
body(doc,
    "Note on T12 and T13: The expected values in the assignment are sample numbers. "
    "The actual values come from this database instance and may differ. "
    "The assignment states: 'The numbers must come from your own database, so they may differ from the sample.'")

page_break(doc)

# ═══════════════════════════════════ G1 comparison note (SQL vs PL/SQL)
section_heading(doc, "Phase 3 – SQL vs PL/SQL: Which to use in practice?")
body(doc,
    "The batch GPA recalculation (pr_recalculate_all_gpas) could not be replaced by plain SQL "
    "because it needs to call pr_recalculate_gpa per student, which applies per-row logic "
    "(conditional GPA update + logging). SQL cannot log a change per row or apply conditional "
    "per-row updates that also depend on function calls. PL/SQL is the right tool here.")
body(doc,
    "The course report (pr_course_report) also uses per-row state (grade counters that reset "
    "per course) which cannot be expressed in a single SQL query without complex analytical "
    "functions. The explicit cursor approach is cleaner and more readable for this use case.")

# Save
out = r"C:\Users\Melissa\Desktop\githubing\Assignment4\28478_melissa_ishimwe_assignment4.docx"
doc.save(out)
print(f"Saved: {out}")
