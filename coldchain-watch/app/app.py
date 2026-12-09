"""ColdChain Watch website.  Run from the coldchain-watch folder:
      python app/app.py        then open  http://127.0.0.1:5000
Every action calls a PL/SQL procedure with the logged-in user's id, so the
database (not this file) decides what is allowed."""
import os
import sys
from datetime import datetime
from functools import wraps
from flask import Flask, render_template, request, redirect, url_for, session, flash, jsonify
from dotenv import load_dotenv
from db import call_func, call_proc, query, RuleError

load_dotenv()
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "python"))
app = Flask(__name__)
app.secret_key = os.getenv("FLASK_SECRET", "dev-only-change-me")


# ------------------------------------------------------------------ helpers --
def login_required(view):
    @wraps(view)
    def wrapper(*args, **kwargs):
        if "user_id" not in session:
            return redirect(url_for("login"))
        return view(*args, **kwargs)
    return wrapper


def do(proc, *args, **kwargs):
    """Call a procedure and show its message (green) or the broken rule (red)."""
    try:
        lines = call_proc(proc, *args, **kwargs)
        flash(" ".join(lines) if lines else "Done.", "ok")
        return True
    except RuleError as e:
        flash(str(e), "error")
        return False


def number(field, label):
    """Read a number from the form. Returns None (and flashes) when it is not a number."""
    try:
        return float(request.form.get(field, "").replace(",", "."))
    except ValueError:
        flash(f"{label} must be a number.", "error")
        return None


def whole(field, label):
    try:
        return int(request.form.get(field, ""))
    except ValueError:
        flash(f"{label} must be a whole number.", "error")
        return None


def when(field):
    """datetime-local box -> Python datetime, or None when left empty."""
    text = request.form.get(field, "").strip()
    return datetime.strptime(text, "%Y-%m-%dT%H:%M") if text else None


# -------------------------------------------------------------------- login --
@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        username = request.form.get("username", "").strip()
        password = request.form.get("password", "")
        try:
            # the password check, inactive check and error texts all live in PL/SQL
            user_id = call_func("pkg_security.login", int, username, password)
            who = query("""SELECT u.username, u.full_name, r.role_name
                           FROM app_users u JOIN roles r ON r.role_id = u.role_id
                           WHERE u.user_id = :id""", {"id": user_id})[0]
            session.clear()
            session.update(user_id=user_id, username=who["username"],
                           full_name=who["full_name"], role=who["role_name"])
            return redirect(url_for("home"))
        except RuleError as e:
            flash(str(e), "error")
    return render_template("login.html")


@app.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("login"))


@app.route("/")
@login_required
def home():
    return redirect(url_for("batches"))


# ------------------------------------------------------------------ batches --
@app.route("/batches")
@login_required
def batches():
    uid = session["user_id"]
    mine = query("""
        SELECT b.batch_id, p.produce_name, b.quantity_kg, b.status,
               c.username AS custodian, b.hours_above_limit, b.is_spoiled,
               TO_CHAR(b.harvested_at, 'YYYY-MM-DD HH24:MI') AS harvested
        FROM   batches b
        JOIN   produce_types p ON p.produce_id = b.produce_id
        JOIN   app_users c     ON c.user_id    = b.current_custodian_id
        WHERE  :is_admin = 1
           OR  b.farmer_id = :me
           OR  b.current_custodian_id = :me
           OR  EXISTS (SELECT 1 FROM batch_custody k
                       WHERE k.batch_id = b.batch_id AND k.to_user_id = :me)
        ORDER  BY b.batch_id DESC
        FETCH  FIRST 50 ROWS ONLY""",
        {"is_admin": 1 if session["role"] == "ADMIN" else 0, "me": uid})
    # Rule 3 chain: farmer -> transporter -> market agent. Offer only the valid next person.
    receiver_role = {"FARMER": "TRANSPORTER", "TRANSPORTER": "MARKET_AGENT"}.get(session["role"])
    handlers = []
    if receiver_role:
        handlers = query("""SELECT u.user_id, u.username, r.role_name, u.is_active
                            FROM app_users u JOIN roles r ON r.role_id = u.role_id
                            WHERE r.role_name = :rr
                            ORDER BY u.username""", {"rr": receiver_role})
    produce = query("SELECT produce_name, max_temp_c FROM produce_types ORDER BY produce_name")
    districts = query("SELECT district_name FROM districts ORDER BY district_name")
    return render_template("batches.html", batches=mine, handlers=handlers,
                           receiver_role=receiver_role, produce=produce, districts=districts)


