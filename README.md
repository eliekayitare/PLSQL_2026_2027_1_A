# Rwanda School Performance & Dropout Early-Warning System
**Student:** FAMILONI Isaac ENIOLUWA | **ID:** 26835
**Course:** INSY 8311 Database Development with PL/SQL

## 1. Problem Overview
Rwanda's education sector collects large amounts of data, but it is fragmented across different systems and paper registers. Head teachers and District Officers cannot quickly identify which students are at risk of dropping out. This project builds a centralized Oracle database that loads real public data, enforces business rules automatically, predicts dropout risks using machine learning, and provides an AI interface to answer natural language questions.

## 2. Database Design (15 Core Tables)
The database was designed with 15 related core tables, complete with primary keys, foreign keys, and constraints. 
Core tables include: `USERS`, `ROLES`, `DISTRICTS`, `SCHOOLS`, `STUDENTS`, `CLASSES`, `SUBJECTS`, `ENROLMENTS`, `ATTENDANCE`, `ASSESSMENTS`, `GRADES`, `ACADEMIC_TERMS`, `DROPOUT_RISK_ALERTS`, `PROMOTIONS`, and `AUDIT_LOG`.
*(Note: An additional `PREDICTIONS` table and a `SYSTEM_SETTINGS` table were added to support the Machine Learning and live rule-change requirements).*

## 3. Real Data Loading & Cleaning
- **Data Source:** UNESCO SDG 4 and Other Policy Relevant Indicators from HDX (Humanitarian Data Exchange). 
- **Total Rows:** 32,535 raw rows imported into the staging table (`STG_UNESCO_EDUCATION`).
- **Cleaning Process:** A PL/SQL procedure (`load_and_clean_data`) using `BULK COLLECT` was created to clean the data. It successfully loaded 10,000 valid synthetic student records into the main tables and rejected 62 bad rows (e.g., missing values, invalid years), logging them into the `REJECTED_ROWS` table. A report was generated in the `LOAD_REPORT` table.

## 4. Business Rules, Roles & Triggers
- **Roles & Security:** The `pkg_auth` package ensures only Active users with the correct role (Data Clerk, Head Teacher, etc.) can execute actions like registering students or recording scores.
- **Business Rules:** `pkg_school_management` enforces rules such as preventing a school from exceeding its capacity and ensuring scores are between 0 and 100.
- **Triggers (4 Automatic Actions):**
  1. `trg_calculate_grade`: Automatically calculates the letter grade (A, B, C, D, F) when a score is inserted.
  2. `trg_create_dropout_alert`: A compound trigger that calculates attendance rates and creates a dropout alert if it drops below the threshold stored in the `SYSTEM_SETTINGS` table (allows for live rule changes).
  3. `trg_close_alerts_on_school_deactivate`: Automatically closes all open alerts if a school is deactivated.
  4. `trg_audit_student_status`: Records all student status changes in the `AUDIT_LOG` table for history tracking.

## 5. Answers, Charts & Prediction
- **Charts & Findings:** Generated in Excel using SQL views. Finding 1: 50% absenteeism rate triggered over 500 alerts. Finding 2: `School_10405` has the highest dropout risk (55 students). Finding 3: Average scores are consistent across subjects (around 69%).
- **Prediction:** A Python script (`prediction.py`) compares two machine learning methods: Linear Regression and Decision Trees using `scikit-learn`. The data is split into 80% training and 20% testing to prevent data leakage and provide a realistic error rate. The system updates the `PREDICTIONS` table with the results.

## 6. Ask Your System (AI)
A Python script (`ai_assistant.py`) connects to the Oracle database and reads data from the `v_dropout_risk_overview` and `v_subject_performance` views. It sends this data to a free local AI model (Ollama Llama 3) which answers natural language questions using *only* the data provided, ensuring zero hallucination and no unauthorized data changes.

## 7. How to Run the System
1. Run the SQL scripts in the `Database` folder to build the tables, load the data, and compile the packages and triggers.
2. Run `py app.py` in the `Python` folder to launch the professional Web Interface (Flask) and interact with the system visually.
3. Run `py ai_assistant.py` to interact with the AI assistant via the terminal.
4. Run `py prediction.py` to execute the machine learning models and update predictions.