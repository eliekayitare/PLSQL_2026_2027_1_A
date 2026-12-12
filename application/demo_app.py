"""DEMO MODE - runs the real HumanCare Africa web interface WITHOUT Oracle.
All data are FICTIONAL (invented countries, numbers and people) and live in memory. The business rules shown here are a small
imitation of the PL/SQL ones so you can see the screens; the real enforcement is in the Oracle packages/triggers.
    python demo_app.py      ->  http://localhost:5000    (password for every demo user: ChangeMe#2026)
"""
import itertools, re
import app as A

PW = "ChangeMe#2026"
USERS = {"admin1": ("SYS_ADMIN", "Demo System Administrator", "ACTIVE"), "org1": ("ORG_OFFICER", "Demo Organisation Officer", "ACTIVE"),
         "medic1": ("MEDICAL_OFFICER", "Demo Medical Officer", "ACTIVE"), "social1": ("SOCIAL_WORKER", "Demo Social Worker", "ACTIVE"),
         "coord1": ("REGIONAL_COORD", "Demo Regional Coordinator", "ACTIVE"), "analyst1": ("DATA_ANALYST", "Demo Data Analyst", "ACTIVE"),
         "inactive1": ("SOCIAL_WORKER", "Demo Inactive Account", "INACTIVE")}
SESSIONS, IDS = {}, itertools.count(1001)
STATE = {"requests": [(1, "B0000011", "Shelter assistance", "Demo Programme 1", "Site A - Demoland East", "2026-11-02", "HIGH", "PENDING"),
                      (2, "B0000012", "Food assistance", "Demo Programme 1", "Site B - Demoland East", "2026-11-05", "NORMAL", "ADDRESSED")],
         "distributed": {2}, "audit": [(1, "ASSISTANCE_REQUESTS", "INSERT", "1", "social1", "2026-11-02 09:12:01", "status=PENDING"),
                                       (2, "ASSISTANCE_DISTRIBUTIONS", "INSERT", "7", "social1", "2026-11-05 10:40:22", "qty=5|exception=N")]}
def views():
    return {
 "v_admin_users": (["username", "full_name", "role_code", "status"], [(u, v[1], v[0], v[2]) for u, v in USERS.items()]),
 "v_audit_history": (["audit_id", "table_name", "operation", "record_key", "app_user", "event_date", "new_values"], STATE["audit"]),
 "v_social_requests": (["request_id", "beneficiary_code", "category_name", "programme_name", "location_name", "request_date", "urgency", "status"], STATE["requests"]),
 "v_social_distributions": (["distribution_id", "request_id", "beneficiary_code", "category_name", "quantity", "unit_code"], [(7, 2, "B0000012", "Food assistance", 5, "KG")]),
 "v_med_health_needs": (["need_id", "beneficiary_code", "category_name", "severity", "status", "clinical_note"], [(1, "B0000021", "Vaccination", "HIGH", "OPEN", "DEMO note"), (2, "B0000022", "Nutrition monitoring", "MEDIUM", "REFERRED", "DEMO note")]),
 "v_med_referrals": (["referral_id", "beneficiary_code", "to_facility", "status", "outcome", "closing_date"], [(1, "B0000022", "Clinic Site A", "OPEN", None, None)]),
 "v_an_health_needs_summary": (["country_iso3", "region_name", "location_name", "category_name", "severity", "need_count"], [("DMO", "Demoland East", "Site A", "Vaccination", "HIGH", 12), ("DMO", "Demoland East", "Site B", "Nutrition monitoring", "MEDIUM", 7)]),
 "v_an_unmet_by_region": (["country_iso3", "region_name", "total_requests", "unmet_requests", "unmet_pct"], [("DMO", "Demoland East", 120, 61, 50.8), ("DMO", "Demoland West", 90, 22, 24.4)]),
 "v_regional_alerts": (["region_name", "alert_type", "message", "actual_value", "is_read"], [("Demoland East", "UNMET_REQUESTS", "Unmet requests (61) exceed threshold (50)", 61, "N")]),
 "v_an_requests_summary": (["category_name", "region_name", "period_code", "status", "request_count"], [("Food assistance", "Demoland East", "2026-10", "ADDRESSED", 30), ("Food assistance", "Demoland East", "2026-10", "PENDING", 18), ("Shelter assistance", "Demoland West", "2026-10", "PENDING", 9)]),
 "v_an_activities_summary": (["org_name", "category_name", "region_name", "period_code", "activity_count", "participants"], [("Demo Relief Network", "Vaccination", "Demoland East", "2026-10", 4, 320)]),
 "v_an_population_by_country": (["data_year", "asylum_country", "total_displaced"], [(2025, "Demoland", 410000), (2025, "Exampleia", 225000), (2025, "Sampleland", 98000)]),
 "v_an_location_needs": (["location_name", "country_iso3", "pillar", "recorded_needs"], [("Site A - Demoland East", "DMO", "SOCIAL", 80), ("Site A - Demoland East", "DMO", "HEALTH", 12)])}
NEEDS = {"pkg_assist.record_distribution": "SOCIAL_WORKER", "pkg_assist.record_request": "SOCIAL_WORKER", "pkg_assist.record_health_need": "MEDICAL_OFFICER",
         "pkg_assist.open_referral": "MEDICAL_OFFICER", "pkg_assist.close_referral": "MEDICAL_OFFICER", "pkg_assist.add_programme": "ORG_OFFICER",
         "pkg_assist.record_activity": None, "pkg_assist.approve_programme": "SYS_ADMIN", "pkg_session.create_user": "SYS_ADMIN", "pkg_session.set_user_status": "SYS_ADMIN"}

class Var:
    def __init__(self, *a): self.v = None
    def setvalue(self, i, v): self.v = v
    def getvalue(self): return self.v