@app.route("/batches/register", methods=["POST"])
@login_required
def register_batch():
    qty = number("quantity_kg", "Quantity")
    if qty is not None:
        extra = {}
        harvested = when("harvested_at")
        if harvested:
            extra["p_harvested_at"] = harvested          # empty = the procedure uses "now"
        do("pkg_batch.register_batch", session["user_id"],
           request.form.get("produce_name", ""), qty, **extra)
    return redirect(url_for("batches"))


@app.route("/batches/handover", methods=["POST"])
@login_required
def handover():
    batch, to_user = whole("batch_id", "Batch id"), whole("to_user_id", "Receiver")
    if batch is not None and to_user is not None:
        do("pkg_batch.handover", session["user_id"], batch, to_user)
    return redirect(url_for("batches"))


@app.route("/batches/reading", methods=["POST"])
@login_required
def log_reading():
    batch, temp = whole("batch_id", "Batch id"), number("temp_c", "Temperature")
    if batch is not None and temp is not None:
        extra = {}
        when_taken = when("reading_time")
        if when_taken:
            extra["p_reading_time"] = when_taken
        if request.form.get("district_name"):
            extra["p_district_name"] = request.form["district_name"]
        do("pkg_reading.log_temperature", session["user_id"], batch, temp, **extra)
    return redirect(url_for("batches"))


@app.route("/batches/close", methods=["POST"])
@login_required
def close_batch():
    batch = whole("batch_id", "Batch id")
    if batch is not None:
        do("pkg_batch.close_batch", session["user_id"], batch,
           request.form.get("outcome", ""))
    return redirect(url_for("batches"))


@app.route("/batch/<int:batch_id>")
@login_required
def batch_detail(batch_id):
    info = query("""
        SELECT b.batch_id, p.produce_name, p.max_temp_c, b.quantity_kg, b.status,
               f.username AS farmer, c.username AS custodian, b.hours_above_limit,
               b.is_spoiled, TO_CHAR(b.harvested_at, 'YYYY-MM-DD HH24:MI') AS harvested
        FROM   batches b
        JOIN   produce_types p ON p.produce_id = b.produce_id
        JOIN   app_users f     ON f.user_id    = b.farmer_id
        JOIN   app_users c     ON c.user_id    = b.current_custodian_id
        WHERE  b.batch_id = :id""", {"id": batch_id})
    if not info:
        flash(f"Batch {batch_id} does not exist.", "error")
        return redirect(url_for("batches"))
    chain = query("""
        SELECT TO_CHAR(k.handed_over_at, 'YYYY-MM-DD HH24:MI') AS at,
               fu.username AS from_user, tu.username AS to_user,
               k.from_status, k.to_status
        FROM   batch_custody k
        LEFT   JOIN app_users fu ON fu.user_id = k.from_user_id
        JOIN   app_users tu      ON tu.user_id = k.to_user_id
        WHERE  k.batch_id = :id ORDER BY k.custody_id""", {"id": batch_id})
    readings = query("""
        SELECT TO_CHAR(r.reading_time, 'YYYY-MM-DD HH24:MI') AS at, r.stage,
               u.username AS by_user, d.district_name, r.temp_c, r.limit_c,
               r.excess_c, r.is_breach
        FROM   temp_readings r
        JOIN   app_users u ON u.user_id = r.recorded_by
        JOIN   districts d ON d.district_id = r.district_id
        WHERE  r.batch_id = :id ORDER BY r.reading_time, r.reading_id""", {"id": batch_id})
    alerts = query("""
        SELECT TO_CHAR(created_at, 'YYYY-MM-DD HH24:MI') AS at, alert_type, message
        FROM   alerts WHERE batch_id = :id ORDER BY alert_id""", {"id": batch_id})
    return render_template("batch_detail.html", b=info[0], chain=chain,
                           readings=readings, alerts=alerts)


