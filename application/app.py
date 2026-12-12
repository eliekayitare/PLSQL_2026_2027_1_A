"""HumanCare Africa - Flask interface. The app NEVER enforces business rules itself: every action calls an Oracle
PL/SQL package that authenticates, checks role/scope and applies the 8 rules. Errors (ORA-200xx) are shown to the user.
    export HCA_DSN=localhost:1521/FREEPDB1 HCA_APP_PASSWORD=... HCA_ASK_PASSWORD=... FLASK_SECRET=...
    python app.py
"""
import os, re, csv, html, pathlib, datetime as dt, decimal
from functools import wraps
from flask import Flask, render_template, request, redirect, url_for, session, flash, send_from_directory, abort, jsonify
from markupsafe import Markup
import ask_engine as ask_system, dashboard as dash_data

app = Flask(__name__)
app.secret_key = os.environ.get("FLASK_SECRET", os.urandom(24).hex())
CHARTS = pathlib.Path(__file__).resolve().parents[1] / "analytics" / "charts"
FORECAST = pathlib.Path(__file__).resolve().parents[1] / "analytics" / "forecasting"
DSN = os.getenv("HCA_DSN", "localhost:1521/FREEPDB1")
_pools = {}

def pool(kind):
    import oracledb
    if kind not in _pools:
        user, pw = ("hca_app", os.environ.get("HCA_APP_PASSWORD", "")) if kind == "app" else ("hca_ask_ro", os.environ.get("HCA_ASK_PASSWORD", ""))
        def use_owner_schema(conn, tag):   # views and packages belong to HCA_OWNER
            conn.cursor().execute("ALTER SESSION SET CURRENT_SCHEMA = HCA_OWNER")
        _pools[kind] = oracledb.create_pool(user=user, password=pw, dsn=DSN, min=1, max=5, session_callback=use_owner_schema)
    return _pools[kind]

class Db:
    """Context manager: acquires a connection and re-establishes the authenticated DB session from the token."""
    def __init__(self, kind="app", token=None): self.kind, self.token = kind, token
    def __enter__(self):
        self.conn = pool(self.kind).acquire(); self.cur = self.conn.cursor()
        if self.token: self.cur.callproc("pkg_session.resume", [self.token])
        return self
    def __exit__(self, *exc):
        try: self.cur.callproc("pkg_session.reset"); self.conn.rollback() if exc[0] else None
        finally: pool(self.kind).release(self.conn)
    def query(self, sql, **b):
        self.cur.execute(sql, b); cols = [c[0].lower() for c in self.cur.description]; return cols, self.cur.fetchall()

def clean_error(exc):
    m = re.search(r"ORA-(\d{5}): (.*)", str(exc)); return (m.group(2).split("\nORA-")[0].strip() if m and m.group(1).startswith("200") else f"Database error: {str(exc)[:200]}")

def login_required(f):
    @wraps(f)
    def w(*a, **k):
        if "token" not in session: return redirect(url_for("login"))
        return f(*a, **k)
    return w

# role -> (label, view) read pages ; role -> action keys
READ = {
 "SYS_ADMIN": [("Users", "v_admin_users"), ("Audit history", "v_audit_history")],
 "ORG_OFFICER": [("Activities summary", "v_an_activities_summary")],
 "MEDICAL_OFFICER": [("Health needs", "v_med_health_needs"), ("Referrals", "v_med_referrals"), ("Health summary", "v_an_health_needs_summary")],
 "SOCIAL_WORKER": [("Social requests", "v_social_requests"), ("Distributions", "v_social_distributions")],
 "REGIONAL_COORD": [("Regional unmet needs", "v_an_unmet_by_region"), ("Alerts", "v_regional_alerts"), ("Requests summary", "v_an_requests_summary")],
 "DATA_ANALYST": [("Population by country", "v_an_population_by_country"), ("Requests summary", "v_an_requests_summary"),
                  ("Activities summary", "v_an_activities_summary"), ("Unmet by region", "v_an_unmet_by_region"), ("Location needs", "v_an_location_needs")],
}
ALL_VIEWS = {v for items in READ.values() for _, v in items}
# action key -> (title, procedure, [(field, label, type)], OUT params count)
ACTIONS = {
 "create_user": ("Create user", "pkg_session.create_user", [("username","Username","text"),("full_name","Full name","text"),("password","Password (min 8)","password"),("role_code","Role code","text"),("org_id","Org ID (optional)","int?"),("country_id","Country ID (optional)","int?")], 0),
 "set_status": ("Set user status", "pkg_session.set_user_status", [("username","Username","text"),("status","ACTIVE / INACTIVE / LOCKED","text")], 0),
 "approve_programme": ("Approve programme", "pkg_assist.approve_programme", [("programme_id","Programme ID","int")], 0),
 "add_programme": ("Register programme", "pkg_assist.add_programme", [("name","Programme name","text"),("start","Start date","date"),("end","End date (optional)","date?")], 1),
 "record_activity": ("Record activity", "pkg_assist.record_activity", [("programme_id","Programme ID","int"),("location_id","Location ID","int"),("category_id","Category ID","int"),("activity_date","Date","date"),("participants","Participants","int"),("description","Description","text?")], 1),
 "record_need": ("Record health need", "pkg_assist.record_health_need", [("beneficiary_id","Beneficiary ID","int"),("category_id","Health category ID","int"),("location_id","Location ID","int"),("severity","LOW/MEDIUM/HIGH/CRITICAL","text"),("note","Clinical note","text?")], 1),
 "open_referral": ("Open referral", "pkg_assist.open_referral", [("need_id","Need ID","int"),("from_facility","From facility ID (optional)","int?"),("to_facility","To facility ID","int")], 1),
 "close_referral": ("Close referral", "pkg_assist.close_referral", [("referral_id","Referral ID","int"),("outcome","Outcome (TREATED/ADMITTED/TRANSFERRED/DECLINED/DECEASED/LOST_FOLLOWUP)","text?"),("closing_date","Closing date","date?")], 0),
 "record_request": ("Record social request", "pkg_assist.record_request", [("beneficiary_id","Beneficiary ID","int"),("category_id","Social category ID","int"),("programme_id","Programme ID","int"),("location_id","Location ID","int"),("urgency","LOW/NORMAL/HIGH/URGENT","text")], 1),
 "record_distribution": ("Record distribution", "pkg_assist.record_distribution", [("request_id","Request ID","int"),("quantity","Quantity","num"),("unit_code","Unit (KG, LITRE, PIECE, KIT, DOSE, SESSION, PLACE)","text"),("is_exception","Exception? (Y/N)","text"),("reason","Exception reason","text?")], 1),
}
ROLE_ACTIONS = {"SYS_ADMIN": ["create_user","set_status","approve_programme"], "ORG_OFFICER": ["add_programme","record_activity"],
  "MEDICAL_OFFICER": ["record_need","open_referral","close_referral","record_activity"], "SOCIAL_WORKER": ["record_request","record_distribution","record_activity"],
  "REGIONAL_COORD": [], "DATA_ANALYST": []}
