# Smart Transit Kigali
## Public Bus Route Delay and Passenger Optimization System

**Student:** MUTWARE Shammah
**Student ID:** 20253SEN015
**Programme:** Software Engineering
**Institution:** Adventist University of Central Africa (AUCA)
**Date:** December 2026

## 1. Project Overview

Smart Transit Kigali is a database-driven web application developed to organize and analyze public bus transport information in Kigali. The system brings together route, stop, scheduled trip, passenger observation, delay and alert information to support transport monitoring and decision-making.

## 2. Problem Statement

Public transport users and transport stakeholders may experience difficulties accessing organized information about bus routes, stops, schedules, delays and passenger demand. This project demonstrates how a centralized database and web application can help organize this information and identify selected operational conditions.

## 3. Technologies Used

- Python
- Flask
- Oracle Database 21c XE
- HTML, CSS and JavaScript
- Chart.js
- Leaflet and OpenStreetMap
- Python Oracle Database Driver

## 4. Main Features

- Dashboard displaying transport statistics and charts.
- Interactive map showing bus stop locations.
- Route and stop information.
- Trip delay observations.
- Passenger counts and bus capacity information.
- Alerts for detected delays and overcrowding.
- Rule-based Transit Assistant chatbot.
- User registration and login.

## 5. Data Sources and Preparation

The project uses two GTFS datasets:

- `Kigali_GTFS`
- `Dataset_B` (original source archive: `mdb-1962-202406071506`)

The datasets provide scheduled public transport information, including agencies, routes, stops, service calendars, trips and stop times.

The project organizes the imported information into staging and final database tables. GTFS schedules represent planned services; they do not independently provide actual bus arrival times or live passenger counts.

Operational delay and passenger observations are stored separately. Demonstration records that are simulated are identified as simulated and should not be interpreted as live transport measurements.

## 6. Database Design and Verified Results

The application uses Oracle Database 21c XE. Its final schema contains 14 application tables and 16 enabled foreign-key relationships.

### Verified table row counts

| Table | Rows |
|---|---:|
| DATASET_SOURCE | 2 |
| AGENCY | 6 |
| ROUTES | 105 |
| STOPS | 3,719 |
| SERVICE_CALENDAR | 4 |
| TRIPS | 319 |
| STOP_TIMES | 3,765 |
| ACTUAL_TRIP_TIMES | 1 |
| BUS_CAPACITY | 1 |
| PASSENGER_COUNTS | 1 |
| TRANSIT_ALERTS | 2 |
| TRANSIT_ALERT_AUDIT | 1 |
| CHATBOT_LOGS | 20 |
| APP_USERS | 1 |
| **Total** | **7,947** |

The seven core GTFS tables contain 7,920 records. The remaining operational and application tables contain 27 records.

All 16 foreign-key relationships were checked in Oracle and confirmed as enabled. The database includes relationships connecting dataset sources, agencies, routes, stops, trips, service calendars, stop times, passenger observations, delay observations, bus capacity and alerts.

## 7. Key Project Findings

1. **Dataset consolidation:** The two transport datasets were organized into the database, resulting in 105 routes, 3,719 stops, 319 trips and 3,765 stop-time records.

2. **Delay monitoring:** A simulated delay observation exceeding the configured five-minute threshold generated a medium-level alert. Re-running the monitoring procedure did not create a duplicate alert for the same condition.

3. **Passenger capacity monitoring:** A simulated onboard passenger count of 45 against a capacity of 40 exceeded capacity by five passengers and generated an overcrowding alert. Re-running the check did not create a duplicate alert.

## 8. Analysis and Prediction

The project demonstrates rule-based monitoring of recorded delay and passenger observations.

The available data does not provide a sufficiently large historical series of actual arrival times and passenger counts to support a reliable statistical forecasting model. Therefore, the system uses threshold-based monitoring rather than claiming to predict live bus arrivals or future passenger demand.

## 9. Project Limitations

- This application is an academic prototype.
- GTFS information represents scheduled transport services, not live bus tracking.
- The map displays bus stop locations, not live bus positions or verified live route movements.
- Some operational delay and passenger observations are simulated.
- The Transit Assistant uses predefined rules and database queries; it is not a generative AI chatbot.
- Reliable forecasting would require more historical operational observations.

## 10. Project Structure

```text
SmartTransit_Website/
│
├── app.py
├── create_user.py
├── README.md
├── requirements.txt
├── SmartTransit_Analysis.ipynb
│
├── SmartTransit_SQL/
│   ├── 01_create_tables.sql
│   ├── 02_create_views.sql
│   ├── 03_insert_project_data.sql
│   ├── 04_create_indexes.sql
│   ├── 05_procedures_and_triggers.sql
│   ├── 06_constraints.sql
│   └── SMART_TRANSIT_KIGALI_FULL_ORIGINAL_EXPORT_BACKUP.sql
│
├── docs/
│   └── 20253SEN015_MUTWARE_Shammah_Smart_Transit_Kigali_Final_Report.pdf
│
├── static/
│   └── style.css
│
├── templates/
│   ├── alerts.html
│   ├── base.html
│   ├── chatbot.html
│   ├── dashboard.html
│   ├── delays.html
│   ├── index.html
│   ├── login.html
│   ├── passengers.html
│   ├── register.html
│   ├── routes.html
│   └── stops.html
│
└── screenshots/
```

## 11. Installation and Setup

1. Install Python 3 and Oracle Database 21c XE.
2. Open the project folder in VS Code.
3. Create a virtual environment:

```bash
python -m venv .venv
```

4. Activate the virtual environment and install dependencies:

```bash
pip install -r requirements.txt
```

5. Configure the Oracle database connection and Flask secret key using the environment variables expected by the application. Keep private credentials in a local `.env` file.

6. Start the application:

```bash
python app.py
```

7. Open the local application address displayed by Flask in your browser. The default development address is usually `http://127.0.0.1:5000`.

## 12. Screenshots
1. dashboard.png
![alt text](image.png)
![alt text](image-1.png)
2. routes-stops.png
![alt text](image-2.png)
![alt text](image-3.png)
3. alerts.png
![alt text](image-4.png)
4. chatbot.png
![alt text](image-5.png)

## 13. Final Project Report

The detailed report, including the database design and Oracle-generated Entity Relationship Diagram, is available here:

[Smart Transit Kigali — Final Project Report (PDF)](docs/20253SEN015_MUTWARE_Shammah_Smart_Transit_Kigali_Final_Report.pdf)

## 14. Conclusion

Smart Transit Kigali demonstrates how relational database design, SQL procedures, data organization and web development can be combined to support public transport information management. The prototype provides a foundation for monitoring scheduled transport information, recording operational observations and identifying selected delay and passenger capacity conditions.