# -------------------------------------------------------------------- admin --
@app.route("/admin")
@login_required
def admin():
    if session["role"] != "ADMIN":                       # the page is hidden; the procedures are the real lock
        flash("Only an admin can open the admin page.", "error")
        return redirect(url_for("batches"))
    users = query("""SELECT u.user_id, u.username, u.full_name, r.role_name,
                            d.district_name, u.is_active
                     FROM   app_users u
                     JOIN   roles r ON r.role_id = u.role_id
                     LEFT   JOIN districts d ON d.district_id = u.district_id
                     ORDER  BY u.user_id""")
    limits = query("""SELECT produce_name, max_temp_c,
                             TO_CHAR(updated_at, 'YYYY-MM-DD HH24:MI') AS updated
                      FROM produce_types ORDER BY produce_name""")
    runs = query("""SELECT load_run_id, TO_CHAR(started_at, 'YYYY-MM-DD HH24:MI') AS started,
                           finished_at, rows_read, rows_loaded, rows_rejected
                    FROM load_runs ORDER BY load_run_id DESC FETCH FIRST 5 ROWS ONLY""")
    audit = query("""SELECT TO_CHAR(a.changed_at, 'YYYY-MM-DD HH24:MI:SS') AS at,
                            u.username, a.action, a.table_name, a.record_id,
                            a.old_value, a.new_value
                     FROM   audit_log a LEFT JOIN app_users u ON u.user_id = a.changed_by
                     ORDER  BY a.audit_id DESC FETCH FIRST 30 ROWS ONLY""")
    districts = query("SELECT district_name FROM districts ORDER BY district_name")
    return render_template("admin.html", users=users, limits=limits, runs=runs,
                           audit=audit, districts=districts)


@app.route("/admin/active", methods=["POST"])
@login_required
def admin_active():
    user_id = whole("user_id", "User id")
    if user_id is not None:
        do("pkg_admin.set_user_active", session["user_id"], user_id,
           request.form.get("active", ""))
    return redirect(url_for("admin"))


@app.route("/admin/create_user", methods=["POST"])
@login_required
def admin_create_user():
    me, f = session["user_id"], request.form
    password = f.get("password", "")
    if len(password) < 8:                                # checked first so no half-created user is left behind
        flash("Password must have at least 8 characters.", "error")
        return redirect(url_for("admin"))
    extra = {"p_district_name": f["district_name"]} if f.get("district_name") else {}
    if do("pkg_admin.create_user", me, f.get("username", ""), f.get("full_name", ""),
          f.get("role_name", ""), **extra):
        try:
            new_id = query("SELECT user_id FROM app_users WHERE username = :n",
                           {"n": f["username"].strip().lower()})[0]["user_id"]
            call_proc("pkg_security.set_password", me, new_id, password)
        except RuleError as e:
            flash(str(e), "error")
    return redirect(url_for("admin"))


@app.route("/admin/password", methods=["POST"])
@login_required
def admin_password():
    user_id = whole("user_id", "User id")
    if user_id is not None:
        do("pkg_security.set_password", session["user_id"], user_id,
           request.form.get("password", ""))
    return redirect(url_for("admin"))


@app.route("/admin/limit", methods=["POST"])
@login_required
def admin_limit():
    limit = number("new_limit", "The new limit")
    if limit is not None:
        do("pkg_admin.set_limit", session["user_id"],
           request.form.get("produce_name", ""), limit)
    return redirect(url_for("admin"))


@app.route("/admin/run_load", methods=["POST"])
@login_required
def admin_run_load():
    do("pkg_load.run_load", session["user_id"])
    return redirect(url_for("admin"))


@app.route("/admin/run_predictions", methods=["POST"])
@login_required
def admin_run_predictions():
    do("pkg_predict.run_predictions", session["user_id"])
    return redirect(url_for("admin"))


