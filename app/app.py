"""Almanac Streamlit app (Option A): log in against the users table through pkg_users.login, then show only the pages the user's role allows. All rules stay in PL/SQL; run with: streamlit run app/app.py"""

import streamlit as st

import actions
import reports
from db import RuleError, login
from ui import apply_style

st.set_page_config(page_title='Almanac', page_icon='🌾', layout='wide')
apply_style()

PAGES = [
    ('Prediction', 'VIEW_REPORTS', reports.prediction),
    ('Trend explorer', 'VIEW_REPORTS', reports.trends),
    ('Three findings', 'VIEW_REPORTS', reports.findings),
    ('Alerts', 'VIEW_REPORTS', actions.alerts),
    ('Ask Alma', 'VIEW_REPORTS', actions.ask_page),
    ('Records', ('ADD_RECORD', 'UPDATE_RECORD', 'APPROVE_RECORD'), actions.records),
    ('User accounts', 'MANAGE_USERS', actions.users),
    ('Change history', ('UPDATE_RECORD', 'MANAGE_USERS'), actions.history),
]

CAN = {'VIEW_REPORTS': 'view reports, alerts and forecasts', 'ADD_RECORD': 'add records',
       'UPDATE_RECORD': 'correct records', 'APPROVE_RECORD': 'approve records', 'CLOSE_ALERT': 'close alerts',
       'SET_THRESHOLD': 'change alert settings', 'MANAGE_USERS': 'manage user accounts',
       'RUN_LOAD': 'load FAOSTAT data', 'SAVE_FORECAST': 'save forecasts'}


def allowed(user, need):
    needs = (need,) if isinstance(need, str) else need
    return any(n in user['actions'] for n in needs)


def login_page():
    st.markdown('<p class="page-title">🌾 Almanac</p><p class="page-intro">Rwanda\'s crop and livestock production: '
                'trends, alerts and next year\'s forecast, for MINAGRI, RAB and cooperatives.</p>',
                unsafe_allow_html=True)
    with st.form('login'):
        username = st.text_input('Username')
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

    head, out = st.columns([6, 1])
    role = user['role'].replace('_', ' ').title()
    head.markdown(f'<span class="who">🌾 <b>Almanac</b> &nbsp;·&nbsp; {user["full_name"]} ({user["username"]}) '
                  f'&nbsp;<span class="pill blue">{role}</span></span>', unsafe_allow_html=True)
    if out.button('Log out'):
        st.session_state.clear()
        st.rerun()

    pages = [(name, page) for name, need, page in PAGES if allowed(user, need)]
    with st.sidebar:
        st.markdown(f'**{role}**')
        choice = st.radio('Pages', [name for name, _ in pages], label_visibility='collapsed')
        st.caption('You can ' + ', '.join(CAN[a] for a in sorted(user['actions']) if a in CAN) + '.')
    page = dict(pages)[choice]
    if page in (reports.prediction, reports.trends, reports.findings):
        page()
    else:
        page(user)


main()
