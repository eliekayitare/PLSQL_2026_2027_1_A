"""Action pages of the app: records, alerts and thresholds, user accounts, history and the ask box. Every change goes through a PL/SQL package, which checks the rules and the user's role."""

import streamlit as st

import ask as asker
from db import RuleError, call, read


def show_result(action):
    try:
        message = action()
    except RuleError as error:
        st.error(str(error), icon='⛔')
        return False
    st.success(message, icon='✅')
    return True


def number(label, key, value=None):
    value = None if value is None or value != value else float(value)
    return st.number_input(label, value=value, step=1.0, format='%.2f', key=key)


def records(user):
    st.header('Production records')
    tabs = [t for t, need in [('Add a record', 'ADD_RECORD'), ('Change a record', 'UPDATE_RECORD'),
                              ('Approve records', 'APPROVE_RECORD')] if need in user['actions']]
    items = read("""SELECT item_id, item_name, item_type, main_unit FROM items
                    WHERE is_total = 'N' ORDER BY item_name""")
    labels = {r.item_id: f'{r.item_name} ({r.item_type.replace("_", " ").lower()})' for r in items.itertuples()}
    types = dict(zip(items.item_id, items.item_type))

    for tab, name in zip(st.tabs(tabs), tabs):
        with tab:
            if name == 'Add a record':
                add_record(user, labels, types)
            elif name == 'Change a record':
                change_record(user, labels, types)
            else:
                approve_records(user)


def value_inputs(item_type, prefix, current=None):
    current = current or {}
    area = production = stocks = None
    if item_type == 'CROP':
        area = number('Area harvested (ha)', f'{prefix}_area', current.get('area_harvested'))
        production = number('Production (t)', f'{prefix}_prod', current.get('production'))
    elif item_type == 'LIVE_ANIMAL':
        stocks = number('Number of animals', f'{prefix}_stocks', current.get('stocks'))
    else:
        production = number('Production (t)', f'{prefix}_prod', current.get('production'))
    return area, production, stocks


def alerts_for(record_id):
    found = read("""SELECT alert_type, measure, compared_value, current_value, drop_pct
                    FROM alerts WHERE record_id = :r AND status = 'OPEN'""", r=record_id)
    for a in found.itertuples():
        what = 'the previous year' if a.alert_type == 'YEARLY_DROP' else 'the forecast'
        st.warning(f'The alert trigger created a {a.alert_type} alert: {a.measure.lower()} is {a.drop_pct:.1f}% below '
                   f'{what} ({a.current_value:,.2f} against {a.compared_value:,.2f}).', icon='⚠️')


def saved_summary(record_id):
    r = read("""SELECT record_id, year, area_harvested, production, yield, stocks, status
                FROM production_records WHERE record_id = :r""", r=record_id)
    st.dataframe(r, hide_index=True)
    alerts_for(record_id)


def add_record(user, labels, types):
    item_id = st.selectbox('Item', list(labels), format_func=labels.get, key='add_item')
    year = st.number_input('Year', min_value=1900, max_value=2200, value=2025, step=1, key='add_year')
    area, production, stocks = value_inputs(types[item_id], 'add')
    if st.button('Save record', type='primary', key='add_save'):
        result = {}

        def save():
            result['id'] = call('pkg_records.add_record', user['user_id'], int(item_id), int(year),
                                area, production, stocks, out=(int,))
            return f'Record {result["id"]} saved by pkg_records.add_record. Its status is set by the status trigger.'

        if show_result(save):
            saved_summary(result['id'])


def change_record(user, labels, types):
    item_id = st.selectbox('Item', list(labels), format_func=labels.get, key='upd_item')
    years = read('SELECT year FROM production_records WHERE item_id = :i ORDER BY year DESC', i=int(item_id)).year
    if years.empty:
        st.info('This item has no records yet.')
        return
    year = st.selectbox('Year', years.tolist(), key='upd_year')
    current = read("""SELECT record_id, area_harvested, production, yield, stocks, status FROM production_records
                      WHERE item_id = :i AND year = :y""", i=int(item_id), y=int(year)).iloc[0]
    st.caption(f'Record {int(current.record_id)}, status {current.status}')
    area, production, stocks = value_inputs(types[item_id], f'upd_{item_id}_{year}', current.to_dict())
    if st.button('Save changes', type='primary', key='upd_save'):
        record_id = int(current.record_id)
        if show_result(lambda: call('pkg_records.update_record', user['user_id'], record_id, area, production, stocks)
                       or f'Record {record_id} changed by pkg_records.update_record. It goes back to review.'):
            saved_summary(record_id)


