"""Olist Online Shop website."""

import argparse
import hmac
import json
import secrets
from contextlib import ExitStack
from datetime import date, timedelta
from getpass import getpass

import oracledb
from flask import (
    Flask, abort, flash, redirect, render_template,
    request, session, url_for,
)
from werkzeug.security import check_password_hash, generate_password_hash


app = Flask(__name__)
app.config.update(
    SECRET_KEY=secrets.token_hex(32),
    SESSION_COOKIE_HTTPONLY=True,
    SESSION_COOKIE_SAMESITE="Lax",
    MAX_CONTENT_LENGTH=16384,
)

PUBLIC_PASSWORD_MIN = 12
DEMO_PASSWORD_MIN = 3
DUMMY_HASH = generate_password_hash(secrets.token_hex(32))

STAFF_ROLES = {"PLATFORM_ADMIN", "LOGISTIC_OFFICER"}
SHOP_ROLES = {"PLATFORM_ADMIN", "CUSTOMER"}

REVIEW_ACTIONS = {
    "clear": ("pkg_review_console.clear_flag", "Review flag cleared."),
    "suspend": ("pkg_review_console.suspend_seller", "Seller suspended."),
}

ORDER_BUTTONS = {
    ("PLATFORM_ADMIN", "PLACED"): (
        ("SHIPPED", "Mark shipped"),
        ("CANCELLED", "Cancel order"),
    ),
    ("PLATFORM_ADMIN", "SHIPPED"): (("DELIVERED", "Mark delivered"),),
    ("CUSTOMER", "DELIVERED"): (("RECEIVED", "Confirm received"),),
}

def connect():
    return oracledb.connect(
        user="shop_user",
        password=app.config["ORACLE_PASSWORD"],
        dsn="localhost:1521/XEPDB1",
    )


def require_csrf():
    token = session.get("csrf", "")
    submitted = request.form.get("csrf", "")
    if not token or not submitted.isascii() or not hmac.compare_digest(token, submitted):
        abort(400, "Reload the page and try again.")


def oracle_message(error):
    detail = error.args[0]
    code = getattr(detail, "code", 0)
    if code in {
        20040, 20041, 20042, 20043, 20046, 20060, 20061,
        20070, 20071, 20072, 20073,
    } or 20100 <= code <= 20123:
        return detail.message.splitlines()[0]

    app.logger.error("Oracle request failed: %s", error)
    return "The database request failed. Check the server terminal."


def read_role(cursor, username):
    cursor.execute("""
        SELECT r.role_name
        FROM app_users u
        JOIN roles r ON r.role_id = u.role_id
        WHERE u.username = :username AND u.status = 'ACTIVE'
    """, username=username)
    row = cursor.fetchone()
    return row[0] if row else None


def render_page(**context):
    if "csrf" not in session:
        session["csrf"] = secrets.token_urlsafe(32)
    return render_template(
        "index.html", **context,
        username=session.get("username"),
        registering=request.args.get("tab") == "register",
        csrf=session["csrf"],
        password_min=PUBLIC_PASSWORD_MIN,
        order_buttons=ORDER_BUTTONS,
    )


def expired_session():
    session.clear()
    flash("Your account is no longer active. Sign in again.")
    return redirect(url_for("home"))


def read_reports(connection, cursor, procedure, arguments, count):
    with ExitStack() as stack:
        outputs = [stack.enter_context(connection.cursor()) for _ in range(count)]
        cursor.callproc(procedure, [*arguments, *outputs])
        return [output.fetchall() for output in outputs]


def open_review_flags(cursor, username):
    cursor.callproc("dbms_output.enable")
    cursor.callproc("pkg_review_console.list_open_flags", [username, 20])
    line = cursor.var(str, size=32767)
    status = cursor.var(int)
    flags = []

    while True:
        cursor.callproc("dbms_output.get_line", [line, status])
        if status.getvalue() != 0:
            return flags
        parts = [field.strip() for field in (line.getvalue() or "").split("|")]
        if len(parts) == 4 and parts[0].isdigit():
            flags.append((int(parts[0]), *parts[1:]))


@app.get("/")
def home():
    username = session.get("username")
    if not username:
        return render_page()

    role = None
    try:
        with connect() as connection, connection.cursor() as cursor:
            role = read_role(cursor, username)
            if role is None:
                return expired_session()
            if role == "CUSTOMER":
                return redirect(url_for("shop"))
            if role not in STAFF_ROLES:
                return render_page(role=role)
            flags = open_review_flags(cursor, username)
    except oracledb.Error as error:
        return render_page(role=role, error=oracle_message(error))

    return render_page(role=role, page="reviews", flags=flags)


