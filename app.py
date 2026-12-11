import streamlit as st
import pandas as pd
import oracledb
from role_views import show_citizen_view, show_tech_view
from admin_views import show_officer_view, show_admin_view
from ai_helper import show_ai_assistant

st.set_page_config(page_title="Rwanda Water Infrastructure Watch", layout="wide")

st.markdown("""
<style>
    button[kind="primary"] {
        background-color: #1f77b4 !important;
        border-color: #1f77b4 !important;
        color: #ffffff !important;
    }
    button[kind="primary"]:hover {
        background-color: #155a8a !important;
        border-color: #155a8a !important;
    }
    button[data-baseweb="tab"][aria-selected="true"] p,
    button[data-baseweb="tab"]:hover p {
        color: #1f77b4 !important;
    }
    div[data-baseweb="tab-highlight"] {
        background-color: #1f77b4 !important;
    }
</style>
""", unsafe_allow_html=True)

DB_USER = "system"
DB_PASS = "a"
DB_DSN  = "localhost:1521/xe"

def get_conn():
    return oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN)

# Pop-up notification handler (runs right after login, registration, logout, or recording)
if "toast_msg" in st.session_state:
    st.toast(st.session_state.pop("toast_msg"), icon="✅")

@st.dialog("🚪 Confirm Logout")
def confirm_logout():
    st.warning("Are you sure you want to log out of your dashboard?")
    c_yes, c_no = st.columns(2)
    if c_yes.button("✅ Yes, Logout", type="primary", use_container_width=True):
        st.session_state.logged_in_user = None
        st.session_state["toast_msg"] = "Logged out successfully!"
        st.query_params["page"] = "login"
        st.rerun()
    if c_no.button("❌ Stay Logged In", use_container_width=True):
        st.rerun()

if "logged_in_user" not in st.session_state:
    st.session_state.logged_in_user = None

if st.session_state.logged_in_user is None:
    st.query_params["page"] = "login"
else:
    st.query_params["page"] = "dashboard"

