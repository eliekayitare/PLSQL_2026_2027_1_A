import sys
import os
import datetime as dt
import pandas as pd
import streamlit as st
import oracledb

sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "notebooks")))
from analysis_ml import (
    APP_USER,
    APP_PASSWORD,
    connect_db,
    fetch_df,
    ask_system,
    run_predictions,
)

st.set_page_config(
    page_title="Clinic Appointment No-Show System",
    layout="wide",
)

st.title("Clinic Appointment No-Show Management System")
st.caption("Option A Web Interface - Business rules, security, triggers & audit logs enforced in Oracle PL/SQL")


def format_ora_error(err: Exception) -> str:
    return str(err).splitlines()[0]


@st.cache_data(ttl=15)
def load_lookup_data():
    with connect_db(APP_USER, APP_PASSWORD) as conn:
        users = fetch_df(
            conn,
            """
            SELECT u.user_id, u.full_name, r.role_name, u.status
            FROM users u
            JOIN roles r ON u.role_id = r.role_id
            WHERE u.email <> 'system.etl@clinic.local'
            ORDER BY u.user_id
            """,
        )
        doctors = fetch_df(
            conn,
            """
            SELECT d.doctor_id, u.full_name AS doctor_name, dep.department_name, d.status
            FROM doctors d
            JOIN users u ON d.user_id = u.user_id
            JOIN departments dep ON d.department_id = dep.department_id
            ORDER BY d.doctor_id
            """,
        )
        patients = fetch_df(
            conn,
            """
            SELECT patient_id, user_id, gender, age, no_show_count, restriction_status
            FROM patients
            ORDER BY CASE WHEN user_id IS NOT NULL THEN 0 ELSE 1 END, patient_id
            FETCH FIRST 30 ROWS ONLY
            """,
        )
    return users, doctors, patients


try:
    users_df, doctors_df, patients_df = load_lookup_data()
except Exception as exc:
    st.error(f"Database connection failed: {exc}")
    st.stop()

st.sidebar.header("Session Actor")
user_map = {
    f"ID {r.USER_ID} | {r.FULL_NAME} ({r.ROLE_NAME} - {r.STATUS})": int(r.USER_ID)
    for r in users_df.itertuples()
}
selected_actor = st.sidebar.selectbox("Acting User", list(user_map.keys()), key="actor_select")
actor_user_id = user_map[selected_actor]

if st.sidebar.button("Refresh Cached Lists", key="refresh_btn"):
    st.cache_data.clear()
    st.rerun()

tab_appt, tab_analytics, tab_ai, tab_admin = st.tabs(
    [
        "1. Appointments (Rules & Security)",
        "2. Charts, Alerts & Predictions",
        "3. Ask Your System (Read-Only AI)",
        "4. Live Rules & Audit History",
    ]
)

with tab_appt:
    col_left, col_right = st.columns(2)
    with col_left:
        st.subheader("Book New Appointment")
        pat_map = {
            f"Patient {r.PATIENT_ID} (Age {r.AGE}, {r.GENDER} | No-shows: {r.NO_SHOW_COUNT} | {r.RESTRICTION_STATUS})": int(r.PATIENT_ID)
            for r in patients_df.itertuples()
        }
        doc_map = {
            f"Doctor {r.DOCTOR_ID} - {r.DOCTOR_NAME} ({r.DEPARTMENT_NAME})": int(r.DOCTOR_ID)
            for r in doctors_df.itertuples()
        }
        sel_pat = st.selectbox("Select Patient", list(pat_map.keys()), key="pat_select")
        sel_doc = st.selectbox("Select Doctor", list(doc_map.keys()), key="doc_select")
        appt_date = st.date_input("Appointment Date", value=dt.date.today() + dt.timedelta(days=3), key="appt_date_input")
        sms_received = st.selectbox("SMS Reminder Sent", options=[1, 0], format_func=lambda v: "1 - Yes" if v == 1 else "0 - No", key="sms_select")

        if st.button("Book Appointment", type="primary", key="book_btn"):
            try:
                with connect_db(APP_USER, APP_PASSWORD) as conn:
                    with conn.cursor() as cur:
                        new_appt_id = cur.var(oracledb.NUMBER)
                        cur.callproc(
                            "pkg_appointments.book_appointment",
                            [actor_user_id, pat_map[sel_pat], doc_map[sel_doc], appt_date, new_appt_id, sms_received],
                        )
                    conn.commit()
                st.cache_data.clear()
                st.success(f"Appointment created! New Appointment ID: {int(new_appt_id.getvalue())}")
            except oracledb.DatabaseError as e:
                st.error(format_ora_error(e))

    with col_right:
        st.subheader("Manage Appointment Status")
        appt_id_input = st.number_input("Appointment ID", min_value=1, step=1, key="appt_id_num")
        action = st.radio("Choose Action", ["Cancel Appointment", "Mark No-Show", "Complete Appointment"], horizontal=True, key="action_radio")

        if st.button("Run Procedure", key="run_proc_btn"):
            proc_lookup = {
                "Cancel Appointment": "pkg_appointments.cancel_appointment",
                "Mark No-Show": "pkg_appointments.mark_noshow",
                "Complete Appointment": "pkg_appointments.complete_appointment",
            }
            try:
                with connect_db(APP_USER, APP_PASSWORD) as conn:
                    with conn.cursor() as cur:
                        cur.callproc(proc_lookup[action], [actor_user_id, int(appt_id_input)])
                    conn.commit()
                st.cache_data.clear()
                st.success(f"{action} completed for Appointment ID {int(appt_id_input)}.")
            except oracledb.DatabaseError as e:
                st.error(format_ora_error(e))

    st.divider()
    st.subheader("Recent Live Appointments (Non-Historical)")
    with connect_db(APP_USER, APP_PASSWORD) as conn:
        live_appts = fetch_df(
            conn,
            """
            SELECT appointment_id, patient_id, doctor_id,
                   scheduled_date, appointment_date, lead_time_days,
                   sms_received, status, cancelled_at
            FROM appointments
            WHERE kaggle_appt_ref IS NULL
            ORDER BY appointment_id DESC
            FETCH FIRST 20 ROWS ONLY
            """,
        )
    st.dataframe(live_appts, use_container_width=True)

