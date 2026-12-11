import datetime
import oracledb
import requests
from flask import Flask, render_template, request, redirect, url_for, session
import ask_ai

app = Flask(__name__)
app.secret_key = "agrirain-sentinel-demo"

pool = oracledb.create_pool(user="agrirain", password="agrirain123", dsn="Gyslain:1521/xepdb1", min=1, max=4, increment=1)

SEASONS = [("A", "Season A (Sep - Feb)"), ("B", "Season B (Mar - Jun)"), ("C", "Season C (Jul - Aug)")]
ALERT_TYPES = [("", "All alerts"), ("drought", "Drought"), ("flood", "Flood"), ("below_prediction", "Below prediction")]
YES_NO = [("Y", "Active (Y)"), ("N", "Inactive (N)")]


def lookup(sql):
    with pool.acquire() as conn:
        with conn.cursor() as cur:
            cur.execute(sql)
            return cur.fetchall()


def districts():
    return lookup("select district_id, district_name from districts order by district_name")


def crops():
    return lookup("select crop_id, crop_name from crops order by crop_name")


def users():
    return lookup("""
        select u.user_id,
               u.username || ' - ' || r.role_name || nvl2(d.district_name, ', ' || d.district_name, '')
               || case when u.is_active = 'N' then ' (inactive)' end
        from app_users u
        join roles r on r.role_id = u.role_id
        left join districts d on d.district_id = u.district_id
        order by u.user_id
    """)


OPTIONS = {
    "districts": districts,
    "crops": crops,
    "users": users,
    "seasons": lambda: SEASONS,
    "alert_types": lambda: ALERT_TYPES,
    "yes_no": lambda: YES_NO,
}


def to_number(form, name, label):
    text = form.get(name, "").strip()
    if text == "":
        return None
    try:
        return float(text)
    except ValueError:
        raise ValueError(label + " must be a number.")


def to_whole(form, name, label):
    value = to_number(form, name, label)
    if value is None:
        return None
    return int(value)


def to_date(form, name):
    text = form.get(name, "").strip()
    if text == "":
        return None
    return datetime.date.fromisoformat(text)


def read_cursor(ref):
    columns = [c[0].replace("_", " ").title() for c in ref.description]
    rows = ref.fetchmany(200)
    return columns, rows


def read_output(cur):
    lines = []
    line = cur.var(str)
    status = cur.var(int)
    while True:
        cur.callproc("dbms_output.get_line", (line, status))
        if status.getvalue() != 0:
            break
        lines.append(line.getvalue() or "")
    return lines


def run_rainfall(cur, user_id, form):
    ref = cur.callfunc("actions_pkg.get_monthly_rainfall", oracledb.DB_TYPE_CURSOR,
                       [user_id, to_whole(form, "district", "District"), to_whole(form, "year", "Year")])
    return read_cursor(ref)


def run_recommendations(cur, user_id, form):
    ref = cur.callfunc("recommend_pkg.get_recommendations", oracledb.DB_TYPE_CURSOR,
                       [user_id, to_whole(form, "district", "District"), form.get("season"), to_whole(form, "year", "Year")])
    return read_cursor(ref)


def run_alerts(cur, user_id, form):
    ref = cur.callfunc("alerts_pkg.get_alerts", oracledb.DB_TYPE_CURSOR,
                       [user_id, to_whole(form, "district", "District"), form.get("alert_type") or None])
    return read_cursor(ref)


def run_compare(cur, user_id, form):
    ref = cur.callfunc("actions_pkg.compare_districts", oracledb.DB_TYPE_CURSOR,
                       [user_id, form.get("season"), to_whole(form, "year", "Year")])
    return read_cursor(ref)


def run_add_reading(cur, user_id, form):
    cur.callproc("actions_pkg.add_reading",
                 [user_id, to_whole(form, "district", "District"), to_date(form, "reading_date"),
                  to_number(form, "rain_mm", "Rainfall"), to_number(form, "temp_max", "Max temperature"),
                  to_number(form, "temp_min", "Min temperature")])
    return None


def run_record_crop(cur, user_id, form):
    cur.callproc("actions_pkg.record_crop",
                 [user_id, to_whole(form, "crop", "Crop"), form.get("season"),
                  to_whole(form, "year", "Year"), to_number(form, "area_ha", "Area")])
    return None


def run_generate(cur, user_id, form):
    cur.callproc("recommend_pkg.generate",
                 [user_id, to_whole(form, "district", "District"), form.get("season"), to_whole(form, "year", "Year")])
    return None