def approve_records(user):
    waiting = read("""SELECT p.record_id, i.item_name, p.year, p.area_harvested, p.production, p.yield, p.stocks, p.status
                      FROM production_records p JOIN items i ON i.item_id = p.item_id
                      WHERE p.status IN ('PENDING_REVIEW', 'NEEDS_REVIEW')
                      ORDER BY CASE p.status WHEN 'NEEDS_REVIEW' THEN 0 ELSE 1 END, p.year DESC, i.item_name
                      FETCH FIRST 300 ROWS ONLY""")
    st.write('Records waiting for approval (NEEDS_REVIEW first: their yield jumped more than 3 times):')
    st.dataframe(waiting, hide_index=True, height=260)
    if waiting.empty:
        return
    record_id = st.selectbox('Record to approve', waiting.record_id.tolist(), key='appr_id',
                             format_func=lambda r: '{} - {} {} ({})'.format(
                                 r, *waiting.loc[waiting.record_id == r, ['item_name', 'year', 'status']].iloc[0]))
    if st.button('Approve', type='primary', key='appr_save'):
        show_result(lambda: call('pkg_records.approve_record', user['user_id'], int(record_id))
                    or f'Record {record_id} approved by pkg_records.approve_record.')


def alerts(user):
    st.header('Alerts')
    counts = read('SELECT status, COUNT(*) AS n FROM alerts GROUP BY status')
    count = dict(zip(counts.status, counts.n))
    settings = read("""SELECT drop_threshold_pct, forecast_gap_pct FROM alert_settings
                       ORDER BY setting_id DESC FETCH FIRST 1 ROW ONLY""").iloc[0]
    c1, c2, c3, c4 = st.columns(4)
    c1.metric('Open alerts', f'{count.get("OPEN", 0):,}')
    c2.metric('Closed alerts', f'{count.get("CLOSED", 0):,}')
    c3.metric('Yearly drop threshold', f'{settings.drop_threshold_pct:g}%')
    c4.metric('Below-forecast gap', f'{settings.forecast_gap_pct:g}%')

    f1, f2, f3 = st.columns(3)
    status = f1.selectbox('Status', ['OPEN', 'CLOSED', 'All'])
    kind = f2.selectbox('Type', ['All', 'YEARLY_DROP', 'BELOW_FORECAST'])
    search = f3.text_input('Item contains')
    shown = read("""SELECT alert_id, item_name, alert_year, alert_type, measure, compared_value, current_value,
                           drop_pct, status, action_note, closed_by
                    FROM v_alerts
                    WHERE (:s = 'All' OR status = :s) AND (:k = 'All' OR alert_type = :k)
                    AND UPPER(item_name) LIKE '%' || UPPER(:q) || '%'
                    ORDER BY alert_year DESC, drop_pct DESC FETCH FIRST 500 ROWS ONLY""",
                 s=status, k=kind, q=search or '')
    st.dataframe(shown, hide_index=True, height=300)
    st.caption('Source: v_alerts (at most 500 rows shown)')

    if 'CLOSE_ALERT' in user['actions']:
        st.subheader('Close an alert')
        open_ids = shown.loc[shown.status == 'OPEN', 'alert_id'].tolist()
        if open_ids:
            alert_id = st.selectbox('Alert', open_ids, format_func=lambda a: '{} - {} {} ({:.1f}% {})'.format(
                a, *shown.loc[shown.alert_id == a, ['item_name', 'alert_year', 'drop_pct', 'alert_type']].iloc[0]))
            note = st.text_area('What was done (at least 10 characters)')
            if st.button('Close alert', type='primary'):
                show_result(lambda: call('pkg_alerts.close_alert', user['user_id'], int(alert_id), note)
                            or f'Alert {alert_id} closed by pkg_alerts.close_alert. The status trigger set it to CLOSED.')
        else:
            st.info('No open alerts match the filters.')

    if 'SET_THRESHOLD' in user['actions']:
        st.subheader('Alert thresholds')
        t1, t2 = st.columns(2)
        drop = t1.number_input('Yearly drop that raises an alert (%)', value=float(settings.drop_threshold_pct), step=1.0)
        gap = t2.number_input('Gap below the forecast that raises an alert (%)', value=float(settings.forecast_gap_pct),
                              step=1.0)
        if st.button('Save thresholds', type='primary'):
            show_result(lambda: call('pkg_alerts.set_thresholds', user['user_id'], drop, gap)
                        or f'Thresholds saved by pkg_alerts.set_thresholds: drop {drop:g}%, forecast gap {gap:g}%.')


