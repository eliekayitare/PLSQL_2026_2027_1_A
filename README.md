# Rain Watch: Rainfall and Flood Risk Monitor
**Student:** 28314 Ivan CYUBAHIRO
**Course:** INSY 8311 Database Development with PL/SQL

## Project Overview
Rain Watch is a database system built on Oracle 21c XE and PL/SQL. It uses real-world data from the Open-Meteo API (284,910 rows) to help district disaster officers monitor rainfall, record flood incidents, track wetland restoration, and receive automatic alerts.

## Technologies Used
- **Database:** Oracle Database 21c Express Edition
- **Backend Logic:** Oracle PL/SQL (Packages, Triggers, External Tables, BULK COLLECT/FORALL)
- **Data Ingestion & Analytics:** Python (`pandas`, `scikit-learn`, `matplotlib`)
- **AI Chatbot:** Python + Ollama (Llama 3.2)

## Repository Structure
- `/data`: Contains the raw CSV files fetched from the API.
- `01_tables_base.sql` to `12_views.sql`: SQL scripts to build the schema, load data, apply rules, and create triggers/views.
- `fetch_data.py`: Python script to fetch the raw data.
- `12_charts.py` & `13_predict.py`: Python analytics and Machine Learning models.
- `14_ai_chat.py`: The dynamic AI Chatbot.

## How to Run
1. Run the `.sql` scripts in Oracle SQL Developer in numerical order (01 to 12).
2. Run `python fetch_data.py` to generate the CSVs.
3. Execute the PL/SQL loader to load the data.
4. Run the Python scripts for charts, predictions, and AI.

*(Screenshots of the charts and PL/SQL output can be found in the report PDF).*