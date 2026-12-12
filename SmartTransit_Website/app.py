
import os
import re
import oracledb

from functools import wraps
from flask import (
    Flask, render_template, request, redirect,
    url_for, session, flash
)
from werkzeug.security import generate_password_hash, check_password_hash
from dotenv import load_dotenv

load_dotenv()

app = Flask(__name__)
app.secret_key = os.getenv(
    "FLASK_SECRET_KEY",
    "smart-transit-local-demo-change-this"
)


# ==========================================
# ORACLE DATABASE CONNECTION
# ==========================================

def get_connection():
    return oracledb.connect(
        user=os.getenv("ORACLE_USER"),
        password=os.getenv("ORACLE_PASSWORD"),
        host=os.getenv("ORACLE_HOST", "localhost"),
        port=int(os.getenv("ORACLE_PORT", "1521")),
        service_name=os.getenv("ORACLE_SERVICE", "XEPDB1")
    )


def fetch_all(sql, params=None):
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(sql, params or {})
            return cursor.fetchall()


def fetch_one(sql, params=None):
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(sql, params or {})
            return cursor.fetchone()


# ==========================================
# AUTHENTICATION AND PERMISSIONS
# ==========================================

def login_required(function):
    @wraps(function)
    def wrapper(*args, **kwargs):
        if "user_id" not in session:
            flash("Please log in to continue.", "warning")
            return redirect(url_for("login"))

        return function(*args, **kwargs)

    return wrapper


def roles_required(*allowed_roles):
    def decorator(function):
        @wraps(function)
        def wrapper(*args, **kwargs):

            if session.get("user_role") not in allowed_roles:
                flash("You do not have permission to access that page.", "danger")
                return redirect(url_for("dashboard"))

            return function(*args, **kwargs)

        return wrapper
    return decorator


@app.route("/register", methods=["GET", "POST"])
def register():

    if "user_id" in session:
        return redirect(url_for("dashboard"))

    if request.method == "POST":

        full_name = request.form.get("full_name", "").strip()
        email = request.form.get("email", "").strip().lower()
        password = request.form.get("password", "")
        confirm_password = request.form.get("confirm_password", "")

        if not full_name or not email or not password:
            flash("Please complete all fields.", "danger")

        elif len(full_name) > 100 or len(email) > 150:
            flash("Name or email is too long.", "danger")

        elif not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", email):
            flash("Please enter a valid email address.", "danger")

        elif len(password) < 8:
            flash("Your password must contain at least 8 characters.", "danger")

        elif password != confirm_password:
            flash("The passwords do not match.", "danger")

        else:
            try:
                password_hash = generate_password_hash(password)

                with get_connection() as connection:
                    with connection.cursor() as cursor:

                        cursor.execute("""
                            INSERT INTO APP_USERS (
                                FULL_NAME,
                                EMAIL,
                                PASSWORD_HASH,
                                USER_ROLE,
                                ACCOUNT_STATUS
                            )
                            VALUES (
                                :full_name,
                                :email,
                                :password_hash,
                                'PASSENGER',
                                'ACTIVE'
                            )
                        """, {
                            "full_name": full_name,
                            "email": email,
                            "password_hash": password_hash
                        })

                    connection.commit()

                flash("Registration successful. You can now log in.", "success")
                return redirect(url_for("login"))

            except oracledb.IntegrityError:
                flash("This email address is already registered.", "danger")

            except Exception:
                app.logger.exception("Registration failed")
                flash("Registration failed. Please try again.", "danger")

    return render_template("register.html")


@app.route("/login", methods=["GET", "POST"])
def login():

    if "user_id" in session:
        return redirect(url_for("dashboard"))

    if request.method == "POST":

        email = request.form.get("email", "").strip().lower()
        password = request.form.get("password", "")

        try:
            user = fetch_one("""
                SELECT
                    USER_ID,
                    FULL_NAME,
                    EMAIL,
                    PASSWORD_HASH,
                    USER_ROLE,
                    ACCOUNT_STATUS
                FROM APP_USERS
                WHERE LOWER(EMAIL) = :email
            """, {"email": email})

            if (
                user
                and user[5] == "ACTIVE"
                and check_password_hash(user[3], password)
            ):
                session.clear()
                session["user_id"] = int(user[0])
                session["full_name"] = user[1]
                session["email"] = user[2]
                session["user_role"] = user[4]

                flash("Welcome back, " + user[1] + ".", "success")
                return redirect(url_for("dashboard"))

            flash("Invalid email or password, or account disabled.", "danger")

        except Exception:
            app.logger.exception("Login failed")
            flash("Login could not be completed. Please try again.", "danger")

    return render_template("login.html")