def run_predictions(cur, user_id, form):
    cur.callproc("predict_pkg.predict_year", [user_id, to_whole(form, "year", "Year")])
    return None


def run_users(cur, user_id, form):
    if form.get("target_user"):
        cur.callproc("actions_pkg.set_user_active",
                     [user_id, to_whole(form, "target_user", "User"), form.get("is_active")])
    ref = cur.callfunc("web_pkg.list_users", oracledb.DB_TYPE_CURSOR, [user_id])
    return read_cursor(ref)


def run_thresholds(cur, user_id, form):
    if form.get("crop"):
        cur.callproc("actions_pkg.update_crop_need",
                     [user_id, to_whole(form, "crop", "Crop"), form.get("season"),
                      to_number(form, "min_rain", "Minimum rain"), to_number(form, "max_rain", "Maximum rain"),
                      to_whole(form, "dry_days", "Dry days limit"), to_number(form, "flood_mm", "Flood limit")])
    ref = cur.callfunc("web_pkg.list_thresholds", oracledb.DB_TYPE_CURSOR, [user_id])
    return read_cursor(ref)


def run_audit(cur, user_id, form):
    ref = cur.callfunc("web_pkg.get_audit", oracledb.DB_TYPE_CURSOR, [user_id])
    return read_cursor(ref)


PAGES = {
    "rainfall": {
        "title": "Monthly rainfall",
        "group": "Everyone",
        "procedure": "actions_pkg.get_monthly_rainfall",
        "button": "Show rainfall",
        "auto": False,
        "run": run_rainfall,
        "fields": [
            {"name": "district", "label": "District", "type": "select", "options": "districts"},
            {"name": "year", "label": "Year", "type": "number", "default": "2025"},
        ],
    },
    "recommendations": {
        "title": "Crop recommendations",
        "group": "Everyone",
        "procedure": "recommend_pkg.get_recommendations",
        "button": "Show advice",
        "auto": False,
        "run": run_recommendations,
        "fields": [
            {"name": "district", "label": "District", "type": "select", "options": "districts"},
            {"name": "season", "label": "Season", "type": "select", "options": "seasons"},
            {"name": "year", "label": "Season year", "type": "number", "default": "2026"},
        ],
    },
    "alerts": {
        "title": "Alerts",
        "group": "Everyone",
        "procedure": "alerts_pkg.get_alerts",
        "button": "Show alerts",
        "auto": False,
        "run": run_alerts,
        "fields": [
            {"name": "district", "label": "District", "type": "select", "options": "districts"},
            {"name": "alert_type", "label": "Type", "type": "select", "options": "alert_types"},
        ],
    },
    "record_crop": {
        "title": "Record my crop",
        "group": "Farmers",
        "procedure": "actions_pkg.record_crop",
        "button": "Save crop",
        "auto": False,
        "run": run_record_crop,
        "fields": [
            {"name": "crop", "label": "Crop", "type": "select", "options": "crops"},
            {"name": "season", "label": "Season", "type": "select", "options": "seasons"},
            {"name": "year", "label": "Season year", "type": "number", "default": "2026"},
            {"name": "area_ha", "label": "Area (hectares)", "type": "text", "default": "0.5"},
        ],
    },
    "compare": {
        "title": "Compare districts",
        "group": "Officers",
        "procedure": "actions_pkg.compare_districts",
        "button": "Compare",
        "auto": False,
        "run": run_compare,
        "fields": [
            {"name": "season", "label": "Season", "type": "select", "options": "seasons"},
            {"name": "year", "label": "Season year", "type": "number", "default": "2024"},
        ],
    },
    "generate": {
        "title": "Generate recommendations",
        "group": "Officers",
        "procedure": "recommend_pkg.generate",
        "button": "Generate",
        "auto": False,
        "run": run_generate,
        "fields": [
            {"name": "district", "label": "District", "type": "select", "options": "districts"},
            {"name": "season", "label": "Season", "type": "select", "options": "seasons"},
            {"name": "year", "label": "Season year", "type": "number", "default": "2026"},
        ],
    },
    "add_reading": {
        "title": "Add a rainfall reading",
        "group": "Admin",
        "procedure": "actions_pkg.add_reading",
        "button": "Save reading",
        "auto": False,
        "run": run_add_reading,
        "fields": [
            {"name": "district", "label": "District", "type": "select", "options": "districts"},
            {"name": "reading_date", "label": "Date", "type": "date", "default": ""},
            {"name": "rain_mm", "label": "Rainfall (mm)", "type": "text", "default": ""},
            {"name": "temp_max", "label": "Max temperature (C)", "type": "text", "default": ""},
            {"name": "temp_min", "label": "Min temperature (C)", "type": "text", "default": ""},
        ],
    },
    "predictions": {
        "title": "Save predictions",
        "group": "Admin",
        "procedure": "predict_pkg.predict_year",
        "button": "Predict and save",
        "auto": False,
        "run": run_predictions,
        "fields": [
            {"name": "year", "label": "Year to predict", "type": "number", "default": "2026"},
        ],
    },
    "users": {
        "title": "Users",
        "group": "Admin",
        "procedure": "web_pkg.list_users, actions_pkg.set_user_active",
        "button": "Change status",
        "auto": True,
        "run": run_users,
        "fields": [
            {"name": "target_user", "label": "User", "type": "select", "options": "users"},
            {"name": "is_active", "label": "New status", "type": "select", "options": "yes_no"},
        ],
    },
    "thresholds": {
        "title": "Crop thresholds",
        "group": "Admin",
        "procedure": "web_pkg.list_thresholds, actions_pkg.update_crop_need",
        "button": "Update threshold",
        "auto": True,
        "run": run_thresholds,
        "fields": [
            {"name": "crop", "label": "Crop", "type": "select", "options": "crops"},
            {"name": "season", "label": "Season", "type": "select", "options": "seasons"},
            {"name": "min_rain", "label": "Min rain (mm)", "type": "text", "default": ""},
            {"name": "max_rain", "label": "Max rain (mm)", "type": "text", "default": ""},
            {"name": "dry_days", "label": "Dry days limit", "type": "text", "default": ""},
            {"name": "flood_mm", "label": "Daily flood limit (mm)", "type": "text", "default": ""},
        ],
    },
    "audit": {
        "title": "Audit history",
        "group": "Admin",
        "procedure": "web_pkg.get_audit",
        "button": "Refresh",
        "auto": True,
        "run": run_audit,
        "fields": [],
    },
}