@app.post("/register")
def register():
    require_csrf()
    if session.get("username"):
        return redirect(url_for("home"))

    full_name = request.form.get("full_name", "").strip()
    username = request.form.get("username", "").strip().lower()
    password = request.form.get("password", "")
    confirmation = request.form.get("confirmation", "")
    registration_page = url_for("home", tab="register")

    if not 1 <= len(full_name) <= 100 or not 3 <= len(username) <= 50:
        flash("Enter your name and a username of 3 to 50 characters.")
        return redirect(registration_page)

    if not PUBLIC_PASSWORD_MIN <= len(password) <= 512:
        flash(f"Use at least {PUBLIC_PASSWORD_MIN} characters for your password.")
        return redirect(registration_page)

    if password != confirmation:
        flash("The passwords did not match.")
        return redirect(registration_page)

    try:
        with connect() as connection, connection.cursor() as cursor:
            cursor.callproc(
                "register_website_customer",
                [username, full_name, generate_password_hash(password)],
            )
            connection.commit()
    except oracledb.Error as error:
        flash(oracle_message(error))
        return redirect(registration_page)

    flash("Account created. Sign in as a customer.")
    return redirect(url_for("home"))


@app.post("/login")
def login():
    require_csrf()
    username = request.form.get("username", "").strip().lower()
    password = request.form.get("password", "")

    if len(username) > 50 or len(password) > 512:
        abort(400, "Username or password is too long.")

    try:
        with connect() as connection, connection.cursor() as cursor:
            cursor.execute("""
                SELECT u.status, c.password_hash, r.role_name
                FROM app_users u
                JOIN website_credentials c ON c.user_id = u.user_id
                JOIN roles r ON r.role_id = u.role_id
                WHERE u.username = :username
            """, username=username)
            account = cursor.fetchone()
    except oracledb.Error as error:
        flash(oracle_message(error))
        return redirect(url_for("home"))

    password_ok = check_password_hash(account[1] if account else DUMMY_HASH, password)
    if not account or account[0] != "ACTIVE" or not password_ok:
        flash("Sign-in failed. Check your username and password.")
        return redirect(url_for("home"))

    session.clear()
    session["username"] = username
    return redirect(url_for("shop" if account[2] in SHOP_ROLES else "home"))


@app.post("/logout")
def logout():
    require_csrf()
    session.clear()
    return redirect(url_for("home"))


def run_action(procedure, arguments, message, next_url):
    require_csrf()
    username = session.get("username")
    if not username:
        return redirect(url_for("home"))

    try:
        with connect() as connection, connection.cursor() as cursor:
            cursor.callproc(procedure, [username, *arguments])
            connection.commit()
    except oracledb.Error as error:
        flash(oracle_message(error))
    else:
        flash(message)

    return redirect(next_url)


@app.post("/flags/<int:flag_id>/<action>")
def review_decision(flag_id, action):
    selected = REVIEW_ACTIONS.get(action)
    if selected is None:
        abort(404)

    procedure, message = selected
    return run_action(procedure, [flag_id], message, url_for("home"))


@app.get("/shop")
def shop():
    username = session.get("username")
    if not username:
        return redirect(url_for("home"))

    role = None
    try:
        with connect() as connection, connection.cursor() as cursor:
            role = read_role(cursor, username)
            if role is None:
                return expired_session()
            if role not in SHOP_ROLES:
                abort(403, "This account cannot open the shop dashboard.")

            accounts, catalog, order_rows = read_reports(
                connection, cursor, "pkg_web_shop.dashboard", [username], 3
            )
    except oracledb.Error as error:
        return render_page(role=role, error=oracle_message(error))

    orders = {}
    for row in order_rows:
        orders.setdefault(row[0], []).append(row)

    return render_page(
        role=role, page="shop", accounts=accounts, catalog=catalog, orders=orders
    )


@app.post("/shop/customers/<int:user_id>/<action>")
def manage_customer(user_id, action):
    if action not in {"UPDATE", "STOCK", "DELETE"}:
        abort(404)

    value = request.form.get("value", "")
    if len(value) > 100:
        abort(400, "The submitted value is too long.")

    return run_action(
        "pkg_web_shop.manage_customer",
        [user_id, action, value],
        "Customer account updated.",
        url_for("shop", _anchor="customers"),
    )


@app.post("/shop/orders")
def place_order():
    require_csrf()
    username = session.get("username")
    if not username:
        return redirect(url_for("home"))

    items = []
    for key, value in request.form.items():
        if not key.startswith("qty_"):
            continue
        product_id = key[4:]
        if not product_id.isascii() or not product_id.isdecimal() or len(product_id) > 12:
            abort(400, "Invalid product.")
        if not value.isascii() or not value.isdecimal() or len(value) > 2:
            abort(400, "Enter whole quantities from 0 to 99.")
        quantity = int(value)
        if quantity:
            items.append({"product_id": int(product_id), "quantity": quantity})

    if not items:
        flash("Enter a quantity for at least one product.")
        return redirect(url_for("shop", _anchor="products"))

    try:
        with connect() as connection, connection.cursor() as cursor:
            order_id = cursor.var(int)
            cursor.callproc(
                "pkg_web_shop.place_order",
                [username, json.dumps(items), order_id],
            )
            connection.commit()
        flash(f"Order #{order_id.getvalue()} placed.")
    except oracledb.Error as error:
        flash(oracle_message(error))

    return redirect(url_for("shop", _anchor="orders"))


@app.post("/shop/orders/<int:order_id>/<next_status>")
def change_status(order_id, next_status):
    return run_action(
        "pkg_web_shop.change_order_status",
        [order_id, next_status],
        f"Order #{order_id} updated.",
        url_for("shop", _anchor="orders"),
    )


