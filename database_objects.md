# Database objects: what each one does

Schema: STUDENT_SUPPORT (Oracle XE, XEPDB1)

## 1. Tables (25)

### Raw staging tables (6): the OULAD CSV files loaded as-is, all text
| Table | Contains |
|---|---|
| COURSES_RAW | Raw rows of courses.csv |
| STUDENT_INFO_RAW | Raw rows of studentInfo.csv |
| STUDENT_REGISTRATION_RAW | Raw rows of studentRegistration.csv |
| ASSESSMENTS_RAW | Raw rows of assessments.csv |
| STUDENT_ASSESSMENT_RAW | Raw rows of studentAssessment.csv |
| STUDENT_VLE_RAW | Raw rows of the 8 studentVle files (10.66M click rows) |

### Real data (OULAD), cleaned (7)
| Table | Contains |
|---|---|
| MODULES | The 7 course codes |
| MODULE_PRESENTATIONS | Each run of a module (e.g. 2013J) and its length in days |
| STUDENTS | The 28,785 distinct students (age band, region, education, etc.) |
| ENROLLMENTS | A student's registration in one module presentation, with dates and final result |
| ASSESSMENTS | The 206 assessments (type, due date, weight) |
| STUDENT_ASSESSMENTS | 173,912 submissions with date and score |
| WEEKLY_ENGAGEMENT | Clicks per enrollment per week (627,031 rows, from 10.66M click rows) |

### System tables (12)
| Table | Contains |
|---|---|
| ROLES | The 4 roles: STUDENT, LECTURER, SUPPORT, ADMIN |
| USERS | System accounts: username, role, status (ACTIVE/INACTIVE), link to a student |
| STAFF_PROFILES | Department details for lecturer and support staff |
| SUPPORT_SERVICES | The tutoring subjects and support services students can book |
| STAFF_SERVICES | Which staff member offers which service |
| MODULE_ASSIGNMENTS | Which lecturer teaches which module presentation |
| AVAILABILITY_SLOTS | Time slots created by staff (OPEN / BOOKED) |
| APPOINTMENTS | Bookings made by students (BOOKED / CANCELLED / COMPLETED / NO_SHOW) |
| SUPPORT_ALERTS | Early-warning alerts (low score, low engagement) and whether they were followed up |
| AUDIT_LOG | Permanent history of changes: who, what, when, old and new values |
| PREDICTIONS | Forecast results for each method, with the actual value for comparison |
| LOAD_REJECTS | Source rows rejected during loading, with the reason |

## 2. Triggers (10)
| Trigger | Table | Fires on | What it does |
|---|---|---|---|
| TRG_APPOINTMENT_RULES | APPOINTMENTS | Before insert | Checks the booking rules before an appointment is saved |
| TRG_APPOINTMENT_SLOT_STATUS | APPOINTMENTS | After insert/update | Keeps the slot status in step: booked -> BOOKED, cancelled -> OPEN again |
| TRG_ALERT_LINK | APPOINTMENTS | After insert/update | Links the student's open alert to the appointment that follows it up |
| TRG_LOW_SCORE_ALERT | STUDENT_ASSESSMENTS | After insert | Creates a support alert when a score is below 40 |
| TRG_AUDIT_APPOINTMENTS | APPOINTMENTS | After insert/update/delete | Writes who/what/when to AUDIT_LOG |
| TRG_AUDIT_SLOTS | AVAILABILITY_SLOTS | After insert/update/delete | Writes who/what/when to AUDIT_LOG |
| TRG_AUDIT_USERS | USERS | After insert/update/delete | Writes who/what/when to AUDIT_LOG (e.g. account deactivated) |
| TRG_AUDIT_STAFF_SERVICES | STAFF_SERVICES | After insert/update/delete | Writes who/what/when to AUDIT_LOG |
| TRG_AUDIT_MODULE_ASSIGNMENTS | MODULE_ASSIGNMENTS | After insert/update/delete | Writes who/what/when to AUDIT_LOG |
| TRG_AUDIT_LOG_IMMUTABLE | AUDIT_LOG | Before update/delete | Blocks any change or delete of history (ORA-20060) |

## 3. Packages and their procedures
| Package | Procedure | What it does |
|---|---|---|
| PKG_SECURITY | GET_ROLE | Returns the role of a user |
| PKG_SECURITY | REQUIRE_ACTIVE | Stops inactive accounts (ORA-20002) |
| PKG_SECURITY | REQUIRE_ROLE | Stops users whose role is not allowed (ORA-20003) and tags the session with the user for the audit log |
| PKG_BOOKING | CREATE_SLOT | Staff creates an availability slot |
| PKG_BOOKING | BOOK_APPOINTMENT | Student books an open slot for a service |
| PKG_BOOKING | CANCEL_APPOINTMENT | Cancels an appointment (students only their own) |
| PKG_BOOKING | MARK_APPOINTMENT | Staff marks an appointment completed or no-show |
| PKG_ADMIN | CREATE_STAFF | Admin creates a lecturer or support account |
| PKG_ADMIN | CREATE_SERVICE | Admin creates a support service |
| PKG_ADMIN | ASSIGN_SERVICE | Admin gives a staff member a service |
| PKG_ADMIN | ASSIGN_MODULE | Admin assigns a lecturer to a module presentation |
| PKG_ADMIN | SET_ACCOUNT_STATUS | Admin activates or deactivates an account |
| PKG_REPORTS | MY_APPOINTMENTS | Returns the caller's appointments |
| PKG_LOAD | RUN_LOAD | Runs the data load and prints the load report |
| PKG_APP | STUDENT_* , STAFF_* , ADMIN_* , LECTURER_MY_MODULES, LIST_SERVICES, LIST_VIEWS, SHOW_VIEW, CANCEL_APPOINTMENT | Entry points called by the web application; each checks the role, calls the package above and returns results to the screen |

## 4. Stand-alone procedures
| Procedure | What it does |
|---|---|
| LOAD_COURSES | Cleans and loads modules and module presentations |
| LOAD_STUDENTS | Cleans and loads students (fixes values like "10-20") |
| LOAD_ENROLLMENTS | Cleans and loads enrollments |
| LOAD_ASSESSMENTS | Loads assessments, fills blank exam dates |
| LOAD_STUDENT_ASSESSMENTS | Loads submissions, keeps blank scores as NULL |
| LOAD_WEEKLY_ENGAGEMENT | Aggregates 10.66M clicks into weekly engagement (rejects header rows) |
| CREATE_STUDENT_ACCOUNTS | Creates a user account for each student |
| SEED_DEMO_APPOINTMENTS | Generates demo slots and appointments (source = SEED) |
| RUN_FORECAST | Forecasts weekly low engagement (moving average and linear regression) |
| GENERATE_RISK_ALERTS | Creates LOW_SCORE and LOW_ENGAGEMENT alerts |
| LOG_AUDIT | Writes one row into AUDIT_LOG (used by the triggers) |
| MY_APPOINTMENTS | Returns a user's appointments as a cursor |

> Check before presenting: the trigger descriptions for TRG_APPOINTMENT_RULES and TRG_ALERT_LINK were written from the trigger names; read each trigger's code once and adjust the wording if needed.
