"""Generates the SIMULATED school-marks dataset used for the analysis.

Real student marks cannot be shared (privacy), so this script creates a reproducible, anonymous
dataset (seed 8311) with deliberate data-quality problems that the PL/SQL cleaning step must fix.
Nothing in it describes real students. Run:  python data/generate_dataset.py
"""
import csv
import random

random.seed(8311)
N_STUDENTS = 300
SUBJECTS = ["Mathematics", "English", "Kinyarwanda", "Biology", "Chemistry", "Physics", "Geography", "History"]
# average difficulty of each subject (points added to a student's ability)
SUBJECT_EFFECT = {"Mathematics": -7, "English": 1, "Kinyarwanda": 6, "Biology": 0, "Chemistry": -4,
                  "Physics": -8, "Geography": 3, "History": 4}
# messy spellings that appear in raw reports
VARIANTS = {"Mathematics": ["Maths", "MATHEMATICS", "mathematics", "Math"],
            "Kinyarwanda": ["Kinyarwanda ", "KINYARWANDA"],
            "English": ["english", "ENGLISH"], "Physics": ["physics", "Phys."], "Chemistry": ["Chem.", "chemistry"],
            "Biology": ["biology", "Bio."], "Geography": ["Geo.", "geography"], "History": ["history", "Hist."]}
SCHOOLS = ["S001", "S002", "S003", "S004", "S005", "S006"]

def clamp(x, lo, hi):
    return max(lo, min(hi, x))

rows = []
rid = 0
for n in range(1, N_STUDENTS + 1):
    code = f"STU{n:04d}"
    school = random.choice(SCHOOLS)
    ability = random.gauss(60, 11)
    study_hours = clamp(random.gauss(6 + (ability - 60) * 0.12, 2.2), 0.5, 20)  # hours per week
    for term in (1, 2, 3):
        # steady improvement for students who study more
        trend = (term - 1) * (0.8 + 0.35 * (study_hours - 6))
        practice = clamp(ability + 0.9 * (study_hours - 6) * (term - 1) + random.gauss(0, 7), 5, 100)
        for subject in SUBJECTS:
            true = ability + SUBJECT_EFFECT[subject] + trend + random.gauss(0, 6)
            mark = round(clamp(true, 3, 99), 1)
            max_mark = 100
            if random.random() < 0.10:           # some schools mark out of 50
                mark, max_mark = round(mark / 2, 1), 50
            name = subject
            if random.random() < 0.18:           # inconsistent spelling
                name = random.choice(VARIANTS[subject])
            r = random.random()
            if r < 0.040:
                mark_out = ""                     # missing mark
            elif r < 0.055:
                mark_out = random.choice([-5, 120, 850, 105])   # impossible value
            else:
                mark_out = mark
            rid += 1
            rows.append({"record_id": rid, "student_code": code, "school_code": school, "class_level": "S3",
                         "school_year": 2025, "term": term, "subject": name, "mark": mark_out,
                         "max_mark": max_mark, "study_hours_week": round(study_hours, 1),
                         "practice_avg": round(practice, 1)})
            if random.random() < 0.03:            # duplicated line (sometimes with a different mark)
                dup = dict(rows[-1])
                rid += 1
                dup["record_id"] = rid
                if random.random() < 0.5 and dup["mark"] != "":
                    dup["mark"] = round(clamp(float(dup["mark"]) + random.choice([-3, -1, 2, 4]), 0, max_mark), 1)
                rows.append(dup)

with open("data/raw_marks_simulated.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print(f"{len(rows)} raw rows for {N_STUDENTS} simulated students")
