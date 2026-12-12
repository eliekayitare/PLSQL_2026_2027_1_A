"""Retail Sales and Inventory Control - website (Flask + Oracle)."""
import secrets
from contextlib import contextmanager
from datetime import datetime
from functools import wraps

import oracledb
from flask import Flask, flash, jsonify, redirect, render_template, request, session, url_for

import ai_chatbot
import chatbot
import db
import llm
from config import SCHEMA as S

app = Flask(__name__)
app.secret_key = secrets.token_hex(16)      # sessions reset when the server restarts

# server-side store: the browser only gets a random token, never the password
SESSIONS = {}

ROLE_ORDER = ["RETAIL_ADMIN", "RETAIL_MANAGER", "RETAIL_ANALYST", "RETAIL_CASHIER"]
ROLE_LABEL = {"RETAIL_ADMIN": "Admin", "RETAIL_MANAGER": "Manager",
              "RETAIL_ANALYST": "Analyst", "RETAIL_CASHIER": "Cashier"}


def current():
    return SESSIONS.get(session.get("token"))


@app.context_processor
def inject_user():
    s = current()
    return {"s": s, "role_label": ROLE_LABEL.get(s["role"]) if s else None}


@app.template_filter("money")
def money(value):
    return "-" if value is None else f"{value:,.0f}"


@app.template_filter("num1")
def num1(value):
    return "-" if value is None else f"{value:,.1f}"


def login_required(view):
    @wraps(view)
    def wrapper(*args, **kwargs):
        if not current():
            return redirect(url_for("login"))
        return view(*args, **kwargs)
    return wrapper


@contextmanager
def user_conn():
    """A connection made with the logged-in user's own Oracle account."""
    s = current()
    conn = db.connect(s["user"], s["password"])
    try:
        yield conn
    finally:
        conn.close()


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        user = request.form["username"].strip()
        password = request.form["password"]
        try:
            conn = db.connect(user, password)
        except oracledb.DatabaseError as exc:
            flash("Wrong username or password." if "ORA-01017" in str(exc)
                  else db.clean_error(exc))
            return render_template("login.html")
        try:
            granted = [r["granted_role"] for r in
                       db.rows(conn, "SELECT granted_role FROM user_role_privs")]
        finally:
            conn.close()
        role = next((r for r in ROLE_ORDER if r in granted), None)
        if role is None:
            flash("This Oracle user has no retail role.")
            return render_template("login.html")
        token = secrets.token_urlsafe(16)
        SESSIONS[token] = {"user": user.upper(), "password": password, "role": role}
        session["token"] = token
        return redirect(url_for("dashboard"))
    return render_template("login.html")


@app.route("/logout")
def logout():
    token = session.pop("token", None)
    SESSIONS.pop(token, None)
    HISTORY.pop(token, None)
    return redirect(url_for("login"))


def safe_rows(conn, sql):
    """Optional panels: if a view is missing (script not run yet) the panel is simply left out."""
    try:
        return db.rows(conn, sql)
    except oracledb.DatabaseError:
        return []


def make_findings(data):
    """Plain-language findings, written from the numbers in the views (presentation only)."""
    out = []
    if data["countries"]:
        top = data["countries"][0]
        out.append(f"Market: {top['country_name']} brings {top['pct_of_revenue']:.1f}% of all sales, "
                   f"so the business depends heavily on one market.")
    actual = [r for r in data["forecast"] if r["kind"] == "ACTUAL" and r["revenue"]]
    if len(actual) > 3:
        peak = max(actual, key=lambda r: r["revenue"])
        others = [r["revenue"] for r in actual if r is not peak]
        out.append(f"Season: {peak['month']} was the best month with {peak['revenue']:,.0f} in sales, "
                   f"{peak['revenue'] / (sum(others) / len(others)):.1f} times the average of the other months "
                   f"(Christmas stock).")
    if data["weekday"]:
        best = max(data["weekday"], key=lambda r: r["revenue"])
        no_sat = "" if any(r["weekday_no"] == 6 for r in data["weekday"]) else " There are no sales on Saturdays."
        out.append(f"Week: {best['weekday'].title()} is the best day with {best['revenue']:,.0f} in sales.{no_sat}")
    ok = [r for r in data["methods"] if r["wape_pct"] is not None]
    if len(ok) == 2:
        win, lose = sorted(ok, key=lambda r: r["wape_pct"])
        out.append(f"Prediction: '{win['method']}' was more accurate ({win['wape_pct']}% error) than "
                   f"'{lose['method']}' ({lose['wape_pct']}% error) in the back-test, so it drives the stock warnings.")
    return out