@app.route("/", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        user_id = int(request.form["user_id"])
        name = [label for value, label in users() if value == user_id][0]
        session["user_id"] = user_id
        session["user_label"] = name
        return redirect(url_for("home"))
    return render_template("login.html", users=users())


@app.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("login"))


@app.route("/home")
def home():
    if "user_id" not in session:
        return redirect(url_for("login"))
    return render_template("home.html", pages=PAGES)


@app.route("/page/<name>", methods=["GET", "POST"])
def page(name):
    if "user_id" not in session:
        return redirect(url_for("login"))
    if name not in PAGES:
        return redirect(url_for("home"))

    info = PAGES[name]
    form = request.form if request.method == "POST" else {}
    columns = None
    rows = []
    lines = []
    error = None

    if request.method == "POST" or info["auto"]:
        with pool.acquire() as conn:
            with conn.cursor() as cur:
                cur.callproc("dbms_output.disable")
                cur.callproc("dbms_output.enable", [None])
                try:
                    result = info["run"](cur, session["user_id"], form)
                    if result:
                        columns, rows = result
                    lines = read_output(cur)
                except oracledb.DatabaseError as e:
                    message_lines = e.args[0].message.split("\n")
                    error = message_lines[0]
                    if error.startswith("ORA-06550") and len(message_lines) > 1:
                        error = error + " " + message_lines[1]
                except ValueError as e:
                    error = str(e)

    fields = []
    for field in info["fields"]:
        item = dict(field)
        item["value"] = form.get(field["name"], field.get("default", ""))
        if field["type"] == "select":
            item["choices"] = OPTIONS[field["options"]]()
        fields.append(item)

    return render_template("page.html", pages=PAGES, name=name, info=info, fields=fields,
                           columns=columns, rows=rows, lines=lines, error=error,
                           submitted=request.method == "POST")


@app.route("/ask", methods=["GET", "POST"])
def ask():
    if "user_id" not in session:
        return redirect(url_for("login"))

    question = request.form.get("question", "").strip()
    result = None
    error = None
    if request.method == "POST" and question:
        try:
            result = ask_ai.ask(question)
        except requests.exceptions.ConnectionError:
            error = "Ollama is not running. Open the Ollama app and try again."
        except oracledb.DatabaseError as e:
            error = e.args[0].message.split("\n")[0]

    return render_template("ask.html", pages=PAGES, name="ask", question=question, result=result, error=error)


if __name__ == "__main__":
    app.run(debug=True)