@app.route("/logout")
def logout():
    session.clear()
    flash("You have been logged out.", "success")
    return redirect(url_for("login"))


# ==========================================
# SMART CHATBOT QUESTION RECOGNITION
# ==========================================

def improve_chatbot_question(question):

    q = question.lower()

    keyword_groups = {
        "overcrowding": [
            "overcrowded", "overcrowding", "crowded",
            "packed bus", "full bus", "too many people",
            "over capacity", "capacity exceeded"
        ],
        "delay": [
            "delay", "delayed", "late", "behind schedule",
            "running behind", "arrival time", "not on time",
            "waiting too long"
        ],
        "passenger demand": [
            "passenger", "demand", "boarding", "alighting",
            "how busy", "people travelling"
        ],
        "alerts": [
            "alert", "alerts", "warning", "warnings",
            "notification", "notifications", "incident"
        ],
        "stops": [
            "stop", "stops", "station", "stations",
            "terminal", "terminals"
        ],
        "routes": [
            "route", "routes", "bus line", "bus lines"
        ]
    }

    priority = [
        "overcrowding", "delay", "passenger demand",
        "alerts", "stops", "routes"
    ]

    for intent in priority:
        if any(word in q for word in keyword_groups[intent]):
            return question + " " + intent

    return question


# ==========================================
# DASHBOARD
# ==========================================

@app.route("/")
@login_required
def dashboard():

    try:
        stats = {
            "routes": fetch_one("SELECT COUNT(*) FROM ROUTES")[0],
            "stops": fetch_one("SELECT COUNT(*) FROM STOPS")[0],
            "trips": fetch_one("SELECT COUNT(*) FROM TRIPS")[0],
            "alerts": fetch_one("""
                SELECT COUNT(*)
                FROM TRANSIT_ALERTS
                WHERE ALERT_STATUS = 'OPEN'
            """)[0]
        }

        recent_alerts = fetch_all("""
            SELECT ALERT_TYPE, ALERT_MESSAGE, SEVERITY, ALERT_STATUS
            FROM TRANSIT_ALERTS
            ORDER BY CREATED_AT DESC
            FETCH FIRST 5 ROWS ONLY
        """)

        route_type_rows = fetch_all("""
            SELECT NVL(TO_CHAR(ROUTE_TYPE), 'Unknown'), COUNT(*)
            FROM ROUTES
            GROUP BY ROUTE_TYPE
            ORDER BY ROUTE_TYPE
        """)

        route_type_labels = [str(row[0]) for row in route_type_rows]
        route_type_values = [int(row[1]) for row in route_type_rows]

        trip_source_rows = fetch_all("""
            SELECT ds.SOURCE_NAME, COUNT(t.TRIP_KEY)
            FROM DATASET_SOURCE ds
            LEFT JOIN TRIPS t ON t.SOURCE_ID = ds.SOURCE_ID
            GROUP BY ds.SOURCE_NAME
            ORDER BY ds.SOURCE_NAME
        """)

        trip_source_labels = [str(row[0]) for row in trip_source_rows]
        trip_source_values = [int(row[1]) for row in trip_source_rows]

        delay_rows = fetch_all("""
            SELECT NVL(ROUTE_SHORT_NAME, 'Unknown'),
                   ROUND(AVG(DELAY_MINUTES), 2)
            FROM V_TRIP_DELAYS
            GROUP BY ROUTE_SHORT_NAME
            ORDER BY ROUTE_SHORT_NAME
        """)

        delay_labels = [str(row[0]) for row in delay_rows]
        delay_values = [float(row[1] or 0) for row in delay_rows]

        passenger_rows = fetch_all("""
            SELECT NVL(ROUTE_SHORT_NAME, 'Unknown'),
                   SUM(PASSENGERS_ONBOARD)
            FROM V_OVERCROWDING
            WHERE PASSENGERS_ONBOARD IS NOT NULL
            GROUP BY ROUTE_SHORT_NAME
            ORDER BY ROUTE_SHORT_NAME
        """)

        passenger_labels = [str(row[0]) for row in passenger_rows]
        passenger_values = [int(row[1] or 0) for row in passenger_rows]

        map_rows = fetch_all("""
            SELECT STOP_NAME, STOP_LAT, STOP_LON
            FROM STOPS
            WHERE STOP_LAT IS NOT NULL
              AND STOP_LON IS NOT NULL
            FETCH FIRST 500 ROWS ONLY
        """)

        map_stops = [
            {
                "name": str(row[0] or "Unnamed stop"),
                "latitude": float(row[1]),
                "longitude": float(row[2])
            }
            for row in map_rows
        ]

        return render_template(
            "dashboard.html",
            stats=stats,
            recent_alerts=recent_alerts,
            route_type_labels=route_type_labels,
            route_type_values=route_type_values,
            trip_source_labels=trip_source_labels,
            trip_source_values=trip_source_values,
            delay_labels=delay_labels,
            delay_values=delay_values,
            passenger_labels=passenger_labels,
            passenger_values=passenger_values,
            map_stops=map_stops
        )

    except Exception as e:
        app.logger.exception("Dashboard loading failed")
        return render_template(
            "dashboard.html",
            error=str(e),
            stats=None,
            recent_alerts=[],
            route_type_labels=[],
            route_type_values=[],
            trip_source_labels=[],
            trip_source_values=[],
            delay_labels=[],
            delay_values=[],
            passenger_labels=[],
            passenger_values=[],
            map_stops=[]
        )


