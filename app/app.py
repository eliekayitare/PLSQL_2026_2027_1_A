"""Almanac Streamlit app (Option A): log in against the users table through pkg_users.login, then show only the pages the user's role allows. All rules stay in PL/SQL; run with: streamlit run app/app.py"""

import streamlit as st

import actions
import reports
from db import RuleError, login

st.set_page_config(page_title='Almanac', page_icon='🌾', layout='wide')

PAGES = [
    ('Prediction', 'VIEW_REPORTS', reports.prediction),
    ('Trend explorer', 'VIEW_REPORTS', reports.trends),
    ('Three findings', 'VIEW_REPORTS', reports.findings),
    ('Alerts', 'VIEW_REPORTS', actions.alerts),
    ('Ask Almanac', 'VIEW_REPORTS', actions.ask_page),
    ('Records', ('ADD_RECORD', 'UPDATE_RECORD', 'APPROVE_RECORD'), actions.records),
    ('User accounts', 'MANAGE_USERS', actions.users),
    ('History', ('UPDATE_RECORD', 'MANAGE_USERS'), actions.history),
]


def allowed(user, need):
    needs = (need,) if isinstance(need, str) else need
    return any(n in user['actions'] for n in needs)


def login_page():
    st.title('🌾 Almanac')
    st.write("Rwanda's crop and livestock production: trends, alerts and next year's forecast.")
    with st.form('login'):
        username = st.text_input('Username', placeholder='admin, analyst or leader')
        if st.form_submit_button('Log in', type='primary'):
            try:
                st.session_state.user = login(username)
                st.rerun()
            except RuleError as error:
                st.error(str(error), icon='⛔')


def main():
    user = st.session_state.get('user')
    if not user:
        login_page()
        return

    head, out = st.columns([5, 1])
    head.markdown(f"### 🌾 Almanac  \nLogged in as **{user['full_name']}** ({user['username']}) · role **{user['role']}**")
    if out.button('Log out'):
        del st.session_state['user']
        st.rerun()

    pages = [(name, page) for name, need, page in PAGES if allowed(user, need)]
    with st.sidebar:
        st.markdown(f"**{user['role'].replace('_', ' ').title()}**")
        choice = st.radio('Pages', [name for name, _ in pages], label_visibility='collapsed')
        st.caption('Allowed actions: ' + ', '.join(sorted(user['actions'])))
    page = dict(pages)[choice]
    if page in (reports.prediction, reports.trends, reports.findings):
        page()
    else:
        page(user)


main()
