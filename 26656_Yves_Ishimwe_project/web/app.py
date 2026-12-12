"""MindCheck Rwanda - Flask layer. It only passes messages to PL/SQL;
every rule (scoring, roles, validation) lives in chatbot_pkg."""
import os
import re
import oracledb
from flask import Flask, abort, jsonify, render_template, request

app = Flask(__name__)
_pool = None


def pool():
    global _pool
    if _pool is None:
        _pool = oracledb.create_pool(
            user=os.getenv("DB_USER", "mindcheck"),
            password=os.getenv("DB_PASSWORD"),
            dsn=os.getenv("DB_DSN", "localhost:1521/FREEPDB1"),
            min=1, max=4)
    return _pool


def run(work):
    """Run work(cursor) in one transaction; return JSON with PL/SQL errors."""
    try:
        with pool().acquire() as conn:
            with conn.cursor() as cur:
                out = work(cur)
            conn.commit()
        return jsonify(ok=True, **out)
    except oracledb.DatabaseError as e:
        m = re.search(r"ORA-200\d\d: ([^\n]*)", str(e))
        msg = m.group(1) if m else "The service is unavailable. Please try again."
        return jsonify(ok=False, error=msg), 400


@app.get("/")
def index():
    return render_template("index.html")


@app.post("/api/start")
def start():
    d = request.get_json(force=True)

    def work(cur):
        uid, sid = cur.var(int), cur.var(int)
        cur.callproc("register_citizen", [d.get("name"), d.get("email"), uid])
        age = int(d["age"]) if str(d.get("age", "")).isdigit() else None
        cur.callproc("chatbot_pkg.start_screening", [
            uid.getvalue(), sid, d.get("country"), age,
            d.get("gender"), None])
        return {"screening_id": sid.getvalue()}
    return run(work)


@app.post("/api/next")
def next_question():
    sid = request.get_json(force=True)["screening_id"]

    def work(cur):
        q, text, prog = cur.var(int), cur.var(str, 400), cur.var(str, 80)
        cur.callproc("chatbot_pkg.get_next_question", [sid, q, text, prog])
        return {"question_no": q.getvalue(), "text": text.getvalue(),
                "progress": prog.getvalue()}
    return run(work)


@app.post("/api/answer")
def answer():
    d = request.get_json(force=True)

    def work(cur):
        cur.callproc("chatbot_pkg.submit_answer",
                     [d["screening_id"], d["question_no"], d["value"]])
        return {}
    return run(work)


@app.post("/api/finish")
def finish():
    sid = request.get_json(force=True)["screening_id"]

    def work(cur):
        cur.callproc("chatbot_pkg.finish_screening", [sid])
        ref = cur.var(oracledb.CURSOR)
        cur.callproc("chatbot_pkg.get_recommendations", [sid, ref])
        keys = ["subscale", "band", "score", "advice", "seek_help"]
        rows = [dict(zip(keys, r)) for r in ref.getvalue().fetchall()]
        return {"results": rows}
    return run(work)


def dicts(ref):
    c = ref.getvalue()
    cols = [d[0].lower() for d in c.description]
    return [dict(zip(cols, r)) for r in c.fetchall()]


@app.get("/staff")
def staff_page():
    return render_template("staff.html")


@app.post("/api/staff/login")
def staff_login():
    d = request.get_json(force=True)

    def work(cur):
        uid, name, role = cur.var(int), cur.var(str, 100), cur.var(str, 20)
        cur.callproc("staff_pkg.login", [d.get("email"), uid, name, role])
        return {"staff_id": uid.getvalue(), "name": name.getvalue(),
                "role": role.getvalue()}
    return run(work)


STAFF = {"claim": ("claim_case", ["case_id"]),
         "note": ("add_note", ["case_id", "text"]),
         "close": ("close_case", ["case_id"]),
         "read": ("read_alert", ["alert_id"]),
         "active": ("set_user_active", ["user_id", "active"])}


@app.post("/api/staff/<action>")
def staff(action):
    if action not in STAFF and action not in ("cases", "alerts", "report"):
        abort(404)
    d = request.get_json(force=True)

    def work(cur):
        sid = d["staff_id"]
        if action in ("cases", "alerts"):
            ref = cur.var(oracledb.CURSOR)
            proc = "list_cases" if action == "cases" else "list_alerts"
            cur.callproc("staff_pkg." + proc, [sid, ref])
            return {"rows": dicts(ref)}
        if action == "report":
            a, b = cur.var(oracledb.CURSOR), cur.var(oracledb.CURSOR)
            cur.callproc("staff_pkg.report", [sid, a, b])
            return {"summary": dicts(a)[0], "bands": dicts(b)}
        proc, keys = STAFF[action]
        cur.callproc("staff_pkg." + proc, [sid] + [d.get(k) for k in keys])
        return {}
    return run(work)


if __name__ == "__main__":
    app.run(debug=True)
