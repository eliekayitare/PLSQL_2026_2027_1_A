# Road Safety and Hotspot Management System (RSHMS)

**A Database-Driven Road Safety Information and Hotspot Management System**

---

## Project Information

| Detail | Information |
|---|---|
| **Student Name** | Mutangana Joseph |
| **Student ID** | 29061 |
| **Institution** | Adventist University of Central Africa (AUCA) |
| **Course** | Database Development with PL/SQL |
| **Project Title** | Road Safety and Hotspot Management System (RSHMS) |
| **Database** | Oracle Database 21c XE |
| **Academic Year** | 2026–2027 |

---

## 1. Project Overview

The Road Safety and Hotspot Management System (RSHMS) is a database-driven application developed to support the management, exploration, and analysis of road collision information.

The system uses historical road safety data from Great Britain for 2025. It integrates an Oracle database, PL/SQL database programming, a Streamlit web application, an AI-powered assistant, and Power BI dashboards.

RSHMS provides a centralized environment where road safety officers, data analysts, and authorized administrators can explore collision records, understand collision severity, examine vehicle and casualty information, and identify geographical collision hotspots.

## 2. Project Objectives

The main objectives of RSHMS are to:

- Design and implement a relational database using Oracle Database.
- Develop PL/SQL programs to support database operations and application functionality.
- Prepare and integrate road safety datasets into a structured data warehouse.
- Maintain data integrity through database constraints and relationships.
- Develop user registration and authentication functionality.
- Provide an AI assistant for conversational access to road safety information.
- Develop interactive Power BI dashboards for road safety analysis.
- Support the identification and exploration of geographical collision hotspots.

## 3. Problem Statement

Road safety information can be difficult to explore when collision, vehicle, and casualty records are stored in separate datasets or presented in formats that require technical knowledge to interpret.

Without a structured database and accessible analytical tools, examining collision severity, understanding road conditions, and identifying geographical areas with high collision activity can become time-consuming.

RSHMS addresses this challenge by integrating road safety datasets into an Oracle database and providing application-based access to the information through interactive dashboards and an AI assistant.

## 4. Data Source and Project Scope

The project uses the 2025 Great Britain road safety datasets published by the UK Department for Transport.

The system works with three principal datasets:

1. **Collisions:** Information about collision dates, times, locations, severity, road conditions, and other collision characteristics.
2. **Vehicles:** Information about vehicles involved in recorded collisions.
3. **Casualties:** Information about people involved in recorded collisions and their characteristics.

The project focuses on historical 2025 road safety records from Great Britain.

The AI assistant is restricted to the information available in the RSHMS database. It is not intended to provide information about unrelated geographical locations or make unsupported claims beyond the available data.

## 5. Technologies Used

| Technology | Application in RSHMS |
|---|---|
| Oracle Database 21c XE | Relational database and data warehouse |
| SQL | Database queries and data manipulation |
| PL/SQL | Database packages, procedures, functions, and business logic |
| Python | Application development and integration |
| Streamlit | Web application interface |
| Groq API | AI assistant integration |
| Power BI | Interactive dashboards and data visualization |

## 6. System Architecture

RSHMS consists of interconnected components that work together to provide road safety information and analytical functionality.

### 6.1 Database Layer

Oracle Database serves as the central data storage and management layer.

It contains the collision, vehicle, and casualty warehouse tables, lookup tables, user information, logging functionality, and database constraints.

PL/SQL is used to implement database-side functionality and support application operations.

### 6.2 Application Layer

The Streamlit web application provides the user-facing interface.

It includes user registration, authentication, and access to the system's main functionality.

### 6.3 AI Assistant

The AI assistant integrates a Groq-hosted language model with application-defined database retrieval tools.

It allows users to ask questions about RSHMS
The assistant operates in a read-only capacity. It can retrieve and explain information but cannot directly modify database records.

### 6.4 Business Intelligence Layer

Power BI provides interactive visualizations of the road safety warehouse.

Users can explore collision statistics, severity distributions, vehicle information, casualty information, and geographical collision patterns.

## 7. Database Design and Implementation

The RSHMS database was designed and implemented using Oracle Database 21c XE.

The database contains three principal warehouse tables:

- `COLLISIONS`
- `VEHICLES`
- `CASUALTIES`

These tables are supported by lookup tables that provide descriptive classifications for coded attributes, including collision severity, road types, weather conditions, lighting conditions, vehicle types, and other road safety characteristics.

The database also includes user-management functionality and a logging table named `RSHMS_LOGS`.

Primary key and foreign key constraints establish record identification and relationships between the database tables. The database design also establishes the relationship between casualties and vehicles.

### Database Structure

The following diagram illustrates the main structure of the RSHMS database, including its principal warehouse tables, lookup tables, and application-related tables.

![RSHMS Database Structure](screenshots/07_database_structure.png)

### 7.1 Data Warehouse Records

The final warehouse contains the following records:

| Warehouse Table | Number of Records |
|---|---:|
| COLLISIONS | 101,525 |
| VEHICLES | 183,984 |
| CASUALTIES | 127,883 |
| **Total** | **413,356** |

### 7.2 Data Preparation and Cleaning

Before loading the records into the final warehouse, the supplied datasets underwent data profiling, cleaning, and validation.

The preparation process involved:

- Identifying duplicate records.
- Examining missing and invalid values.
- Applying documented cleaning rules.
- Retaining legitimate documented values.
- Recording issues requiring further investigation.
- Loading approved records into the final warehouse.
- Validating record counts and database relationships.

