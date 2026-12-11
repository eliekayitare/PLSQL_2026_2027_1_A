#!/usr/bin/env python3
"""Use the AgriInsight API from Python: create a user and fetch data as that user.

    python client_example.py --admin-password <admin password>

Steps: log in as admin -> create (or reset) the user 'analyst1' -> log in as analyst1
-> fetch reports -> show that the audit trail is refused for a General User.
"""
import argparse
import getpass
import requests


def show(title, data, limit=10):
    print(f"\n=== {title} ===")
    if isinstance(data, dict):
        data = [data]
    if not data:
        print("(no rows)")
        return
    cols = list(data[0].keys())
    widths = [max(len(c), *(len(str(r.get(c, ""))) for r in data[:limit])) for c in cols]
    print("  ".join(c.ljust(w) for c, w in zip(cols, widths)))
    for r in data[:limit]:
        print("  ".join(str(r.get(c, "")).ljust(w) for c, w in zip(cols, widths)))
    if len(data) > limit:
        print(f"... {len(data) - limit} more rows")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base-url", default="http://127.0.0.1:8000")
    ap.add_argument("--admin-password")
    ap.add_argument("--user", default="analyst1")
    ap.add_argument("--user-password", default="Analyst#2026")
    ap.add_argument("--crop", type=int, default=101, help="crop id (101 = maize)")
    ap.add_argument("--season", default="2024A")
    a = ap.parse_args()
    api = a.base_url.rstrip("/")
    admin_pw = a.admin_password or getpass.getpass("admin password: ")

    def login(username, password):
        try:
            r = requests.post(f"{api}/auth/token", data={"username": username, "password": password}, timeout=30)
        except requests.exceptions.ConnectionError:
            raise SystemExit(
                f"\nCannot reach the API at {api}.\n"
                "Start the server first, in another terminal, from the backend folder:\n"
                "    python -m uvicorn app.main:app --reload\n"
                "and wait for 'Application startup complete', then run this script again.")
        if r.status_code != 200:
            raise SystemExit(f"Login failed for {username}: {r.status_code} {r.json().get('detail')}")
        return {"Authorization": f"Bearer {r.json()['access_token']}"}

    # 1. administrator creates the user (or resets the password if it already exists)
    admin = login("admin", admin_pw)
    r = requests.post(f"{api}/admin/users", headers=admin, json={
        "username": a.user, "full_name": "Test Analyst", "email": f"{a.user}@example.com",
        "password": a.user_password, "role": "GENERAL_USER"})
    if r.status_code == 201:
        print(f"Created user {a.user} (id {r.json()['user_id']})")
    elif r.status_code == 409:
        requests.put(f"{api}/admin/users/{a.user}/password", headers=admin,
                     json={"password": a.user_password}).raise_for_status()
        requests.put(f"{api}/admin/users/{a.user}/active", headers=admin,
                     json={"active": True}).raise_for_status()
        print(f"User {a.user} already existed: password reset and account activated")
    else:
        raise SystemExit(f"Could not create user: {r.status_code} {r.text}")

    # 2. log in as the new user and fetch data
    user = login(a.user, a.user_password)
    show("Logged in as", requests.get(f"{api}/me", headers=user).json())
    show(f"Q1 top districts by yield (crop {a.crop}, {a.season})",
         requests.get(f"{api}/reports/top-districts", headers=user,
                      params={"crop_id": a.crop, "season": a.season}).json())
    show(f"Q3 average yield (crop {a.crop})",
         requests.get(f"{api}/reports/average-yield", headers=user, params={"crop_id": a.crop}).json())
    show("Q6 production by season (all crops)",
         requests.get(f"{api}/reports/trend", headers=user).json())
    show("Production records (district 21)",
         requests.get(f"{api}/production", headers=user,
                      params={"district_id": 21, "crop_id": a.crop, "season": a.season, "limit": 5}).json())

    # 3. role check: a General User may not read the audit trail
    r = requests.get(f"{api}/audit/FARMER/1", headers=user)
    print(f"\nAudit trail as {a.user}: HTTP {r.status_code} - {r.json().get('detail')}")


if __name__ == "__main__":
    main()