# Intentionally NOT hidden by the UI alone: forms are shown per role for convenience, but the DB rejects wrong-role calls (test T-04).
def conv(v, t):
    v = (v or "").strip()
    if t.endswith("?") and v == "": return None
    base = t.rstrip("?")
    if base == "int": return int(v)
    if base == "num": return float(v)
    if base == "date": return dt.datetime.strptime(v, "%Y-%m-%d")
    return v

@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        try:
            with Db("app") as d:
                tok, role, name = d.cur.var(str), d.cur.var(str), d.cur.var(str)
                d.cur.callproc("pkg_session.login", [request.form["username"], request.form["password"], tok, role, name])
                session.update(token=tok.getvalue(), role=role.getvalue(), name=name.getvalue())
            return redirect(url_for("dashboard"))
        except Exception as e:
            return render_template("login.html", error=clean_error(e), username=request.form.get("username", "")), 403   # Access-denied behaviour
    if "token" in session: return redirect(url_for("dashboard"))
    return render_template("login.html", error=None, username="")

@app.route("/logout")
def logout():
    if "token" in session:
        try:
            with Db("app") as d: d.cur.callproc("pkg_session.logout", [session["token"]])
        except Exception: pass
    session.clear(); return redirect(url_for("login"))

@app.route("/")
@login_required
def dashboard():
    r = session["role"]; kpis, charts, extra = [], [], []
    lakes = []
    try:
        with Db("app", session["token"]) as d:
            kpis, charts, extra = dash_data.build(r, d)
            if r in ("DATA_ANALYST", "REGIONAL_COORD"): lakes = dash_data.lakes(d)
    except Exception as e: flash(clean_error(e))
    return render_template("dashboard.html", reads=READ[r], actions=[(k, ACTIONS[k][0]) for k in ROLE_ACTIONS[r]],
                           lakes=lakes, kpis=kpis, charts=charts, extra=extra, files=r in ("DATA_ANALYST", "REGIONAL_COORD"))

@app.route("/view/<view>")
@login_required
def show_view(view):
    if view not in {v for _, v in READ[session["role"]]}: abort(403)
    try:
        with Db("app", session["token"]) as d: cols, rows = d.query(f"SELECT * FROM {view} FETCH FIRST 500 ROWS ONLY")
        return render_template("table.html", title=view, cols=cols, rows=rows)
    except Exception as e:
        return render_template("table.html", title=view, cols=[], rows=[], error=clean_error(e)), 403

@app.route("/act/<key>", methods=["GET", "POST"])
@login_required
def act(key):
    if key not in ACTIONS or key not in ROLE_ACTIONS[session["role"]]: abort(403)
    title, proc, fields, n_out = ACTIONS[key]; msg = err = None
    if request.method == "POST":
        try:
            args = [conv(request.form.get(f), t) for f, _, t in fields]
            with Db("app", session["token"]) as d:
                outs = [d.cur.var(int) for _ in range(n_out)]
                d.cur.callproc(proc, args + outs); d.conn.commit()
                msg = "Saved." + (f" New ID: {int(outs[0].getvalue())}" if outs and outs[0].getvalue() is not None else "")
        except ValueError as e: err = f"Invalid input: {e}"
        except Exception as e: err = clean_error(e)
    return render_template("form.html", title=title, fields=fields, msg=msg, error=err, form=request.form)