The final warehouse was validated through record-count checks, NULL checks, primary key constraints, foreign key constraints, and orphan-record checks.

## 8. Main System Modules
### 8.1 Staff Registration

The staff registration module provides functionality for registering staff members within RSHMS. It supports the creation of staff records for individuals who will access and use the system.

This is a controlled staff registration process rather than an open public account registration feature.

### 8.2 User Authentication

The authentication module verifies staff login credentials and manages access according to account status and the application's access-control rules.

### 8.3 Casualty Registration

The casualty registration module provides functionality for recording casualty information in the RSHMS database.

It supports the registration of casualty records associated with road collision information, maintaining the relationship between casualties and their corresponding collision records.
The authentication module verifies user credentials and manages access to the application according to the user's account status and access rules.

### 8.4 AI Road Safety Assistant

The AI Road Safety Assistant provides a conversational interface that allows authorized users to explore historical road safety information using natural language questions.

The assistant integrates a Groq-hosted language model with application-defined Python functions that retrieve information from dedicated Oracle database views.

Its current database retrieval capabilities include:

- **Total Collision Statistics:** Retrieves the overall number of recorded collisions.
- **Collision Severity Analysis:** Provides collision counts grouped by severity classifications, including fatal, serious, and slight collisions.
- **Geographical Hotspot Analysis:** Retrieves the 15 highest-ranked hotspot records based on total collisions, including geographical coordinates, area names, total casualties, and fatal/serious collision counts.
- **Collision Summary by Area and Severity:** Provides collision counts grouped by geographical area and collision severity.

The assistant uses retrieved database information to generate understandable responses to users' questions.

It operates in a read-only capacity and does not directly modify database records. Its scope is restricted to the available Great Britain 2025 road safety information.
### 8.4 Power BI Dashboard

The Power BI dashboard presents road safety information through interactive visualizations.

It enables users to explore collision statistics, severity distributions, geographical patterns, and other characteristics of the available road safety records.

### 8.5 Geographical Hotspot Visualization

RSHMS includes geographical visualization of collision locations to support the exploration of areas with recorded collision activity.

## 9. Application Screenshots

The following screenshots demonstrate the main application interfaces and system functionality.

### 9.1 Staff Login

![RSHMS Login](screenshots/01_login.png)

### 9.2 Staff Registration

![RSHMS Registration](screenshots/02_registration.png)

### 9.3 AI Assistant Interface

![RSHMS AI Assistant](screenshots/03_ai_assistant.png)

### 9.4 AI Assistant Response

![RSHMS AI Response](screenshots/04_ai_response.png)

### 9.5 Power BI Dashboard

![RSHMS Power BI Dashboard](screenshots/05_powerbi_dashboard.png)

### 9.6 Geographical Collision Hotspots

![RSHMS Collision Hotspots](screenshots/06_collision_hotspots.png)

### 9.7 Database Structure

![RSHMS Database Structure](screenshots/07_database_structure.png)

## 10. Project Directory Structure

The main project directory is organized into the following folders and files:

```text
Final_Project/
│
├── README.md
├── .gitignore
│
├── datasets/
│   └── Road safety datasets and supporting data files
│
├── sql/
│   └── SQL and PL/SQL scripts
│
├── screenshots/
│   ├── 01_login.png
│   ├── 02_registration.png
│   ├── 03_ai_assistant.png
│   ├── 04_ai_response.png
│   ├── 05_powerbi_dashboard.png
│   ├── 06_collision_hotspots.png
│   └── 07_database_structure.png
│
└── website/
    │
    ├── .env
    ├── pages/
    ├── src/
    │   ├── config.py
    │   └── database/
    │       └── oracle.py
    │
    └── venv/
```

**Directory descriptions:**

- `datasets/` – Contains the road safety datasets and supporting data files used in the project.
- `sql/` – Contains SQL scripts, database definitions, and PL/SQL implementation scripts.
- `screenshots/` – Contains screenshots demonstrating the application and database structure.
- `website/` – Contains the Streamlit application and its supporting Python modules.
- `README.md` – Provides an overview of the project, its technologies, architecture, and functionality.
- `.gitignore` – Defines files and directories that should be excluded from version control.

## 11. Security and Data Integrity

RSHMS incorporates database and application-level controls to support reliable data management.

These include:

- Primary key constraints for record identification.
- Foreign key constraints for maintaining relationships.
- Lookup tables for consistent classification values.
- User registration and authentication functionality.
- Account-status-based access control.
- Restricted database access for the AI assistant.
- Read-only database retrieval for AI operations.
- Environment-based configuration for sensitive credentials.

Sensitive configuration values, including database credentials and API keys, should not be committed to the project repository.

## 12. Conclusion

The Road Safety and Hotspot Management System demonstrates the application of database development, PL/SQL programming, data warehousing, web application development, artificial intelligence, and business intelligence to a real-world road safety information challenge.

Oracle Database provides the foundation for storing and managing the road safety records. PL/SQL supports database operations and application functionality, while Streamlit provides the user interface. The AI assistant makes database information accessible through natural language questions, and Power BI supports interactive analysis and visualization.

Together, these components provide an integrated system for exploring historical road safety information and supporting road safety analysis.

---

**Developed by:** Mutangana Joseph  
**Student ID:** 29061  
**Institution:** Adventist University of Central Africa (AUCA)  
**Course:** Database Development with PL/SQL
<br>[Video Demo](https://drive.google.com/drive/folders/13BXM7y0geRk-9wT23ozOLpVzNZzDkwiq?usp=sharing)