@app.route("/")
@login_required
def dashboard():
    s = current()
    if s["role"] == "RETAIL_CASHIER":
        # cashiers have no access to the analytics views
        return render_template("dashboard.html", cashier=True, data=None)
    try:
        with user_conn() as c:
            latest = f"(SELECT MAX(month) FROM {S}v_sales_by_month WHERE complete_month = 'Y')"
            data = {
                "kpi": db.rows(c, f"SELECT SUM(revenue) AS revenue, SUM(invoices) AS invoices, "
                                  f"SUM(units) AS units FROM {S}v_sales_by_month")[0],
                "alerts": db.rows(c, f"SELECT COUNT(*) AS n FROM {S}v_low_stock")[0]["n"],
                "forecast": db.rows(c, f"SELECT month, kind, revenue, trend_value, "
                                       f"same_month_last_year FROM {S}v_sales_forecast ORDER BY month"),
                "low_stock": db.rows(c, f"SELECT stock_code, description, qty_on_hand, reorder_level, "
                                        f"shortfall FROM {S}v_low_stock ORDER BY shortfall DESC "
                                        f"FETCH FIRST 8 ROWS ONLY"),
                "top_month": db.rows(c, f"SELECT month, rank_in_month, stock_code, description, units, "
                                        f"revenue FROM {S}v_top_products_month WHERE month = {latest} "
                                        f"ORDER BY rank_in_month"),
                "countries": db.rows(c, f"SELECT country_name, invoices, revenue, pct_of_revenue "
                                        f"FROM {S}v_revenue_by_country ORDER BY revenue DESC "
                                        f"FETCH FIRST 5 ROWS ONLY"),
                "slow": db.rows(c, f"SELECT stock_code, description, qty_on_hand, last_sale_date, "
                                   f"days_since_last_sale FROM {S}v_slow_moving "
                                   f"ORDER BY days_since_last_sale DESC NULLS LAST "
                                   f"FETCH FIRST 5 ROWS ONLY"),
                "stockout": db.rows(c, f"SELECT stock_code, description, qty_on_hand, avg_daily_units, "
                                       f"days_of_stock_left, suggested_order_qty FROM {S}v_stockout_forecast "
                                       f"WHERE days_of_stock_left IS NOT NULL "
                                       f"ORDER BY days_of_stock_left FETCH FIRST 5 ROWS ONLY"),
                "warnings": safe_rows(c, f"SELECT severity, stock_code, description, qty_on_hand, predicted_30d, "
                                         f"days_of_stock_left, message FROM {S}v_stock_warnings "
                                         f"ORDER BY days_of_stock_left FETCH FIRST 8 ROWS ONLY"),
                "warning_count": safe_rows(c, f"SELECT severity, COUNT(*) AS n FROM {S}v_stock_warnings "
                                              f"GROUP BY severity"),
                "methods": safe_rows(c, f"SELECT method, products, mae_units, wape_pct FROM {S}v_method_comparison"),
                "weekday": safe_rows(c, f"SELECT weekday_no, weekday, revenue FROM {S}v_sales_by_weekday "
                                        f"ORDER BY weekday_no"),
            }
            data["findings"] = make_findings(data)
    except oracledb.DatabaseError as exc:
        flash(db.clean_error(exc))
        return render_template("dashboard.html", cashier=False, data=None)
    return render_template("dashboard.html", cashier=False, data=data)

# ----------------------------------------------------------------- chatbot
@app.route("/chat")
@login_required
def chat():
    return render_template("chat.html", examples=chatbot.examples(current()["role"]))


# last few questions of each logged-in user, so follow-ups like "and for December?" work
HISTORY = {}


