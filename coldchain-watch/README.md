# ColdChain Watch
Temperature-driven spoilage risk and produce traceability (INSY 8311, AUCA)
Student: IRAKOZE Nicole Promesse | ID 29185 | Group A
Branch: 29185_Irakoze_Nicole_Promesse_finalproject

## Folder map
- sql/00_setup ........ create schema user, connection check
- sql/01_schema ....... tables, keys, constraints
- sql/02_data_load .... staging tables + PL/SQL cleaning load
- sql/03_packages ..... business rules (PL/SQL packages)
- sql/04_triggers ..... automatic actions + audit
- sql/05_test_data .... batches built from real temperatures
- sql/06_views ........ analytics views (5 questions)
- sql/07_ai ........... read-only AI_READER user + v_ai_* views
- python/ ............. weather download, chatbot backend
- notebook/ ........... charts + findings
- app/ ................ Streamlit website (calls PL/SQL only)
- docs/ ............... ER diagram, notes

## Phases
0 Setup | 1 Design | 2 Data load | 3 Rules | 4 Triggers | 5 Test data | 6 Analytics | 7 Chatbot | 8 Web app | 9 Rehearsal + video
