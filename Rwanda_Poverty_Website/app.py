



from flask import Flask, render_template, request
from datetime import datetime
from db import get_connection

app = Flask(__name__)


def get_rows(cursor, query):
    cursor.execute(query)
    return cursor.fetchall()


@app.route("/")
def home():
    return render_template("index.html")

@app.route("/assessment", methods=["GET", "POST"])
def assessment():
    message = None
    message_type = None

    if request.method == "POST":
        hhid = request.form.get("hhid", "").strip()
        user_id = request.form.get("user_id", "").strip()
        eligibility = request.form.get("eligibility", "").strip()
        notes = request.form.get("notes", "").strip()

        connection = None
        cursor = None

        try:
            connection = get_connection()
            cursor = connection.cursor()

            cursor.callproc(
                "PM_ASSESSMENT_PKG.RECORD_ASSESSMENT",
                [hhid, user_id, eligibility, notes]
            )

            connection.commit()

            message = "Assessment recorded successfully!"
            message_type = "success"

        except Exception as error:
            if connection:
                connection.rollback()

            message = str(error)
            message_type = "error"

        finally:
            if cursor:
                cursor.close()
            if connection:
                connection.close()

    return render_template(
        "assessment.html",
        message=message,
        message_type=message_type
    )


@app.route("/dashboard")
def dashboard():
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        # 1. Poverty category distribution
        poverty_rows = get_rows(cursor, """
            SELECT POVERTY_LEVEL, HOUSEHOLD_COUNT, PERCENTAGE
            FROM VW_POVERTY_CATEGORY_DISTRIBUTION
            ORDER BY POVERTY_CATEGORY
        """)

        # 2. Poor households by district
        district_rows = get_rows(cursor, """
            SELECT DISTRICT_NAME, PROVINCE_NAME, POOR_HOUSEHOLD_COUNT
            FROM VW_POOR_HH_BY_DISTRICT
            ORDER BY POOR_HOUSEHOLD_COUNT DESC
        """)

        # 3. Service barriers by district
        barrier_rows = get_rows(cursor, """
            SELECT DISTRICT_NAME, SERVICE_BARRIER_PERCENTAGE
            FROM VW_SERVICE_BARRIERS_BY_DISTRICT
            ORDER BY SERVICE_BARRIER_PERCENTAGE DESC
        """)

        # 4. Social assistance coverage by district
        coverage_rows = get_rows(cursor, """
            SELECT DISTRICT_NAME, ASSISTANCE_COVERAGE_PERCENTAGE
            FROM VW_SOCIAL_ASSISTANCE_COVERAGE
            ORDER BY ASSISTANCE_COVERAGE_PERCENTAGE DESC
        """)

        # 5. Poverty-associated factors
        factor_rows = get_rows(cursor, """
            SELECT FACTOR_NAME, CORRELATION_VALUE
            FROM VW_POVERTY_ASSOCIATED_FACTORS
            ORDER BY FACTOR_CODE
        """)

        # 6. District support priorities
        priority_rows = get_rows(cursor, """
            SELECT DISTRICT_NAME, PRIORITY_SCORE
            FROM VW_DISTRICT_SUPPORT_PRIORITIES
            ORDER BY PRIORITY_SCORE DESC
        """)

        # 7. Annual social-support demand
        annual_rows = get_rows(cursor, """
            SELECT SUPPORT_YEAR,
                   SUM(SUPPORT_HOUSEHOLDS) AS TOTAL_HOUSEHOLDS
            FROM VW_ANNUAL_SUPPORT_DEMAND
            GROUP BY SUPPORT_YEAR
            ORDER BY SUPPORT_YEAR
        """)

        # 8. Prediction model accuracy
        metric_rows = get_rows(cursor, """
            SELECT METHOD_NAME, MAE, RMSE
            FROM VW_SUPPORT_DEMAND_MODEL_METRICS
            ORDER BY MAE
        """)

        # 9. Actual vs forecast for 2025
        forecast_rows = get_rows(cursor, """
            SELECT DISTRICT_NAME,
                   ACTUAL_HOUSEHOLDS_2024,
                   MOVING_AVERAGE_FORECAST,
                   LINEAR_TREND_FORECAST,
                   PREDICTED_SUPPORT_HOUSEHOLDS
            FROM VW_SUPPORT_DEMAND_FORECAST_2025
            ORDER BY PREDICTED_SUPPORT_HOUSEHOLDS DESC
        """)

        # 10. Prediction test results by year
        prediction_rows = get_rows(cursor, """
            SELECT FORECAST_YEAR,
                   SUM(ACTUAL_HOUSEHOLDS),
                   SUM(MOVING_AVERAGE_FORECAST),
                   SUM(LINEAR_TREND_FORECAST)
            FROM VW_SUPPORT_DEMAND_PREDICTIONS
            GROUP BY FORECAST_YEAR
            ORDER BY FORECAST_YEAR
        """)

        def number(value):
            return float(value) if value is not None else 0

        # Prepare all charts
        charts = {
            "poverty": {
                "title": "Poverty Category Distribution",
                "type": "doughnut",
                "labels": [str(r[0]) for r in poverty_rows],
                "datasets": [{
                    "label": "Households",
                    "data": [number(r[1]) for r in poverty_rows],
                    "backgroundColor": ["#bd5656", "#d9a441", "#174c35"]
                }]
            },

            "district": {
                "title": "Poor Households by District",
                "type": "bar",
                "horizontal": True,
                "labels": [str(r[0]) for r in district_rows],
                "datasets": [{
                    "label": "Poor Households",
                    "data": [number(r[2]) for r in district_rows],
                    "backgroundColor": "#d9a441"
                }]
            },

            "barriers": {
                "title": "Service Barriers by District",
                "type": "bar",
                "horizontal": True,
                "labels": [str(r[0]) for r in barrier_rows],
                "datasets": [{
                    "label": "Service Barriers (%)",
                    "data": [number(r[1]) for r in barrier_rows],
                    "backgroundColor": "#bd5656"
                }]
            },

            "coverage": {
                "title": "Social Assistance Coverage by District",
                "type": "bar",
                "horizontal": True,
                "labels": [str(r[0]) for r in coverage_rows],
                "datasets": [{
                    "label": "Coverage (%)",
                    "data": [number(r[1]) for r in coverage_rows],
                    "backgroundColor": "#397c61"
                }]
            },

            "factors": {
                "title": "Factors Associated with Poverty",
                "type": "bar",
                "labels": [str(r[0]) for r in factor_rows],
                "datasets": [{
                    "label": "Correlation",
                    "data": [number(r[1]) for r in factor_rows],
                    "backgroundColor": "#527ca8"
                }]
            },

            "priorities": {
                "title": "District Support Priority Scores",
                "type": "bar",
                "horizontal": True,
                "labels": [str(r[0]) for r in priority_rows],
                "datasets": [{
                    "label": "Priority Score",
                    "data": [number(r[1]) for r in priority_rows],
                    "backgroundColor": "#174c35"
                }]
            },

            "annual": {
                "title": "Annual Social-Support Demand (2008–2024)",
                "type": "line",
                "labels": [str(r[0]) for r in annual_rows],
                "datasets": [{
                    "label": "Recorded Support Households",
                    "data": [number(r[1]) for r in annual_rows],
                    "borderColor": "#174c35",
                    "backgroundColor": "#174c35",
                    "tension": 0.25
                }]
            },

            "metrics": {
                "title": "Prediction Model Accuracy (Lower is Better)",
                "type": "bar",
                "labels": [str(r[0]) for r in metric_rows],
                "datasets": [
                    {
                        "label": "MAE",
                        "data": [number(r[1]) for r in metric_rows],
                        "backgroundColor": "#d9a441"
                    },
                    {
                        "label": "RMSE",
                        "data": [number(r[2]) for r in metric_rows],
                        "backgroundColor": "#527ca8"
                    }
                ]
            },

            "forecast": {
                "title": "2024 Actual vs 2025 Predicted Support",
                "type": "bar",
                "horizontal": True,
                "labels": [str(r[0]) for r in forecast_rows],
                "datasets": [
                    {
                        "label": "Actual 2024",
                        "data": [number(r[1]) for r in forecast_rows],
                        "backgroundColor": "#527ca8"
                    },
                    {
                        "label": "Predicted 2025",
                        "data": [number(r[4]) for r in forecast_rows],
                        "backgroundColor": "#397c61"
                    }
                ]
            },

            "prediction_test": {
                "title": "Actual vs Model Predictions (2021–2024)",
                "type": "line",
                "labels": [str(r[0]) for r in prediction_rows],
                "datasets": [
                    {
                        "label": "Actual",
                        "data": [number(r[1]) for r in prediction_rows],
                        "borderColor": "#174c35",
                        "tension": 0.2
                    },
                    {
                        "label": "Moving Average",
                        "data": [number(r[2]) for r in prediction_rows],
                        "borderColor": "#d9a441",
                        "tension": 0.2
                    },
                    {
                        "label": "Linear Trend",
                        "data": [number(r[3]) for r in prediction_rows],
                        "borderColor": "#527ca8",
                        "tension": 0.2
                    }
                ]
            }
        }

        return render_template(
            "dashboard.html",
            charts=charts,
            poverty_total=sum(number(r[1]) for r in poverty_rows),
            district_total=len(district_rows),
            forecast_total=sum(number(r[4]) for r in forecast_rows),
            error=None
        )

    except Exception as error:
        return render_template(
            "dashboard.html",
            charts={},
            poverty_total=0,
            district_total=0,
            forecast_total=0,
            error=str(error)
        )

    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.close()


