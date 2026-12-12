# MindCheck Rwanda Architecture

## System overview

```text
VS Code / Browser
       |
       v
Flask web application
       |
       v
python-oracledb connection pool
       |
       v
Oracle Database Free - FREEPDB1
       |
       +-- MINDCHECK tables, views, procedures, functions, packages
       +-- External DASS staging table
       `-- MINDCHECK_RO read-only views
```

Jupyter uses the same Oracle database for analysis, model preparation, and optional AI questions.

## Application layers

### Dataset layer

The raw DASS-42 CSV is copied to `C:\mindcheck_data`. Oracle loads it through an external table named `stg_dass`. The cleaning procedure validates answers and timing, then inserts accepted respondents and rejects invalid records with reasons.

### Database layer

The MINDCHECK schema owns:

- Tables
- Reference data
- Views
- PL/SQL procedures
- PL/SQL packages
- Functions
- Triggers
- Staging objects
- Prediction data

No browser rule is allowed to replace or bypass these database rules.

### Flask layer

`web/app.py` exposes HTML and JSON routes. It creates a connection pool for MINDCHECK and calls Oracle procedures. It does not implement screening severity logic or staff role logic.

### Notebook layer

The notebooks use helpers in `notebooks/db.py`:

- Normal connection: MINDCHECK
- Optional read-only connection: MINDCHECK_RO
- DSN default: `localhost:1521/FREEPDB1`

`ask_system.ipynb` should use read-only views only.

## Citizen flow

```text
Browser
  -> POST /api/start
  -> register_citizen
  -> chatbot_pkg.start_screening
  -> POST /api/next
  -> chatbot_pkg.get_next_question
  -> POST /api/answer
  -> chatbot_pkg.submit_answer
  -> POST /api/finish
  -> chatbot_pkg.finish_screening
  -> chatbot_pkg.get_recommendations
  -> Browser results
```

## Staff flow

```text
Staff browser
  -> POST /api/staff/login
  -> staff_pkg.login
  -> Cases, alerts, or report
  -> staff_pkg procedures
  -> Oracle result sets
```

## Oracle objects

Main tables:

- ROLES
- USERS
- RESPONDENTS
- QUESTIONS
- SEVERITY_BANDS
- SCREENINGS
- ANSWERS
- RESULTS
- RECOMMENDATIONS
- CHAT_MESSAGES
- CASES
- ALERTS
- COUNSELLOR_NOTES
- AUDIT_LOG
- REJECTED_ROWS

Main PL/SQL packages:

- CHATBOT_PKG
- STAFF_PKG

Main procedures/functions:

- REGISTER_CITIZEN
- LOAD_DASS_DATASET
- PREDICT_DEP_SCORE

## Security boundaries

- Database passwords are session environment variables.
- The web application uses MINDCHECK for required writes.
- The AI notebook uses MINDCHECK_RO, a read-only account, for approved views.
- Flask catches Oracle errors and exposes selected user messages rather than raw database credentials or implementation details.
- Raw data is not committed by the project `.gitignore` rules.
