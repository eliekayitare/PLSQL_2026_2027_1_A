 Student Registration and Academic Records Management System

 1. Problem

Universities may lose or have difficulty retrieving students academic information and examination marks, examination attendance records,Students may also lose their examination attendance slips or proof.

The system will help preserve student information and academic records, and make it easier to retrieve and verify them when needed.

2. Users

System administrator: Manages system users, roles, and access permissions.
Registrar office:Registers students and manages student academic information.
Lecturer:Enters and manages examination marks for assigned courses.
Examination Officer: Records and verifies examination attendance.
Student: Views personal academic records and examination results.


3. Real Data

The project uses the Open University Learning Analytics Dataset (OULAD) obtained from the UCI Machine Learning Repository.

Dataset source: https://archive.ics.uci.edu/dataset/349/open+university+learning+analytics+dataset

The dataset originates from the Open University in the United Kingdom. Five CSV files were selected for this project:

studentInfo.csv

studentRegistration.csv

courses.csv

assessments.csv

studentAssessment.csv

4. Business Rules

. Each student must have a unique student ID.
. A student must be registered before enrolling in a course.
. Only authorized lecturers can enter or update marks.
. Examination attendance must be recorded by an authorized examination officer.
. Student academic records must be backed up and recoverable.

5. Business Questions

. What are the examination results of a particular student?
. Which students have not yet received examination marks?
. Which students were recorded as attending a particular examination?
. What is the average examination mark for each course?
. Which students have missing or incomplete academic records?