# ==========================================
# ADMIN USER MANAGEMENT
# ==========================================

@app.route("/admin/users")
@login_required
@roles_required("ADMIN")
def admin_users():
    users = fetch_all("""
        SELECT USER_ID, FULL_NAME, EMAIL,
               USER_ROLE, ACCOUNT_STATUS, CREATED_AT
        FROM APP_USERS
        ORDER BY CREATED_AT DESC
    """)

    return render_template("admin_users.html", users=users)


@app.route("/admin/users/<int:user_id>/status", methods=["POST"])
@login_required
@roles_required("ADMIN")
def update_user_status(user_id):

    if user_id == session.get("user_id"):
        flash("You cannot disable your own account.", "warning")
        return redirect(url_for("admin_users"))

    new_status = request.form.get("account_status", "").upper()

    if new_status not in ("ACTIVE", "DISABLED"):
        flash("Invalid account status.", "danger")
        return redirect(url_for("admin_users"))

    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute("""
                UPDATE APP_USERS
                SET ACCOUNT_STATUS = :status
                WHERE USER_ID = :user_id
            """, {
                "status": new_status,
                "user_id": user_id
            })

        connection.commit()

    flash("User account status updated.", "success")
    return redirect(url_for("admin_users"))

# ==========================================
# ROUTES
# ==========================================

@app.route("/routes")
@login_required
def routes_page():

    search = request.args.get("search", "").strip()

    try:
        routes = fetch_all("""
            SELECT r.SOURCE_ID, r.ROUTE_SHORT_NAME,
                   r.ROUTE_LONG_NAME, r.ROUTE_TYPE
            FROM ROUTES r
            WHERE LOWER(
                NVL(r.ROUTE_SHORT_NAME, '') || ' ' ||
                NVL(r.ROUTE_LONG_NAME, '')
            ) LIKE LOWER(:search)
            ORDER BY r.ROUTE_SHORT_NAME
            FETCH FIRST 100 ROWS ONLY
        """, {"search": f"%{search}%"})

        return render_template("routes.html", routes=routes, search=search)

    except Exception as e:
        return render_template(
            "routes.html", routes=[], search=search, error=str(e)
        )


# ==========================================
# BUS STOPS
# ==========================================

