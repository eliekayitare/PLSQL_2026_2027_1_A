# MindCheck Rwanda - web interface (Flask)

The page only displays what PL/SQL (`chatbot_pkg`) returns. No rules live here.

## Run
1. In SQL Developer run `01` to `05` (tables, seed, package, test, `register_citizen`).
2. `pip install -r requirements.txt`
3. Set the connection (Windows PowerShell shown):
   ```
   $env:DB_USER="mindcheck"; $env:DB_PASSWORD="your_password"; $env:DB_DSN="localhost:1521/FREEPDB1"
   ```
4. `python app.py` then open http://127.0.0.1:5000

## Flow
page -> `/api/start` -> `register_citizen` + `start_screening`
page -> `/api/next` -> `get_next_question` (repeat) -> `/api/answer` -> `submit_answer`
page -> `/api/finish` -> `finish_screening` + `get_recommendations`

Errors raised in PL/SQL (ORA-200xx) are shown to the user as clear messages.
