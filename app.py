import streamlit as st
import oracledb

st.set_page_config(page_title="Water Infrastructure Watch", layout="wide")

st.caption("http://localhost:8501  |  Smart Water Infrastructure Watch  |  Connected to Oracle PL/SQL (pkg_water_ops)")
st.title("Submit a Water Facility Fault Report")

col_form, col_msg = st.columns([1.3, 1])

with col_form:
    user_choice = st.selectbox(
        "Logged in as (User)",
        [
            "2 - citizen_jean (COMMUNITY MEMBER - ACTIVE)",
            "4 - officer_eric (MAINTENANCE OFFICER - INACTIVE)",
            "3 - officer_grace (MAINTENANCE OFFICER - ACTIVE)"
        ]
    )
    user_id = int(user_choice.split(" - ")[0])

    facility_id = st.number_input("Water Facility ID", min_value=1, max_value=3000, value=1, step=1)
    fault_choice = st.selectbox(
        "Fault Type",
        [
            "1 - Broken Pump Handle",
            "2 - Burst Main Pipe",
            "3 - Leaking Storage Tank",
            "4 - Dry Borehole / Low Yield"
        ]
    )
    fault_type_id = int(fault_choice.split(" - ")[0])

    severity = st.number_input("Severity (1 to 5)", min_value=1, max_value=10, value=9, step=1)
    description = st.text_input("Fault Description", value="Main pump handle broken")

    submit_btn = st.button("Submit Fault Report", type="primary")

with col_msg:
    st.write("")
    st.write("")
    if submit_btn:
        try:
            conn = oracledb.connect(user="system", password="a", dsn="localhost:1521/xe")
            cur = conn.cursor()
            cur.callproc("pkg_water_ops.submit_fault", [user_id, facility_id, fault_type_id, severity, description])
            conn.close()
            st.success(f"Success: Fault report submitted by User {user_id} via pkg_water_ops.submit_fault!")
        except oracledb.DatabaseError as e:
            error_obj, = e.args
            clean_msg = error_obj.message.splitlines()[0]
            st.error(clean_msg)