class Cur:
    def __init__(self, token): self.token, self.description, self.rows = token, None, []
    def var(self, t): return Var()
    def callproc(self, name, args):
        if name == "pkg_session.login":
            u, p = args[0].strip().lower(), args[1]
            if u not in USERS or p != PW: raise Exception("ORA-20001: Authentication failed: invalid username or password.")
            if USERS[u][2] != "ACTIVE": raise Exception(f"ORA-20002: Account is {USERS[u][2]}. Contact the System Administrator.")
            tok = f"demo-{next(IDS)}"; SESSIONS[tok] = u; args[2].v, args[3].v, args[4].v = tok, USERS[u][0], USERS[u][1]
        elif name == "pkg_session.resume":
            if args[0] not in SESSIONS: raise Exception("ORA-20001: Session expired or invalid. Please log in again.")
        elif name == "pkg_session.logout": SESSIONS.pop(args[0], None)
        elif name == "pkg_session.reset": pass
        else: self.act(name, args)
    def act(self, name, a):
        role = USERS[SESSIONS[self.token]][0]; need = NEEDS.get(name)
        if need and role != need: raise Exception(f"ORA-20003: Permission denied: role {role} lacks permission for {name}.")
        if name == "pkg_assist.record_distribution":
            rid, qty, unit = a[0], a[1], a[2]
            if qty is None or qty <= 0: raise Exception(f"ORA-20006: Quantity must be a positive number (received {qty}).")
            if unit.upper() not in ("KG", "LITRE", "PIECE", "KIT", "DOSE", "SESSION", "PLACE"): raise Exception(f'ORA-20006: Unit "{unit}" is not a defined measurement unit.')
            if rid in STATE["distributed"] and a[3] != "Y": raise Exception("ORA-20005: Duplicate assistance blocked: same beneficiary, assistance type, programme and period. An authorised user may record an exception with a reason.")
            if a[3] == "Y" and len((a[4] or "").strip()) < 10: raise Exception("ORA-20005: A duplicate-assistance exception requires a documented reason (min. 10 characters).")
            STATE["distributed"].add(rid); STATE["requests"] = [r[:7] + ("ADDRESSED",) if r[0] == rid else r for r in STATE["requests"]]
            STATE["audit"].append((len(STATE["audit"]) + 1, "ASSISTANCE_DISTRIBUTIONS", "INSERT", str(next(IDS)), SESSIONS[self.token], "now", f"qty={qty}|exception={a[3]}"))
        if name == "pkg_assist.close_referral" and (a[1] is None or a[2] is None): raise Exception("ORA-20007: A referral cannot be closed without an outcome and a closing date.")
        if name == "pkg_assist.record_request":
            STATE["requests"].append((len(STATE["requests"]) + 1, f"B{a[0]:07d}", f"Category {a[1]}", f"Programme {a[2]}", f"Location {a[3]}", "today", a[4], "PENDING"))
        outs = [x for x in a if isinstance(x, Var)]
        for o in outs: o.v = next(IDS)
    def execute(self, sql, binds=None):
        binds = binds or {}; s = " ".join(sql.split())
        m = re.match(r"SELECT \* FROM (\w+)", s)
        if m:
            cols, rows = views()[m.group(1)]; self.description = [(c,) for c in cols]; self.rows = rows; return
        self.description = [("x",)]
        if "SELECT DISTINCT asylum_country" in s: self.rows = [("Demoland",), ("Exampleia",), ("Sampleland",)]
        elif ":c" in s or "UPPER(asylum_country)" in s: self.rows = [(2025, 410000), (2024, 380000), (2023, 340000)]
        elif "ORDER BY total_displaced DESC" in s: self.rows = [("Demoland", 410000, 2025), ("Exampleia", 225000, 2025), ("Sampleland", 98000, 2025)]
        elif "status = 'PENDING'" in s: self.rows = [(27,)]
        elif "unmet_pct" in s: self.rows = [("DMO", "Demoland East", 61, 50.8), ("DMO", "Demoland West", 22, 24.4)]
        elif "GROUP BY category_name" in s: self.rows = [("Food assistance", 62.5), ("Shelter assistance", 40.0)]
        elif "GROUP BY data_year" in s: self.rows = [(2025, 733000), (2024, 690000), (2023, 640000)]
        elif "activity_count" in s: self.rows = [("Demo Relief Network", 4)]
        elif "recorded_needs" in s: self.rows = [("Site A - Demoland East", "DMO", 92)]
        else: self.rows = []
    def fetchall(self): return self.rows
class Conn:
    def __init__(self, t): self.t = t
    def cursor(self): return Cur(self.t)
    def commit(self): pass
    def rollback(self): pass
class FakeDb:
    def __init__(self, kind="app", token=None): self.token = token
    def __enter__(self): self.conn = Conn(self.token); self.cur = Cur(self.token); \
        (self.cur.callproc("pkg_session.resume", [self.token]) if self.token else None); return self
    def __exit__(self, *e): return False
    def query(self, sql, **b): self.cur.execute(sql, b); return [c[0].lower() for c in self.cur.description], self.cur.fetchall()

A.Db = FakeDb
@A.app.after_request
def banner(r):
    if r.mimetype == "text/html":
        r.set_data(r.get_data(as_text=True).replace("<main>", '<main><p class="err" style="background:#fff3cd;border-color:#e0a800">DEMO MODE: fictional data, no Oracle. Rules shown are an imitation of the PL/SQL ones.</p>', 1))
    return r
if __name__ == "__main__":
    print("DEMO MODE on http://localhost:5000  | users: admin1 org1 medic1 social1 coord1 analyst1 inactive1 | password ChangeMe#2026")
    A.app.run(debug=False, port=5000)