@app.route("/ask", methods=["GET", "POST"])
@login_required
def ask():
    res = None
    if request.method == "POST":
        try:
            with Db("ask", session["token"]) as d:
                res = ask_system.answer(d.conn, request.form["question"])
        except PermissionError as e: res = {"answer": f"Blocked by the read-only guard: {e}"}
        except Exception as e: res = {"answer": clean_error(e)}
    return render_template("ask.html", res=res, q=request.form.get("question", ""), suggestions=ask_system.SUGGESTIONS)

def _plain(v):
    """Oracle values -> JSON-safe values (numbers stay numbers)."""
    if v is None or isinstance(v, (bool, int, float, str)): return v
    if isinstance(v, decimal.Decimal): return float(v)
    if isinstance(v, (dt.date, dt.datetime)): return v.isoformat()
    return str(v)

@app.route("/api/ask", methods=["POST"])
@login_required
def api_ask():
    """Same read-only engine and same HCA_ASK_RO connection as /ask, returned as JSON for the chat screen."""
    q = ((request.get_json(silent=True) or {}).get("question") or request.form.get("question", "")).strip()
    if not q: return jsonify(answer="Please type a question.")
    try:
        with Db("ask", session["token"]) as d:
            res = ask_system.answer(d.conn, q)
    except PermissionError as e: res = {"answer": f"Blocked by the read-only guard: {e}"}
    except Exception as e: res = {"answer": clean_error(e)}
    out = {"answer": res.get("answer"), "sql": res.get("sql")}
    if res.get("table"):
        head, rows = res["table"]; out["table"] = {"cols": list(head), "rows": [[_plain(v) for v in r] for r in rows]}
    return jsonify(out)

def _read_csv(name):
    f = FORECAST / name
    if not f.exists(): return []
    with open(f, newline="", encoding="utf-8") as fh: return list(csv.DictReader(fh))

def _num(v):
    try: return float(v)
    except (TypeError, ValueError): return None

def _findings():
    """analytics/forecasting/findings.md -> [(title, [html paragraphs])] (file produced by analysis.py)."""
    f = FORECAST / "findings.md"
    if not f.exists(): return []
    out = []
    for block in f.read_text(encoding="utf-8").split("\n## ")[1:]:
        lines = block.strip().split("\n"); paras = []
        for para in "\n".join(lines[1:]).split("\n\n"):
            t = html.escape(" ".join(para.split()))
            if t: paras.append(Markup(re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)))
        out.append((lines[0].strip(), paras))
    return out

def forecast_data():
    fc = {}
    for r in _read_csv("forecasts.csv"):
        c = fc.setdefault(r["iso3"], {"country": r["country"], "last": _num(r["last_observed"]), "years": [], "ma": [], "lr": [], "hist": {}})
        c["years"].append(int(float(r["year"]))); c["ma"].append(_num(r["ma_estimate"])); c["lr"].append(_num(r["lr_estimate"]))
    for r in _read_csv("backtest_predictions.csv"):
        if r["iso3"] in fc and _num(r["actual"]) is not None: fc[r["iso3"]]["hist"][int(float(r["year"]))] = _num(r["actual"])
    methods = [{"method": r["method"], "mape": _num(r["mean_MAPE"]), "mae": _num(r["mean_MAE"]), "rmse": _num(r["mean_RMSE"]), "wape": _num(r["WAPE_pct"])}
               for r in _read_csv("method_comparison.csv")]
    rising = [{"iso3": r["iso3"], "country": r["country"], "year": int(float(r["year"])), "last": _num(r["last_observed"]),
               "lr": _num(r["lr_estimate"]), "pct": _num(r["lr_change_pct"])} for r in _read_csv("locations_where_demand_may_increase.csv")]
    return fc, methods, rising

@app.route("/charts")
@login_required
def charts():
    if session["role"] not in ("DATA_ANALYST", "REGIONAL_COORD"): abort(403)
    try: fc, methods, rising = forecast_data()
    except Exception: fc, methods, rising = {}, [], []
    try: findings = _findings()
    except Exception: findings = []
    return render_template("charts.html", files=sorted(p.name for p in CHARTS.glob("*.png")), fc=fc, methods=methods, rising=rising, findings=findings)

@app.route("/chart/<name>")
@login_required
def chart(name):
    if session["role"] not in ("DATA_ANALYST", "REGIONAL_COORD"): abort(403)
    return send_from_directory(CHARTS, name)

@app.errorhandler(403)
def forbidden(_):
    if "token" not in session: return render_template("login.html", error="Access denied for your role.", username=""), 403
    return render_template("error.html", code=403, title="Access denied", message="Your role does not allow this page. The database enforces the same rule."), 403

@app.errorhandler(404)
def not_found(_):
    if "token" not in session: return redirect(url_for("login"))
    return render_template("error.html", code=404, title="Page not found", message="This page does not exist."), 404

if __name__ == "__main__":
    app.run(debug=False, port=int(os.getenv("PORT", "5000")))