with tab_analytics:
    if st.button("Re-run 2-Model Prediction Comparison", key="rerun_ml_btn"):
        try:
            summary_df = run_predictions()
            st.success("Updated NOSHOW_PREDICTIONS using Moving Average vs. Linear Regression.")
            st.dataframe(summary_df, use_container_width=True)
        except Exception as exc:
            st.error(str(exc))

    with connect_db(APP_USER, APP_PASSWORD) as conn:
        df_lead = fetch_df(conn, "SELECT * FROM vw_noshow_by_leadtime")
        df_sms = fetch_df(conn, "SELECT * FROM vw_sms_impact_by_age")
        df_hot = fetch_df(conn, "SELECT * FROM vw_neighborhood_hotspots FETCH FIRST 10 ROWS ONLY")
        df_comp = fetch_df(conn, "SELECT * FROM vw_model_comparison")
        df_alerts = fetch_df(conn, "SELECT * FROM appointment_alerts ORDER BY alert_id DESC FETCH FIRST 20 ROWS ONLY")

    c1, c2 = st.columns(2)
    with c1:
        st.subheader("No-Show Rate (%) by Lead-Time Bucket")
        if not df_lead.empty:
            st.bar_chart(df_lead.set_index("LEAD_TIME_BUCKET")["NOSHOW_RATE_PCT"])
        st.dataframe(df_lead, use_container_width=True)

    with c2:
        st.subheader("SMS Reminder Impact by Age Group")
        if not df_sms.empty:
            piv = df_sms.pivot(index="AGE_GROUP", columns="SMS_STATUS", values="NOSHOW_RATE_PCT")
            st.bar_chart(piv)
        st.dataframe(df_sms, use_container_width=True)

    c3, c4 = st.columns(2)
    with c3:
        st.subheader("Top Neighborhood Hotspots")
        st.dataframe(df_hot, use_container_width=True)
    with c4:
        st.subheader("Prediction Model Comparison (VW_MODEL_COMPARISON)")
        st.dataframe(df_comp, use_container_width=True)

    st.subheader("Automated Trigger Alerts (APPOINTMENT_ALERTS)")
    st.dataframe(df_alerts, use_container_width=True)

with tab_ai:
    st.subheader("Ask Your System About Clinic No-Show Data")
    st.caption("Connected strictly as clinic_ai_reader (SELECT access on views only).")
    use_ollama = st.checkbox("Use Local Ollama Model (Uncheck to inspect raw view JSON)", value=True, key="ollama_chk")
    question = st.text_input("Ask a question:", placeholder="e.g., Compare the no-show rate for same-day vs over 30 days lead time.", key="ai_question_input")

    if st.button("Ask System", key="ask_ai_btn") and question.strip():
        try:
            answer = ask_system(question, use_ollama=use_ollama)
            st.markdown("### Answer")
            if use_ollama:
                st.write(answer)
            else:
                st.code(answer, language="json")
        except Exception as exc:
            st.error(f"AI Query Error: {exc}")

with tab_admin:
    st.subheader("Live Business Rule Configuration")
    with connect_db(APP_USER, APP_PASSWORD) as conn:
        df_rules = fetch_df(conn, "SELECT * FROM business_rules ORDER BY rule_code")
    st.dataframe(df_rules, use_container_width=True)

    if not df_rules.empty:
        col_r1, col_r2 = st.columns(2)
        with col_r1:
            sel_rule = st.selectbox("Rule Code to Update", df_rules["RULE_CODE"].tolist(), key="rule_code_select")
        with col_r2:
            new_val = st.number_input("New Numeric Value", value=2.0, step=1.0, key="rule_val_input")

        if st.button("Update Rule via PKG_RULES.SET_RULE", key="update_rule_btn"):
            try:
                with connect_db(APP_USER, APP_PASSWORD) as conn:
                    with conn.cursor() as cur:
                        cur.callproc("pkg_rules.set_rule", [actor_user_id, sel_rule, float(new_val)])
                    conn.commit()
                st.cache_data.clear()
                st.success(f"Updated {sel_rule} to {new_val}!")
                st.rerun()
            except oracledb.DatabaseError as e:
                st.error(format_ora_error(e))

        st.divider()
    st.subheader("Audit Trail (AUDIT_LOGS)")
    with connect_db(APP_USER, APP_PASSWORD) as conn:
        df_audit = fetch_df(conn, "SELECT * FROM audit_logs ORDER BY audit_id DESC FETCH FIRST 25 ROWS ONLY")
    st.dataframe(df_audit, use_container_width=True)

