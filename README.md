Rwanda School Performance & Dropout Early-Warning System

Student: FAMILONI Isaac ENIOLUWA
Student ID: 26835
Course: INSY 8311 – Database Development with PL/SQL

1. Project Overview

The Rwanda School Performance & Dropout Early-Warning System is a database-driven application designed to help schools and education authorities monitor student performance, attendance, and potential dropout risks.

The system combines Oracle Database, PL/SQL, Python, machine learning, and a web-based dashboard. It provides role-based access, student registration, attendance recording, risk alerts, analytics, predictions, and an AI assistant.

2. Main Features

* Student registration and enrolment.
* Attendance recording and monitoring.
* Identification of students at risk of dropping out.
* Role-specific dashboards.
* School performance analytics and charts.
* Machine-learning-based prediction.
* AI Assistant for asking questions about available database information.
* Audit logging and database business rules.

3. Database Design

The project uses Oracle Database and contains 20 tables, including core entities and supporting tables.

The main entities include:

* USERS and ROLES
* DISTRICTS and SCHOOLS
* STUDENTS and CLASSES
* SUBJECTS and ENROLMENTS
* ATTENDANCE and ASSESSMENTS
* ACADEMIC_TERMS
* DROPOUT_RISK_ALERTS
* PROMOTIONS
* AUDIT_LOG

An Entity Relationship Diagram (ERD) is included in the project.

4. Data Management and PL/SQL

The database implementation includes:

* SQL table creation and relationships.
* Sequences and constraints.
* Data loading procedures.
* PL/SQL packages: PKG_AUTH and PKG_SCHOOL_MANAGEMENT.
* Four database triggers.
* Views for reporting and analysis.
* Business rules and exception handling.

The proposal references UNESCO education data containing 32,535 rows. However, that dataset has not been fully imported into the current demonstration database. The current demonstration records are synthetic.

5. User Roles

The application supports four roles:

1. Admin: Manages system-level information and reviews national-level information.
2. Head Teacher: Views school dashboards and reviews student performance and risk alerts.
3. Data Clerk: Registers students and records attendance.
4. District Education Officer: Reviews dropout alerts and district-level information.

The application provides different dashboards for these roles. Full school- and district-level data isolation remains a future security improvement.

6. Analytics and Reporting

The system uses SQL views and Python-based visualizations to present available information, including:

* Attendance patterns.
* Student dropout-risk alerts.
* School performance.
* Subject performance.

Charts are included in the Reports folder.

7. Machine Learning

The project includes machine-learning experiments using:

* Random Forest
* Logistic Regression

These models demonstrate how student-related information can support dropout-risk prediction. Predictions should be interpreted as decision-support information, not definitive conclusions.

8. AI Assistant

The AI Assistant is integrated into the Flask web application.

It uses:

* Ollama
* Llama 3 8B
* Oracle database views

It retrieves available information from the database and uses it to answer questions about dropout alerts and school performance.

The assistant is instructed to use the supplied database information and acknowledge when information is unavailable. AI-generated recommendations should be reviewed by users.

9. Technology Stack

Technology	Purpose
Oracle Database 23 Free	Database management
SQL and PL/SQL	Database logic
Python	Application and data processing
Flask	Web application
Pandas	Data processing
Scikit-learn	Machine learning
Ollama and Llama 3	AI Assistant
Bootstrap	User interface
Chart.js	Data visualization
Git and GitHub	Version control

10. Project Structure

FinalProject/
├── Database/
│   ├── 01_tables_and_data.sql
│   └── 02_packages_and_triggers.sql
├── Python/
│   ├── ai_assistant.py
│   ├── app.py
│   └── prediction.py
├── Reports/
│   ├── 01_attendance_chart.png
│   ├── 02_school_risk_chart.png
│   ├── 03_subject_scores_chart.png
│   ├── 26835_Familoni_Isaac_Proposal.Pdf
│   └── 26835_Familoni_Isaac_Report.pdf
├── ER_Diagram.png
└── README.md

11. Running the Application

Requirements

* Python 3
* Oracle Database
* Docker Desktop (if running Oracle in a container)
* Ollama
* Llama 3 8B model

Install Python dependencies

From the project root:

pip install flask oracledb ollama pandas scikit-learn

Start Ollama

ollama pull llama3:8b
ollama serve

Start the Flask application

Activate the Python virtual environment and run:

source .venv/bin/activate
python Python/app.py

Open the application in a browser:

http://127.0.0.1:5000

The Oracle database and Ollama service must be running for the relevant application features to work.

Run the prediction script

python Python/prediction.py

12. Limitations and Future Improvements

* Import and validate the complete UNESCO dataset.
* Implement stronger password-based authentication.
* Enforce school- and district-level data access restrictions.
* Expand the training dataset and evaluate model accuracy.
* Improve prediction monitoring and reporting.
* Expand the AI Assistant’s database coverage.

13. Conclusion

The project demonstrates how database development, PL/SQL programming, analytics, machine learning, and artificial intelligence can be combined to support school performance monitoring and early identification of potential student dropout risks.

It provides a foundation for a more comprehensive education monitoring and decision-support system.
##  Project Demonstration Video

Watch the full demonstration of the Rwanda School Performance & Dropout Early-Warning System:

[Watch Project Demonstration on Loom](https://www.loom.com/share/de558608f928496dad7481043d85795c)

