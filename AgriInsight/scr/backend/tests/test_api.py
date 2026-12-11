"""API tests with an in-memory stand-in for Oracle (no database needed).

The fake mimics what the AGRI packages do: role levels, the ORA-201xx error
numbers and ref-cursor results. Run:  python -m pytest -q   (or python tests/test_api.py)
"""
import sys
from datetime import datetime
from decimal import Decimal
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from fastapi.testclient import TestClient  # noqa: E402

from app.db import AppDbError, Database, _clean, rows  # noqa: E402
from app.main import app, get_db  # noqa: E402
from app.security import hash_password, verify_password  # noqa: E402

LEVEL = {"GENERAL_USER": 1, "DATA_OFFICER": 2, "ADMINISTRATOR": 3}
NEED = {  # minimum role per package call, as in the PL/SQL
    "AGRI_REPORT_PKG.AUDIT_TRAIL": "DATA_OFFICER", "AGRI_SEC_PKG.CREATE_USER": "ADMINISTRATOR",
    "AGRI_SEC_PKG.CHANGE_ROLE": "ADMINISTRATOR", "AGRI_SEC_PKG.SET_ACTIVE": "ADMINISTRATOR",
    "AGRI_DATA_PKG.REGISTER_FARMER": "DATA_OFFICER",
}


class FakeDatabase(Database):
    def __init__(self):
        super().__init__()
        self.users = {"admin": dict(user_id=1, username="admin", full_name="System Administrator",
                                    password_hash=hash_password("Admin#2026"), role_code="ADMINISTRATOR",
                                    is_active="Y", failed_logins=0)}
        self.calls = []

    def _actor(self, username, name):
        self.calls.append((username, name))
        if username is None:
            return None
        u = self.users.get(username)
        if not u or u["is_active"] != "Y":
            raise AppDbError(20100, f"Unknown or inactive user: {username}")
        need = NEED.get(name, "GENERAL_USER")
        if LEVEL[u["role_code"]] < LEVEL[need]:
            raise AppDbError(20101, f"Access denied: {username} needs the role {need}")
        return u

    def report(self, username, function, args):
        self._actor(username, function)
        if function == "AGRI_SEC_PKG.GET_LOGIN_INFO":
            u = self.users.get(args[0].lower())
            return [dict(u)] if u else []
        if function == "AGRI_REPORT_PKG.TOP_DISTRICTS_BY_YIELD":
            return [{"yield_rank": 1, "district_name": "Nyagatare", "area_weighted_yield_kg_ha": 2150.4}]
        return [{"function": function, "args": args}]

    def query(self, username, sql, params=None):
        u = self._actor(username, "SQL")
        if "CURRENT_ACTOR" in sql:
            return [{"username": u["username"], "role": u["role_code"]}]
        if "FROM dual" in sql:
            return [{"ok": 1}]
        return [{"crop_id": 101, "crop_name": "Maize"}]

    def proc_with_out(self, username, procedure, args, out_types):
        self._actor(username, procedure)
        if procedure in ("AGRI_SEC_PKG.REGISTER_USER", "AGRI_SEC_PKG.CREATE_USER"):
            name = args[0].lower()
            if name in self.users:
                raise AppDbError(20103, "Username or e-mail is already registered")
            role = args[4] if procedure.endswith("CREATE_USER") else "GENERAL_USER"
            if role not in LEVEL:
                raise AppDbError(20102, f"Unknown role: {role}")
            uid = len(self.users) + 1
            self.users[name] = dict(user_id=uid, username=name, full_name=args[1], password_hash=args[3],
                                    role_code=role, is_active="Y", failed_logins=0)
            return [uid]
        if procedure == "AGRI_DATA_PKG.REGISTER_FARMER":
            return [5001, "FRM-A000001"]
        raise AssertionError(procedure)

    def proc(self, username, procedure, args):
        self._actor(username, procedure)
        if procedure == "AGRI_SEC_PKG.CHANGE_ROLE":
            self.users[args[0]]["role_code"] = args[1]
        elif procedure == "AGRI_SEC_PKG.SET_ACTIVE":
            self.users[args[0]]["is_active"] = args[1]
        elif procedure == "AGRI_SEC_PKG.SET_PASSWORD_HASH":
            self.users[args[0]]["password_hash"] = args[1]


