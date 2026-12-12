# Report outline

This Markdown outline can be converted to a report document or presentation after the database and notebooks are complete.

## 1. Title and problem statement

- Project title
- INSY 8311 course context
- Student name and ID
- Rwanda mental-health awareness problem
- Purpose of screening and awareness
- Screening limitation: the system does not provide a diagnosis

## 2. Project users

### Citizen

- Register
- Complete the 42 DASS questions
- Receive depression, anxiety, and stress scores
- Read severity bands and advice

### Counsellor

- Sign in
- View cases and alerts
- Claim cases
- Add notes
- Close cases

### Administrator

- Use the staff package
- Review case and alert summaries
- Review aggregate severity reporting

## 3. Dataset

- DASS-42 source and codebook
- Approximate 39,775 rows
- 172 source columns
- Answers coded 1-4
- Time and demographic fields
- Limitation: source records are not necessarily Rwanda-specific
- Rwanda information comes mainly from website respondents

## 4. Database design

- Reference data: roles, questions, severity bands, recommendations
- Citizens and users
- Screenings and answers
- Results and chat messages
- Cases, alerts, counsellor notes, audit records
- ERD source: `docs/erd.mmd`
- Constraints and primary/foreign-key relationships

## 5. Data loading and cleaning

Document the complete load process:

1. Copy `data.csv` to `C:\mindcheck_data`.
2. Generate staging SQL.
3. Create the Oracle directory as SYSTEM.
4. Create the external staging table.
5. Convert answer and demographic text to validated values.
6. Rejected rows are retained with reasons.

Include the final result from:

```sql
SELECT * FROM v_load_report;
```

Explain:

- Answers 1-4 are stored as 0-3 for raw-score calculations
- Invalid answers are rejected
- Unknown countries become `UNKNOWN`
- Gender and education values are mapped or left not stated
- Ages outside 10-100 are rejected
- Under-60-second or over-3-hour responses are rejected
- Loaded rows must remain above 10,000

## 6. Oracle business rules

Document and explain:

- The question sequence in `chatbot_pkg`
- Answer validation
- Score totals
- Severity-band lookup
- Result recommendations
- Alerts and case creation triggers
- Staff package role checks
- Prediction trigger
- Audit and screening active-status rules

## 7. Analysis and charts

Add chart files from `docs/screenshots/` and explain:

- Depression/anxiety/stress distributions
- Demographic comparisons
- Country or education patterns
- Correlation findings
- Data limitations and possible bias

## 8. Three findings

Copy the final findings printed by `analysis.ipynb` here.

For each finding, state:

- The result
- Which view or chart supports it
- Whether it is a dataset observation
- What it does not prove

## 9. Prediction

Document:

- Prediction inputs
- Training methods
- Metrics table
- Reason for selecting linear regression
- Stored coefficients
- `predict_dep_score(p_anx, p_str)` function
- Trigger behavior that stores predicted risk

Example validation:

```sql
SELECT predict_dep_score(10, 15) FROM dual;
```

## 10. Ask your system

Explain:

- Why Ollama is optional
- That the AI account is read-only
- The approved views granted to MINDCHECK_RO
- The separation between database data and AI output
- The need to keep AI evidence grounded in Oracle views

## 11. Website and staff interface

Include screenshots of:

- Citizen start page
- Question screen
- Results screen
- Staff sign-in page
- Cases page
- Alerts page
- Admin report page

Describe the Flask-to-PL/SQL route flow and JSON error handling.

## 12. Testing evidence

Record:

- SQL validity checks
- External-table row count
- Load report
- Chatbot rollback test
- Citizen test result
- High-answer alert and case test
- Counsellor and admin tests
- Python and Jupyter environment checks

## 13. Conclusion

Summarize what was implemented, what limitations remain, and what future work is possible.

Do not represent the system as a medical diagnostic device.