@app.get("/inventory-report")
def inventory_report():
    username = session.get("username")
    if not username:
        return redirect(url_for("home"))

    today = date.today()
    try:
        start_day = date.fromisoformat(
            request.args.get("start", (today - timedelta(days=30)).isoformat())
        )
        end_day = date.fromisoformat(request.args.get("end", today.isoformat()))
        if end_day < start_day:
            raise ValueError
    except ValueError:
        flash("Choose a valid From and To date range.")
        return redirect(url_for("inventory_report"))

    role = None
    try:
        with connect() as connection, connection.cursor() as cursor:
            role = read_role(cursor, username)
            if role is None:
                return expired_session()
            if role != "PLATFORM_ADMIN":
                abort(403, "Only admins can view inventory reports.")

            products, movements, order_report = read_reports(
                connection, cursor, "pkg_inventory_reports.report",
                [username, start_day, end_day], 3
            )
    except oracledb.Error as error:
        return render_page(role=role, error=oracle_message(error))

    return render_page(
        role=role,
        page="inventory",
        start_day=start_day.isoformat(),
        end_day=end_day.isoformat(),
        inventory_products=products,
        movements=movements,
        order_report=order_report,
        units_in=sum(row[3] for row in movements if row[2] == "IN"),
        units_out=sum(row[3] for row in movements if row[2] == "OUT"),
    )


@app.post("/inventory-report/<int:product_id>/restock")
def restock(product_id):
    quantity = request.form.get("quantity", "")
    report_url = url_for(
        "inventory_report",
        start=request.form.get("start", ""),
        end=request.form.get("end", ""),
    )

    if not quantity.isascii() or not quantity.isdecimal() or len(quantity) > 5:
        flash("Enter a whole quantity from 1 to 10,000.")
        return redirect(report_url)

    return run_action(
        "pkg_inventory_reports.restock",
        [product_id, int(quantity)],
        "Stock added.",
        report_url,
    )


def set_demo_password(username):
    password = getpass("New website password: ")
    if not DEMO_PASSWORD_MIN <= len(password) <= 512:
        raise SystemExit(
            f"Choose a demo password between {DEMO_PASSWORD_MIN} and 512 characters."
        )
    if password != getpass("Confirm website password: "):
        raise SystemExit("The passwords did not match.")

    with connect() as connection, connection.cursor() as cursor:
        cursor.execute("""
            SELECT user_id FROM app_users WHERE username = :username
        """, username=username)
        account = cursor.fetchone()
        if account is None:
            raise SystemExit(f"Application user {username!r} does not exist.")

        cursor.execute("""
            MERGE INTO website_credentials target
            USING (SELECT :uid AS user_id, :digest AS password_hash FROM dual) src
            ON (target.user_id = src.user_id)
            WHEN MATCHED THEN UPDATE SET target.password_hash = src.password_hash
            WHEN NOT MATCHED THEN INSERT (user_id, password_hash)
                VALUES (src.user_id, src.password_hash)
        """, uid=account[0], digest=generate_password_hash(password))
        connection.commit()

    print(f"Website password saved for {username}.")


def check_database_setup():
    required = {
        ("WEBSITE_CREDENTIALS", "TABLE"),
        ("REGISTER_WEBSITE_CUSTOMER", "PROCEDURE"),
        ("PKG_REVIEW_CONSOLE", "PACKAGE BODY"),
        ("PKG_WEB_SHOP", "PACKAGE BODY"),
        ("PKG_INVENTORY_REPORTS", "PACKAGE BODY"),
        ("TRG_WEB_STOCK_MOVEMENT", "TRIGGER"),
    }

    with connect() as connection, connection.cursor() as cursor:
        cursor.execute("""
            SELECT object_name, object_type
            FROM user_objects
            WHERE status = 'VALID'
        """)
        missing = required - set(cursor.fetchall())

        cursor.execute("""
            SELECT status
            FROM user_triggers
            WHERE trigger_name = 'TRG_WEB_STOCK_MOVEMENT'
        """)
        trigger = cursor.fetchone()

    if missing:
        for name, object_type in sorted(missing):
            print(f"Missing or invalid: {name} ({object_type})")
        raise SystemExit("Check the Oracle setup scripts and try again.")

    if not trigger or trigger[0] != "ENABLED":
        raise SystemExit("TRG_WEB_STOCK_MOVEMENT must be enabled to record inventory changes.")

    print("Website database objects are ready.")


def main():
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command")
    commands.add_parser("check-setup")
    password_command = commands.add_parser("set-password")
    password_command.add_argument("username")
    args = parser.parse_args()

    app.config["ORACLE_PASSWORD"] = getpass("Oracle password for shop_user: ")

    try:
        if args.command == "set-password":
            set_demo_password(args.username.strip().lower())
        else:
            check_database_setup()
            if args.command != "check-setup":
                app.run(host="127.0.0.1", port=5001, debug=False)
    except oracledb.Error as error:
        raise SystemExit(f"Oracle error: {error}") from None


if __name__ == "__main__":
    main()