# ---------------------------------------------------------------- analytics --
def with_width(rows, key, top=None):
    """Adds 'w' (0-100) to every row so the page can draw a bar."""
    biggest = top or max([float(r[key]) for r in rows] + [0.0001])
    for r in rows:
        r["w"] = round(100 * float(r[key]) / biggest, 1)
    return rows


@app.route("/analytics")
@login_required
def analytics():
    q1 = with_width(query("""SELECT produce_name, breaches, readings, breach_pct
                             FROM v_q1_breach_by_produce ORDER BY breach_pct DESC"""), "breach_pct")
    q2 = with_width(query("""SELECT stage, breaches, total_excess_c
                             FROM v_q2_stage_severity ORDER BY total_excess_c DESC"""), "total_excess_c")
    q3 = with_width(query("""SELECT district_name, hour_of_day, avg_temp_c, pct_days_25c_plus, heat_risk
                             FROM v_q3_district_hour_heat ORDER BY heat_rank
                             FETCH FIRST 12 ROWS ONLY"""), "avg_temp_c", top=35)
    q4 = with_width(query("""SELECT username, role_name, score_pct
                             FROM v_q4_handler_compliance ORDER BY score_pct DESC"""), "score_pct", top=100)
    q5 = query("""SELECT district_name, method, predicted_temp_c, risk_level, mae_c, is_best_method
                  FROM v_q5_next_day_prediction ORDER BY district_name, method""")
    advice = query("""SELECT district_name, TO_CHAR(target_date, 'YYYY-MM-DD') AS target_day,
                             best_method, predicted_temp_c, risk_level, advice
                      FROM v_transport_advice ORDER BY district_name""")
    totals = query("SELECT NVL(SUM(breaches),0) AS b, NVL(SUM(total_excess_c),0) AS e FROM v_q2_stage_severity")[0]
    hot = query("""SELECT district_name, MIN(hour_of_day) AS first_h, MAX(hour_of_day) AS last_h
                   FROM v_q3_district_hour_heat WHERE heat_risk = 'HIGH'
                   GROUP BY district_name ORDER BY COUNT(*) DESC FETCH FIRST 1 ROWS ONLY""")

    findings = []
    if q1:
        findings.append(f"{q1[0]['produce_name']} is the most vulnerable produce: "
                        f"{q1[0]['breach_pct']}% of its readings were above the limit.")
    if q2:
        findings.append(f"{q2[0]['stage']} is the most severe stage: {q2[0]['breaches']} of "
                        f"{totals['b']} breaches and {q2[0]['total_excess_c']} of {totals['e']} degrees of excess.")
    third = []
    if hot:
        third.append(f"{hot[0]['district_name']} has the hottest hours "
                     f"({hot[0]['first_h']}:00-{hot[0]['last_h']}:00, HIGH heat risk)")
    if q4:
        low = q4[-1]
        third.append(f"handler {low['username']} has the lowest compliance ({low['score_pct']}%)"
                     + (" and is flagged for review" if float(low['score_pct']) < 70 else ""))
    if third:
        findings.append("; ".join(third) + ".")
    return render_template("analytics.html", q1=q1, q2=q2, q3=q3, q4=q4, q5=q5,
                           advice=advice, findings=findings)


# ---------------------------------------------------------------- assistant --
@app.route("/assistant")
@login_required
def assistant():
    return render_template("assistant.html")


@app.route("/assistant/ask", methods=["POST"])
@login_required
def assistant_ask():
    question = (request.get_json(silent=True) or {}).get("question", "").strip()
    if not question:
        return jsonify(answer="Please type a question.", sql=None)
    try:
        import chatbot                                   # python/chatbot.py (read-only AI_READER user)
        result = chatbot.ask(question)
        return jsonify(answer=result["answer"], sql=result.get("sql"))
    except Exception as e:                               # LLM busy, key missing, database down ...
        return jsonify(answer=f"The assistant could not answer right now ({str(e)[:160]}).", sql=None)


if __name__ == "__main__":
    app.run(debug=True)
