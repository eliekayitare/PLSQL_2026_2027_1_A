# AgriInsight Rwanda: API and website

This folder holds the whole application layer:

- `app/` is the Python API (FastAPI). It logs in to Oracle as **AGRI_APP** and, for each request,
  acts for the logged-in user, so Oracle checks that user's role and audits their changes.
- `frontend/` is the website (plain HTML, CSS and JavaScript). The API serves it, so there is
  only one server to start.
- `app/chatbot.py` is ChartBot, which answers questions with charts, using Ollama when it is available.
- `notebooks/` trains the yield model (6 notebooks). `app/predictor.py` loads the model they save and
  serves predictions on the Yield Prediction page.

```
browser  --->  uvicorn (app/main.py)  --->  Oracle (AGRI_APP runs AGRI's packages)
                 |  serves frontend/ at /ui/
                 '--> Ollama (optional, for ChartBot)
```

## 1. Install (once)

```bash
cd backend
python -m venv .venv
.venv\Scripts\activate             # macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt
copy .env.example .env             # macOS/Linux: cp .env.example .env
```

Open `.env` and set `DB_PASSWORD` (the AGRI_APP password, in double quotes) and `JWT_SECRET`.

## 2. Add the dashboard package to the database (once)

The website needs one more package, `AGRI_DASH_PKG`. In SQL Developer, **connected as AGRI**,
open `database/11_dashboard_pkg.sql` (in this zip, next to the backend folder) and run it with F5. The last query
should show `AGRI_DASH_PKG` as `VALID` twice (package and body). A fresh `install.sql` now
includes it.

## 3. Give the admin account a real password (once)

```bash
python make_hash.py
```

Run the printed `EXEC AGRI_SEC_PKG.SET_PASSWORD_HASH('admin', '...')` line in SQL Developer as AGRI.

## 4. Start

```bash
python -m uvicorn app.main:app --reload
```

Open **http://127.0.0.1:8000** in your browser. You get the login page; log in as `admin`,
or create a new account with "Create an account" (new accounts are General Users and can log in at once).

- `http://127.0.0.1:8000/health` checks the database connection.
- `http://127.0.0.1:8000/docs` lists every API endpoint.

**Just want to see the website without Oracle?** Set `AGRI_DEMO=1` in `.env` and restart.
The numbers are made up and every page shows a "Demo data" badge. Demo logins:
`admin` / `Admin#2026`, `officer` / `Officer#2026`, `viewer` / `Viewer#2026`.

## 5. ChartBot and Ollama

ChartBot always works. With Ollama it understands free questions; without it, it uses keyword rules
(the panel header then says "Quick mode").

**Ollama on your computer:** install Ollama, run `ollama pull llama3.2`, keep the default
`OLLAMA_HOST=http://localhost:11434` and leave `OLLAMA_API_KEY` empty.

**Ollama cloud with an API key:** create a key at https://ollama.com/settings/keys, then in `.env`:

```
OLLAMA_HOST=https://ollama.com
OLLAMA_API_KEY=your_key
OLLAMA_MODEL=gpt-oss:20b
```

Restart uvicorn. Settings > ChartBot in the website tells you whether Ollama is reachable.

How it stays safe: the model only picks one of eight fixed reports and fills in crop, district
or season. It never writes SQL, and the report still runs as the logged-in user, so roles apply.
It then sees only the aggregated numbers to write its short answer. The API key stays in `.env`
on the server and never reaches the browser.

## 6. What each role sees

| Page | General User | Data Officer | Administrator |
|---|---|---|---|
| Dashboard, Crop Analytics, District Overview, Data Explorer, Insights, ChartBot | yes | yes | yes |
| Yield Prediction (estimate, save, see your own history) | yes | yes | yes |
| Data Management: yield model versions (activate a version) | no | no | yes |
| Reports Q1 to Q7 | yes | yes | yes |
| Report Q8 (audit trail) | no | own changes | everything |
| Data Management: data quality, loads, register farmers | no | yes | yes |
| Data Management: user accounts (create, role, activate, reset password) | no | no | yes |

## 7. Tests

```bash
python -m pytest -q
```

No database or Ollama is needed: the tests use the demo database, a stand-in for Ollama and a small
model trained on the spot for the prediction endpoints.

## Files

| Path | What it is |
|---|---|
| `app/main.py` | All API endpoints, and serving the website |
| `app/chatbot.py` | ChartBot: plan with Ollama or rules, run the report, build the chart |
| `app/predictor.py` | Loads the active model file from `notebooks/models/` and makes predictions |
| `notebooks/` | The 6 notebooks that train, test and register the yield model, and `agri_ml.py` shared with the API |
| `app/demo_db.py` | Made-up data for demo mode |
| `app/db.py`, `app/security.py`, `app/config.py` | Oracle pool, passwords and tokens, settings |
| `frontend/login.html`, `register.html` | Login and account creation |
| `frontend/index.html` | The app: sidebar, top bar, ChartBot panel |
| `frontend/js/pages.js` | The eight pages |
| `frontend/js/api.js` | Calls the API and keeps the login token |
| `frontend/js/rwanda-districts.js` | District outlines for the map (geoBoundaries, CC BY 4.0) |
| `frontend/vendor/` | Boxicons font and Chart.js, stored locally so the site works offline |

**Opening the pages from VS Code Live Server instead?** That works too: the pages notice port 5500
and call the API at `http://127.0.0.1:8000`. Keep uvicorn running.

**Icons:** the site uses the free Boxicons set (Basic, regular weight). The "rounded" style and the
thin weight on boxicons.com are part of Boxicons Pro, which is paid. With a Pro licence, replace the
files in `frontend/vendor/boxicons/` with the Pro rounded thin font and change the class prefix
from `bx` to the Pro one (`bxr`); the icon names stay the same.