fake = FakeDatabase()
app.dependency_overrides[get_db] = lambda: fake
client = TestClient(app)          # lifespan (real pool) is not started without "with"


def login(username, password):
    r = client.post("/auth/token", data={"username": username, "password": password})
    return r


def auth(token):
    return {"Authorization": f"Bearer {token}"}


def test_password_hashing():
    h = hash_password("secret123")
    assert verify_password("secret123", h) and not verify_password("wrong", h)
    assert not verify_password("x", "!PLACEHOLDER-SET-BY-BACKEND!")


def test_health():
    assert client.get("/health").json()["status"] == "ok"


def test_register_login_and_me():
    r = client.post("/auth/register", json={"username": "Analyst1", "full_name": "Test Analyst",
                                            "email": "a@example.com", "password": "Analyst#2026"})
    assert r.status_code == 201 and r.json()["role"] == "GENERAL_USER"
    assert fake.users["analyst1"]["password_hash"].startswith("$2")          # stored as bcrypt hash
    assert client.post("/auth/register", json={"username": "analyst1", "full_name": "X Y",
                                               "password": "Analyst#2026"}).status_code == 409
    assert login("analyst1", "wrong-password").status_code == 401
    tok = login("analyst1", "Analyst#2026").json()["access_token"]
    me = client.get("/me", headers=auth(tok)).json()
    assert me == {"username": "analyst1", "role": "GENERAL_USER"}


def test_reports_and_role_checks():
    tok = login("analyst1", "Analyst#2026").json()["access_token"]
    r = client.get("/reports/top-districts", params={"crop_id": 101, "season": "2024A"}, headers=auth(tok))
    assert r.status_code == 200 and r.json()[0]["district_name"] == "Nyagatare"
    assert ("analyst1", "AGRI_REPORT_PKG.TOP_DISTRICTS_BY_YIELD") in fake.calls   # acted as the user
    r = client.get("/audit/FARMER/1", headers=auth(tok))
    assert r.status_code == 403 and r.json()["oracle_error"] == 20101
    r = client.post("/farmers", json={"full_name": "Jean", "sex": "M", "district_id": 21}, headers=auth(tok))
    assert r.status_code == 403
    assert client.get("/reports/average-yield", params={"crop_id": 101}).status_code == 401   # no token
    assert client.get("/me", headers=auth("not-a-token")).status_code == 401


def test_admin_creates_and_promotes_user():
    admin = login("admin", "Admin#2026").json()["access_token"]
    r = client.post("/admin/users", headers=auth(admin),
                    json={"username": "officer1", "full_name": "Data Officer One", "password": "Officer#2026",
                          "role": "data_officer"})
    assert r.status_code == 201 and r.json()["role"] == "DATA_OFFICER"
    off = login("officer1", "Officer#2026").json()["access_token"]
    r = client.post("/farmers", json={"full_name": "Jean", "sex": "M", "district_id": 21}, headers=auth(off))
    assert r.status_code == 201 and r.json()["farmer_code"] == "FRM-A000001"
    assert client.get("/audit/FARMER/1", headers=auth(off)).status_code == 200
    # a general user cannot create users; the admin can deactivate one
    gen = login("analyst1", "Analyst#2026").json()["access_token"]
    assert client.post("/admin/users", headers=auth(gen), json={"username": "x1x", "full_name": "X Y",
                                                                "password": "Password#1"}).status_code == 403
    assert client.put("/admin/users/officer1/active", json={"active": False}, headers=auth(admin)).status_code == 204
    assert login("officer1", "Officer#2026").status_code == 401


def test_error_mapping_and_row_conversion():
    assert _clean("ORA-20211: Cultivated area must be greater than zero (rule 8)\nORA-06512: at line 1") \
        == "Cultivated area must be greater than zero (rule 8)"

    class Cur:
        description = [("YIELD_KG_HA",), ("PLOTS",), ("STARTED",)]
        def fetchall(self):
            return [(Decimal("2150.40"), Decimal("12"), datetime(2026, 12, 10, 9, 30))]
    assert rows(Cur()) == [{"yield_kg_ha": 2150.4, "plots": 12, "started": "2026-12-10T09:30:00"}]


if __name__ == "__main__":
    tests = [v for k, v in dict(globals()).items() if k.startswith("test_")]
    for t in tests:
        t()
        print("PASS", t.__name__)
    print(f"{len(tests)} tests passed")