# ==========================================================
# PAGE 1: AUTHENTICATED LOGIN & REGISTRATION (?page=login)
# ==========================================================
if st.query_params.get("page") == "login":
    st.markdown("<br>", unsafe_allow_html=True)
    _, col_card, _ = st.columns([1, 1.3, 1])

    with col_card:
        st.title("💧 Water Infrastructure Portal")
        st.caption("Select your account and enter your password to access your role dashboard.")

        tab_login, tab_reg = st.tabs(["🔐 Sign In", "📝 New Citizen Registration"])

        with tab_login:
            try:
                conn = get_conn()
                df_u = pd.read_sql("SELECT u.username, u.full_name, u.status, r.role_name FROM app_users u JOIN user_roles r ON u.role_id = r.role_id ORDER BY u.user_id", conn)
                conn.close()
                user_choices = {
                    f"{r['USERNAME']} — {r['FULL_NAME']} ({r['ROLE_NAME']} | {r['STATUS']})": r['USERNAME']
                    for _, r in df_u.iterrows()
                }
            except Exception:
                user_choices = {
                    "admin_alliance — Uwimbabazi Alliance (System Administrator)": "admin_alliance",
                    "citizen_jean — Jean Bosco (Community Member)": "citizen_jean",
                    "officer_grace — Grace Uwase (Maintenance Officer)": "officer_grace",
                    "officer_eric — Eric Mugabo (INACTIVE)": "officer_eric",
                    "tech_paul — Paul Niyonzima (Technician)": "tech_paul"
                }

            selected_option = st.selectbox(
                "Choose User Account:",
                list(user_choices.keys()),
                index=None,
                placeholder="Choose a user..."
            )
            password_input = st.text_input("Password", type="password", placeholder="Enter your password")

            if st.button("Login to Dashboard →", type="primary", use_container_width=True):
                if not selected_option:
                    st.warning("Please choose a user account first.")
                elif not password_input.strip():
                    st.warning("Please enter your password.")
                else:
                    chosen_username = user_choices[selected_option]
                    try:
                        conn = get_conn()
                        cur = conn.cursor()
                        out_id = cur.var(int)
                        out_name = cur.var(str)
                        out_role = cur.var(str)
                        cur.callproc("app_login_user", [chosen_username, password_input, out_id, out_name, out_role])
                        conn.close()

                        st.session_state.logged_in_user = {
                            "USER_ID": out_id.getvalue(),
                            "USERNAME": chosen_username,
                            "FULL_NAME": out_name.getvalue(),
                            "ROLE_NAME": out_role.getvalue(),
                            "STATUS": "ACTIVE"
                        }
                        st.session_state["toast_msg"] = f"Login successful! Welcome, {out_name.getvalue()}."
                        st.session_state["welcome_banner"] = f"✅ Login successful! Welcome back, **{out_name.getvalue()}** ({out_role.getvalue()})."
                        st.query_params["page"] = "dashboard"
                        st.rerun()
                    except oracledb.DatabaseError as e:
                        st.error(e.args[0].message.splitlines()[0])

        with tab_reg:
            new_full = st.text_input("Full Name", placeholder="e.g., Claudine Mukamana")
            new_user = st.text_input("Choose Username", placeholder="e.g., citizen_claudine")
            new_pass = st.text_input("Create Password", type="password", placeholder="Choose a strong password")

            if st.button("Create Account & Go to Dashboard →", type="primary", use_container_width=True):
                if not new_full.strip() or not new_user.strip() or not new_pass.strip():
                    st.warning("Please fill in your full name, username, and password.")
                else:
                    try:
                        conn = get_conn()
                        cur = conn.cursor()
                        out_id = cur.var(int)
                        cur.callproc("pkg_admin_ops.register_citizen", [new_user, new_full, new_pass, out_id])
                        conn.close()

                        st.session_state.logged_in_user = {
                            "USER_ID": out_id.getvalue(),
                            "USERNAME": new_user.strip().lower(),
                            "FULL_NAME": new_full.strip(),
                            "ROLE_NAME": "Community Member",
                            "STATUS": "ACTIVE"
                        }
                        st.session_state["toast_msg"] = f"Account '{new_user.strip()}' created & logged in!"
                        st.session_state["welcome_banner"] = f"✅ Registration & Login successful! Welcome, **{new_full.strip()}**."
                        st.query_params["page"] = "dashboard"
                        st.rerun()
                    except oracledb.DatabaseError as e:
                        st.error(e.args[0].message.splitlines()[0])
    st.stop()

# ==========================================================
# PAGE 2: ROLE DASHBOARD PAGE (?page=dashboard)
# ==========================================================
user_row = st.session_state.logged_in_user
role = user_row["ROLE_NAME"]

# Show one-time login success banner right at the top of the dashboard
if "welcome_banner" in st.session_state:
    st.success(st.session_state.pop("welcome_banner"))

top_title, top_user, top_btn = st.columns([2.5, 1.8, 0.7])
with top_title:
    st.title("💧 Water Infrastructure Dashboard")
with top_user:
    st.info(f"**{user_row['FULL_NAME']}** (`{role}`)")
with top_btn:
    st.write("")
    if st.button("🚪 Logout", use_container_width=True):
        confirm_logout()

st.divider()

if role == "Community Member":
    show_citizen_view(get_conn, user_row)
elif role == "Technician":
    show_tech_view(get_conn, user_row)
elif role == "Maintenance Officer":
    show_officer_view(get_conn, user_row)
elif role == "System Administrator":
    conn = get_conn()
    df_users = pd.read_sql("SELECT u.user_id, u.username, u.full_name, u.status, r.role_name FROM app_users u JOIN user_roles r ON u.role_id = r.role_id ORDER BY u.user_id", conn)
    conn.close()
    show_admin_view(get_conn, user_row, df_users)

show_ai_assistant()
