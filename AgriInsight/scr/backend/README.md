# AgriInsight Rwanda API (Python / FastAPI)

A web API over the AGRI Oracle schema. It connects as **AGRI_APP** and, for each request,
acts for the logged-in user (`AGRI_SEC_PKG.SET_ACTOR`). Oracle therefore checks that user's
role and writes their name into the audit trail. The API itself never touches tables directly.

## 1. Install

```bash
cd agri_api
python -m venv .venv
.venv\Scripts\activate            # Windows   (macOS/Linux: source .venv/bin/activate)
pip install -r requirements.txt
copy .env.example .env            # macOS/Linux: cp .env.example .env
```

Edit `.env`: set `DB_PASSWORD` (the AGRI_APP password), `DB_DSN` (e.g. `localhost:1521/XEPDB1`)
and `JWT_SECRET` (any long random string).

## 2. Give the admin account a real password (once)

The `admin` account created by the database install has a placeholder password.

```bash
python make_hash.py
```

Type a password. The script prints an `EXEC AGRI_SEC_PKG.SET_PASSWORD_HASH('admin', '...')` line:
run it in SQL Developer **connected as AGRI**.

## 3. Start the API

```bash
uvicorn app.main:app --reload
```

- `http://127.0.0.1:8000/health` should return `{"status":"ok","database":"reachable"}`.
- `http://127.0.0.1:8000/docs` is the interactive documentation. Click **Authorize**, log in, then try any endpoint.

## 4. Create a user and fetch data from Python

In a second terminal:

```bash
python client_example.py --admin-password "<admin password>"
```

The script logs in as admin and creates `analyst1` as a General User; if it already exists,
the password is reset. It then logs in as analyst1, prints Q1, Q3, Q6 and a records search,
and shows that the audit trail is refused (HTTP 403).

The same steps by hand with `requests`:

```python
import requests
api = "http://127.0.0.1:8000"
tok = requests.post(f"{api}/auth/token", data={"username": "analyst1", "password": "Analyst#2026"}).json()["access_token"]
h = {"Authorization": f"Bearer {tok}"}
print(requests.get(f"{api}/reports/top-districts", headers=h, params={"crop_id": 101, "season": "2024A"}).json())
```

## Endpoints

| Method and path | Who | Database call |
|---|---|---|
| `POST /auth/register` | anyone | `AGRI_SEC_PKG.REGISTER_USER` (always GENERAL_USER) |
| `POST /auth/token` | anyone | `GET_LOGIN_INFO` + bcrypt check + `RECORD_LOGIN`, returns a token |
| `GET /me`, `PUT /me/password` | logged in | current user and role / `SET_PASSWORD_HASH` |
| `POST /admin/users`, `PUT /admin/users/{u}/role`, `/active`, `/password` | Administrator | `CREATE_USER`, `CHANGE_ROLE`, `SET_ACTIVE`, `SET_PASSWORD_HASH` |
| `GET /ref/crops`, `/ref/districts`, `/ref/seasons` | logged in | reference tables |
| `GET /reports/top-districts` … `/reports/yield-context` | logged in | questions 1–7 (`AGRI_REPORT_PKG`) |
| `GET /audit/{table}/{id}` | Data Officer (own changes), Administrator (all) | question 8 |
| `GET /production` | logged in | `SEARCH_PRODUCTION` |
| `POST /farmers` | Data Officer | `AGRI_DATA_PKG.REGISTER_FARMER` |
| `GET /predictions/mine` | logged in | `AGRI_ML_PKG.MY_PREDICTIONS` |

Database errors become HTTP codes: ORA-20101 (no permission) → 403, ORA-20100 (unknown or
inactive user) → 401, duplicates → 409, missing records → 404, other business rules → 400.
Every error response includes the Oracle error number.

## Tests

```bash
python -m pytest -q
```

These run the whole API against an in-memory stand-in for Oracle, so they work without a
database. They cover registration, login, tokens, role refusals, admin user management and
error mapping.

## Adding an endpoint

1. Add or choose a package procedure or function in the AGRI schema (role check inside it).
2. Grant it to AGRI_APP if it is in a new package (`09_grants_app.sql`).
3. Add a route in `app/main.py` that calls `database.report(...)` for ref cursors,
   `database.proc(...)` for procedures, or `database.proc_with_out(...)` for procedures
   with OUT parameters, always passing `user.username`.