@app.route("/chat/ask", methods=["POST"])
@login_required
def chat_ask():
    question = ((request.get_json(silent=True) or {}).get("question") or "").strip()
    if not question:
        return jsonify(answer="Type a question first.")
    s = current()
    history = HISTORY.setdefault(session["token"], [])
    try:
        ai_conn = db.connect_ai()
    except oracledb.DatabaseError:
        return jsonify(answer="The AI reader account (ai_reader) is not set up yet. "
                              "Run 07_ai_reader.sql as SYSTEM on XEPDB1.")
    try:
        text = ai_chatbot.ask(ai_conn, question, history)
    except llm.LLMUnavailable as exc:
        # Ollama is not running or the model is missing: fall back to the built-in question list
        try:
            with user_conn() as c:
                text = (f"(Local AI is offline: {exc}. Using the built-in question list.)\n"
                        + chatbot.answer(c, s["role"], question))
        except oracledb.DatabaseError as db_exc:
            text = "Oracle says: " + db.clean_error(db_exc)
    except oracledb.DatabaseError as exc:
        text = "Oracle says: " + db.clean_error(exc)
    finally:
        ai_conn.close()
    return jsonify(answer=text)


# ----------------------------------------------------------------- sales and returns
# The website only CALLS the PL/SQL packages. Every rule (stock check, return limit, validation,
# error messages) lives in PL/SQL (pkg_sales, pkg_errors and the triggers), never here.
SALE_ROLES = {"RETAIL_CASHIER", "RETAIL_MANAGER"}


def record_sale(conn, form):
    code = form["stock_code"].strip()
    qty = int(form["quantity"])
    cust = int(form.get("customer_id") or 0)
    raw_price = (form.get("unit_price") or "").strip()
    price = float(raw_price) if raw_price else None
    with conn.cursor() as cur:
        inv_no, left, below = cur.var(str), cur.var(float), cur.var(str)
        cur.callproc(f"{S}pkg_sales.record_sale",
                     [code, qty, cust, form["country"], price, inv_no, left, below])
    msg = (f"Sale recorded on invoice {inv_no.getvalue()}: {qty} x {code.upper()}. "
           f"Stock is now {left.getvalue():,.0f}.")
    if below.getvalue() == "Y":
        msg += " Stock is below the reorder level, so a reorder alert was opened."
    return msg


def record_return(conn, form):
    code = form["stock_code"].strip()
    inv = form["invoice_no"].strip()
    qty = int(form["quantity"])
    with conn.cursor() as cur:
        ret_no, left = cur.var(str), cur.var(float)
        cur.callproc(f"{S}pkg_sales.record_return",
                     [inv, code, qty, (form.get("reason") or "").strip(), ret_no, left])
    return (f"Return {ret_no.getvalue()} recorded: {qty} x {code.upper()} from invoice {inv.upper()}. "
            f"Stock is now {left.getvalue():,.0f}.")


@app.route("/sales", methods=["GET", "POST"])
@login_required
def sales():
    if current()["role"] not in SALE_ROLES:
        flash("Only cashiers and managers record sales.")
        return redirect(url_for("dashboard"))
    result, countries = None, []
    try:
        with user_conn() as c:
            countries = [r["country_name"] for r in
                         db.rows(c, f"SELECT country_name FROM {S}country ORDER BY country_name")]
            if request.method == "POST":
                result = record_sale(c, request.form)
    except oracledb.DatabaseError as exc:
        flash(db.clean_error(exc))                 # the message written in PL/SQL
    except ValueError:
        flash("Quantity, price and customer must be numbers.")
    return render_template("sales.html", countries=countries, result=result, form=request.form)


@app.route("/returns", methods=["GET", "POST"])
@login_required
def returns():
    if current()["role"] not in SALE_ROLES:
        flash("Only cashiers and managers record returns.")
        return redirect(url_for("dashboard"))
    result = None
    try:
        if request.method == "POST":
            with user_conn() as c:
                result = record_return(c, request.form)
    except oracledb.DatabaseError as exc:
        flash(db.clean_error(exc))
    except ValueError:
        flash("Quantity must be a whole number.")
    return render_template("returns.html", result=result, form=request.form)


# ----------------------------------------------------------------- history (audit log)
@app.route("/history")
@login_required
def history():
    if current()["role"] != "RETAIL_ADMIN":
        flash("Only admins can read the history.")
        return redirect(url_for("dashboard"))
    entries = []
    try:
        with user_conn() as c:
            entries = db.rows(c, f"SELECT TO_CHAR(changed_at, 'YYYY-MM-DD HH24:MI:SS') AS changed_at, "
                                 f"changed_by, table_name, action, record_id, old_value, new_value "
                                 f"FROM {S}audit_log ORDER BY audit_id DESC FETCH FIRST 100 ROWS ONLY")
    except oracledb.DatabaseError as exc:
        flash(db.clean_error(exc))
    return render_template("history.html", entries=entries)


if __name__ == "__main__":
    app.run(debug=True)