def users(user):
    st.header('User accounts')
    accounts = read("""SELECT u.user_id, u.username, u.full_name, u.organisation, r.role_name AS role, u.status,
                              u.created_at
                       FROM users u JOIN roles r ON r.role_id = u.role_id ORDER BY u.user_id""")
    st.dataframe(accounts, hide_index=True)

    left, right = st.columns(2)
    with left:
        st.subheader('Create an account')
        username = st.text_input('Username')
        full_name = st.text_input('Full name')
        organisation = st.text_input('Organisation')
        role = st.selectbox('Role', ['ANALYST', 'COOPERATIVE_LEADER', 'ADMIN'])
        if st.button('Create account', type='primary'):
            show_result(lambda: 'Account {} created by pkg_users.create_user.'.format(
                call('pkg_users.create_user', user['user_id'], username, full_name, organisation, role, out=(int,))))
    with right:
        st.subheader('Activate or deactivate')
        target = st.selectbox('Account', accounts.user_id.tolist(), format_func=lambda u: '{} ({}, {})'.format(
            *accounts.loc[accounts.user_id == u, ['username', 'role', 'status']].iloc[0]))
        status = st.radio('New status', ['INACTIVE', 'ACTIVE'], horizontal=True)
        if st.button('Save status', type='primary'):
            show_result(lambda: call('pkg_users.set_status', user['user_id'], int(target), status)
                        or f'Account {target} set to {status} by pkg_users.set_status.')


def history(user):
    st.header('History')
    table = st.selectbox('Table', ['All', 'PRODUCTION_RECORDS', 'ALERTS', 'USERS', 'ALERT_SETTINGS'])
    changes = read("""SELECT h.changed_at, u.username AS changed_by, h.db_user, h.action, h.table_name, h.record_id,
                             h.old_value, h.new_value
                      FROM change_history h LEFT JOIN users u ON u.user_id = h.changed_by
                      WHERE :t = 'All' OR h.table_name = :t
                      ORDER BY h.history_id DESC FETCH FIRST 200 ROWS ONLY""", t=table)
    st.dataframe(changes, hide_index=True)
    st.caption('Source: change_history, written by the history triggers. changed_by is the app user, db_user the Oracle user.')

    st.subheader('Load report')
    st.dataframe(read('SELECT * FROM v_load_report ORDER BY run_id DESC, reason_code'), hide_index=True)
    st.caption('Source: v_load_report')


@st.cache_data(ttl=600, show_spinner=False)
def reader_identity():
    conn = asker.reader_connection()
    try:
        return asker.reader_identity(conn)
    finally:
        conn.close()


def ask_page(user):
    st.header('Ask Almanac')
    try:
        me = reader_identity()
        st.info(f"The ask feature connects to Oracle as **{me['user']}**, a read-only user. "
                f"System rights: {', '.join(me['system_rights'])}. It can SELECT from {len(me['views'])} views: "
                f"{', '.join(v.lower() for v in me['views'])}. Other rights: {', '.join(me['other_rights']) or 'none'}.",
                icon='🔒')
    except Exception as error:
        st.error(f'The read-only AI_READER connection failed: {error}', icon='⛔')
        return

    question = st.text_input('Your question', placeholder='Which crops lost the most yield in the last five years?')
    if st.button('Ask', type='primary') and question.strip():
        with st.spinner('Asking Gemini and reading the views...'):
            try:
                result = asker.ask(question)
            except Exception as error:
                st.error(f'The ask feature failed: {error}', icon='⛔')
                return
        box = {'answered': st.success, 'no_data': st.warning, 'refused': st.error}.get(result.outcome, st.error)
        box(result.answer)
        if result.sql:
            with st.expander('The SELECT that was run as the read-only user'):
                st.code(result.sql, language='sql')
                if not result.rows.empty:
                    st.dataframe(result.rows, hide_index=True)