def read_dbms_output(cursor):
    """Read messages printed by PL/SQL using DBMS_OUTPUT."""
    lines = cursor.arrayvar(str, 1000, 32767)
    count = cursor.var(int)
    count.setvalue(0, 1000)

    cursor.callproc("DBMS_OUTPUT.GET_LINES", [lines, count])

    return "\n".join(
        line for line in lines.getvalue()[:count.getvalue()]
        if line
    )


@app.route("/operations", methods=["GET", "POST"])
def operations():
    message = None
    message_type = None

    if request.method == "POST":
        action = request.form.get("action", "")
        user_id = request.form.get("user_id", "").strip()

        print("DEBUG - Received user ID:", repr(user_id))

        connection = None
        cursor = None

        try:
            if not user_id:
                raise ValueError("Application User ID is required.")

            connection = get_connection()
            cursor = connection.cursor()

            cursor.callproc("DBMS_OUTPUT.ENABLE", [None])

            # Read form fields
            hhid = request.form.get("hhid", "").strip()
            print("DEBUG - Received household ID:", repr(hhid))
            district_id = request.form.get("district_id", "")
            pid = request.form.get("pid", "")
            sex = request.form.get("sex", "")
            age = request.form.get("age", "")
            relation = request.form.get("relation", "")
            poverty_category = request.form.get("poverty_category", "")
            quintile = request.form.get("quintile", "")
            eligibility = request.form.get("eligibility", "")
            notes = request.form.get("notes", "").strip()
            assessment_id = request.form.get("assessment_id", "")
            assistance_type_id = request.form.get("assistance_type_id", "")
            date_provided = request.form.get("date_provided", "")
            amount = request.form.get("amount", "")
            assistance_id = request.form.get("assistance_id", "")
            new_status = request.form.get("new_status", "")

            def num(value):
                return float(value) if value.strip() else None

            def whole_num(value):
                return int(value) if value.strip() else None

            # HOUSEHOLD PROCEDURES
            if action == "register_household":
                cursor.callproc(
                    "PM_HOUSEHOLD_PKG.REGISTER_HOUSEHOLD",
                    [
                        hhid,
                        whole_num(district_id),
                        whole_num(pid),
                        whole_num(sex),
                        whole_num(age),
                        whole_num(relation),
                        whole_num(poverty_category),
                        whole_num(quintile),
                        user_id
                    ]
                )

            elif action == "register_member":
                cursor.callproc(
                    "PM_HOUSEHOLD_PKG.REGISTER_MEMBER",
                    [
                        hhid,
                        whole_num(pid),
                        whole_num(sex),
                        whole_num(age),
                        whole_num(relation),
                        user_id
                    ]
                )

            elif action == "display_household":
                cursor.callproc(
                    "PM_HOUSEHOLD_PKG.DISPLAY_HOUSEHOLD",
                    [hhid, user_id]
                )

            # ASSESSMENT PROCEDURES
            elif action == "record_assessment":
                cursor.callproc(
                    "PM_ASSESSMENT_PKG.RECORD_ASSESSMENT",
                    [hhid, user_id, eligibility, notes or None]
                )

            elif action == "check_assessment":
                cursor.callproc(
                    "PM_ASSESSMENT_PKG.CHECK_ASSESSMENT",
                    [hhid, user_id]
                )

            elif action == "display_assessment":
                cursor.callproc(
                    "PM_ASSESSMENT_PKG.DISPLAY_ASSESSMENT",
                    [hhid, user_id]
                )

            # SOCIAL ASSISTANCE PROCEDURES
            elif action == "register_assistance":
                if not date_provided:
                    raise ValueError("Date provided is required.")

                date_value = datetime.strptime(
                    date_provided, "%Y-%m-%d"
                )

                cursor.callproc(
                    "PM_ASSISTANCE_PKG.REGISTER_ASSISTANCE",
                    [
                        hhid,
                        whole_num(assessment_id),
                        whole_num(assistance_type_id),
                        date_value,
                        user_id,
                        num(amount),
                        notes or None
                    ]
                )

            elif action == "display_assistance":
                cursor.callproc(
                    "PM_ASSISTANCE_PKG.DISPLAY_ASSISTANCE",
                    [hhid, user_id]
                )

            elif action == "update_assistance_status":
                cursor.callproc(
                    "PM_ASSISTANCE_PKG.UPDATE_ASSISTANCE_STATUS",
                    [
                        whole_num(assistance_id),
                        new_status,
                        user_id,
                        notes or None
                    ]
                )

            # REPORT PROCEDURES
            elif action == "registered_households":
                cursor.callproc(
                    "PM_REPORT_PKG.REGISTERED_HOUSEHOLDS",
                    [user_id]
                )

            elif action == "poverty_category_summary":
                cursor.callproc(
                    "PM_REPORT_PKG.POVERTY_CATEGORY_SUMMARY",
                    [user_id]
                )

            elif action == "assessment_summary":
                cursor.callproc(
                    "PM_REPORT_PKG.ASSESSMENT_SUMMARY",
                    [user_id]
                )

            elif action == "assistance_summary":
                cursor.callproc(
                    "PM_REPORT_PKG.ASSISTANCE_SUMMARY",
                    [user_id]
                )

            elif action == "assistance_by_district_type":
                cursor.callproc(
                    "PM_REPORT_PKG.ASSISTANCE_BY_DISTRICT_TYPE",
                    [user_id]
                )

            elif action == "display_activity_history":
                cursor.callproc(
                    "PM_REPORT_PKG.DISPLAY_ACTIVITY_HISTORY",
                    [user_id]
                )

            elif action == "run_prediction":
                cursor.callproc(
                    "PM_REPORT_PKG.RUN_PREDICTION",
                    [user_id]
                )

            else:
                raise ValueError("Please select a valid operation.")

            # Read output printed by the PL/SQL procedure
            output = read_dbms_output(cursor)

            connection.commit()

            message = output or "Operation completed successfully."
            message_type = "success"

        except Exception as error:
            if connection:
                connection.rollback()

            message = str(error)
            message_type = "error"

        finally:
            if cursor:
                cursor.close()
            if connection:
                connection.close()

    return render_template(
        "operations.html",
        message=message,
        message_type=message_type
    )

if __name__ == "__main__":
    app.run(debug=True)