@app.route("/stops")
@login_required
def stops_page():

    search = request.args.get("search", "").strip()

    try:
        stops = fetch_all("""
            SELECT STOP_ID, STOP_NAME, STOP_LAT, STOP_LON
            FROM STOPS
            WHERE LOWER(
                NVL(STOP_NAME, '') || ' ' || NVL(STOP_ID, '')
            ) LIKE LOWER(:search)
            ORDER BY STOP_NAME
            FETCH FIRST 100 ROWS ONLY
        """, {"search": f"%{search}%"})

        return render_template("stops.html", stops=stops, search=search)

    except Exception as e:
        return render_template(
            "stops.html", stops=[], search=search, error=str(e)
        )


# ==========================================
# DELAY MONITORING
# ==========================================

@app.route("/delays")
@login_required
@roles_required("COMPANY", "ADMIN")
def delays_page():

    try:
        delays = fetch_all("""
            SELECT ROUTE_SHORT_NAME, STOP_NAME,
                   TO_CHAR(SERVICE_DATE, 'DD-MON-YYYY'),
                   SCHEDULED_ARRIVAL,
                   TO_CHAR(ACTUAL_ARRIVAL, 'DD-MON-YYYY HH:MI:SS AM'),
                   DELAY_MINUTES, RECORD_TYPE
            FROM V_TRIP_DELAYS
            ORDER BY SERVICE_DATE DESC
        """)

        return render_template("delays.html", delays=delays)

    except Exception as e:
        return render_template("delays.html", delays=[], error=str(e))


# ==========================================
# PASSENGERS
# ==========================================

@app.route("/passengers")
@login_required
@roles_required("COMPANY", "ADMIN")
def passengers_page():

    try:
        passengers = fetch_all("""
            SELECT ROUTE_SHORT_NAME, STOP_NAME,
                   TO_CHAR(COUNT_DATE, 'DD-MON-YYYY'),
                   PASSENGERS_ONBOARD, MAX_CAPACITY,
                   EXCESS_PASSENGERS, CAPACITY_STATUS, RECORD_TYPE
            FROM V_OVERCROWDING
            ORDER BY COUNT_DATE DESC
        """)

        return render_template("passengers.html", passengers=passengers)

    except Exception as e:
        return render_template(
            "passengers.html", passengers=[], error=str(e)
        )


# ==========================================
# ALERTS
# ==========================================

@app.route("/alerts")
@login_required
@roles_required("COMPANY", "ADMIN")
def alerts_page():

    try:
        alerts = fetch_all("""
            SELECT ALERT_ID, ALERT_TYPE, ALERT_MESSAGE,
                   SEVERITY, ALERT_STATUS,
                   TO_CHAR(CREATED_AT, 'DD-MON-YYYY HH:MI AM')
            FROM TRANSIT_ALERTS
            ORDER BY CREATED_AT DESC
        """)

        return render_template("alerts.html", alerts=alerts)

    except Exception as e:
        return render_template("alerts.html", alerts=[], error=str(e))


# ==========================================
# INTERACTIVE TRANSIT CHATBOT
# ==========================================

@app.route("/chatbot", methods=["GET", "POST"])
@login_required
def chatbot_page():

    answer = None
    question = ""

    if request.method == "POST":

        question = request.form.get("question", "").strip()

        if question:

            if len(question) > 500:
                answer = "Please keep your question below 500 characters."

            else:
                try:
                    enhanced_question = improve_chatbot_question(question)

                    with get_connection() as connection:
                        with connection.cursor() as cursor:

                            response = cursor.var(
                                oracledb.DB_TYPE_VARCHAR,
                                size=2000
                            )

                            cursor.execute("""
                                BEGIN
                                    SMART_TRANSIT_CHATBOT(
                                        :question,
                                        :user_type,
                                        :response
                                    );
                                END;
                            """, {
                                "question": enhanced_question,
                                "user_type": session.get("user_role", "PASSENGER"),
                                "response": response
                            })

                            answer = response.getvalue()
                            connection.commit()

                except Exception:
                    app.logger.exception("Chatbot processing failed")
                    answer = (
                        "Sorry, the Transit Assistant could not process "
                        "your question. Please try again."
                    )

    return render_template(
        "chatbot.html",
        answer=answer,
        question=question
    )


# ==========================================
# RUN APPLICATION
# ==========================================

if __name__ == "__main__":
    app.run(debug=True)
