"""Action pages of the app: records, alerts and thresholds, user accounts, history and the Ask Alma chat. Every change goes through a PL/SQL package, which checks the rules and the user's role."""

import html

import streamlit as st

import ask as asker
from db import RuleError, call, read
from ui import header, source

MEASURE_WORD = {'YIELD': 'yield', 'PRODUCTION': 'production', 'STOCKS': 'number of animals'}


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
    header('Records', 'Add new yearly figures, correct existing ones, and approve records once they have been checked. '
           'Almanac checks every value against the rules before saving it, works out crop yields by itself, '
           'and raises an alert when a new value falls sharply.')
    tabs = [t for t, need in [('Add a record', 'ADD_RECORD'), ('Correct a record', 'UPDATE_RECORD'),
                              ('Approve records', 'APPROVE_RECORD')] if need in user['actions']]
    items = read("""SELECT item_id, item_name, item_type, main_unit FROM items
                    WHERE is_total = 'N' ORDER BY item_name""")
    labels = {r.item_id: f'{r.item_name} ({r.item_type.replace("_", " ").lower()})' for r in items.itertuples()}
    types = dict(zip(items.item_id, items.item_type))

    for tab, name in zip(st.tabs(tabs), tabs):
        with tab:
            if name == 'Add a record':
                add_record(user, labels, types)
            elif name == 'Correct a record':
                change_record(user, labels, types)
            else:
                approve_records(user)


def value_inputs(item_type, prefix, current=None):
    current = current or {}
    area = production = stocks = None
    if item_type == 'CROP':
        area = number('Area harvested (hectares)', f'{prefix}_area', current.get('area_harvested'))
        production = number('Production (tonnes)', f'{prefix}_prod', current.get('production'))
    elif item_type == 'LIVE_ANIMAL':
        stocks = number('Number of animals', f'{prefix}_stocks', current.get('stocks'))
    else:
        production = number('Production (tonnes)', f'{prefix}_prod', current.get('production'))
    return area, production, stocks


def alerts_for(record_id):
    found = read("""SELECT alert_type, measure, compared_value, current_value, drop_pct
                    FROM alerts WHERE record_id = :r AND status = 'OPEN'""", r=record_id)
    for a in found.itertuples():
        what = 'last year' if a.alert_type == 'YEARLY_DROP' else 'its forecast'
        st.warning(f'Alert raised: the {MEASURE_WORD.get(a.measure, a.measure.lower())} is {a.drop_pct:.1f}% '
                   f'below {what} ({a.current_value:,.2f} against {a.compared_value:,.2f}).', icon='⚠️')


def saved_summary(record_id):
    r = read("""SELECT record_id, year, area_harvested, production, yield, stocks, status
                FROM production_records WHERE record_id = :r""", r=record_id)
    st.dataframe(r, hide_index=True)
    alerts_for(record_id)


def record_status(record_id):
    status = read('SELECT status FROM production_records WHERE record_id = :r', r=record_id).status[0]
    return {'PENDING_REVIEW': 'It is waiting for approval.',
            'NEEDS_REVIEW': 'Its yield changed unusually sharply, so it is marked for a closer check.',
            'APPROVED': 'It is approved.'}.get(status, '')


def add_record(user, labels, types):
    item_id = st.selectbox('Item', list(labels), format_func=labels.get, key='add_item')
    year = st.number_input('Year', min_value=1900, max_value=2200, value=2025, step=1, key='add_year')
    area, production, stocks = value_inputs(types[item_id], 'add')
    if st.button('Save record', type='primary', key='add_save'):
        result = {}

        def save():
            result['id'] = call('pkg_records.add_record', user['user_id'], int(item_id), int(year),
                                area, production, stocks, out=(int,))
            return f'Saved {labels[item_id].split(" (")[0]} for {int(year)}. {record_status(result["id"])}'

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
    st.caption(f'Current status: {current.status.replace("_", " ").lower()}')
    area, production, stocks = value_inputs(types[item_id], f'upd_{item_id}_{year}', current.to_dict())
    if st.button('Save correction', type='primary', key='upd_save'):
        record_id = int(current.record_id)
        if show_result(lambda: call('pkg_records.update_record', user['user_id'], record_id, area, production, stocks)
                       or f'Corrected {labels[item_id].split(" (")[0]} for {int(year)}. '
                          'A corrected record goes back for approval.'):
            saved_summary(record_id)


def approve_records(user):
    waiting = read("""SELECT p.record_id, i.item_name, p.year, p.area_harvested, p.production, p.yield, p.stocks, p.status
                      FROM production_records p JOIN items i ON i.item_id = p.item_id
                      WHERE p.status IN ('PENDING_REVIEW', 'NEEDS_REVIEW')
                      ORDER BY CASE p.status WHEN 'NEEDS_REVIEW' THEN 0 ELSE 1 END, p.year DESC, i.item_name
                      FETCH FIRST 300 ROWS ONLY""")
    st.write('Records waiting for approval. Records marked "needs review" had an unusual jump in yield '
             '(more than three times up or down) and are listed first.')
    st.dataframe(waiting, hide_index=True, height=260)
    if waiting.empty:
        return
    record_id = st.selectbox('Record to approve', waiting.record_id.tolist(), key='appr_id',
                             format_func=lambda r: '{1} {2} ({3})'.format(
                                 r, *waiting.loc[waiting.record_id == r, ['item_name', 'year', 'status']].iloc[0]))
    if st.button('Approve', type='primary', key='appr_save'):
        row = waiting.loc[waiting.record_id == record_id].iloc[0]
        show_result(lambda: call('pkg_records.approve_record', user['user_id'], int(record_id))
                    or f'Approved {row.item_name} for {int(row.year)}.')


def recent_alerts(latest_year):
    recent = read("""SELECT i.item_name, i.main_unit, a.alert_year, a.alert_type, a.measure,
                            a.compared_value, a.current_value, a.drop_pct
                     FROM alerts a JOIN items i ON i.item_id = a.item_id
                     WHERE a.status = 'OPEN' AND a.alert_year >= :y
                     ORDER BY a.alert_year DESC, a.created_at DESC, a.drop_pct DESC""", y=latest_year)
    count = len(recent)
    st.markdown(f'#### Recent open alerts &nbsp; <span class="pill">🔔 {count} new</span>', unsafe_allow_html=True)
    if recent.empty:
        st.write(f'No open alerts from {latest_year} onwards.')
        return
    lines = []
    for a in recent.head(8).itertuples():
        what = MEASURE_WORD.get(a.measure, a.measure.lower())
        compared = 'the year before' if a.alert_type == 'YEARLY_DROP' else 'its forecast'
        animals = a.main_unit == 'An'
        unit = 'animals' if animals else a.main_unit
        digits = ',.0f' if animals else ',.2f'
        lines.append(f'<div class="alert-line"><span class="dot">●</span><b>{html.escape(a.item_name)}</b>: '
                     f'{what} {a.drop_pct:.1f}% below {compared} '
                     f'({a.current_value:{digits}} against {a.compared_value:{digits}} {html.escape(unit)})'
                     f'<span class="when">{int(a.alert_year)}</span></div>')
    st.markdown(''.join(lines), unsafe_allow_html=True)
    if count > 8:
        st.caption(f'Showing the 8 most recent of {count}. All alerts are listed below.')


def alerts(user):
    header('Alerts', 'Almanac raises an alert by itself when an item\'s yield, production or number of animals falls '
           'by more than the set threshold compared with the year before, or falls well below its forecast. '
           'Analysts look into each alert and close it with a note on what was done.')
    counts = read('SELECT status, COUNT(*) AS n FROM alerts GROUP BY status')
    count = dict(zip(counts.status, counts.n))
    settings = read("""SELECT drop_threshold_pct, forecast_gap_pct FROM alert_settings
                       ORDER BY setting_id DESC FETCH FIRST 1 ROW ONLY""").iloc[0]
    latest = int(read('SELECT MAX(year) AS y FROM production_records WHERE run_id IS NOT NULL').y[0])

    recent_alerts(latest)

    c1, c2, c3, c4 = st.columns(4)
    c1.metric('Open alerts', f'{count.get("OPEN", 0):,}')
    c2.metric('Closed alerts', f'{count.get("CLOSED", 0):,}')
    c3.metric('Alert when a value falls by', f'{settings.drop_threshold_pct:g}%')
    c4.metric('Alert when below forecast by', f'{settings.forecast_gap_pct:g}%')

    st.markdown('#### All alerts')
    f1, f2, f3 = st.columns(3)
    status = f1.selectbox('Status', ['OPEN', 'CLOSED', 'All'])
    kind = f2.selectbox('Type', ['All', 'YEARLY_DROP', 'BELOW_FORECAST'],
                        format_func=lambda k: {'All': 'All', 'YEARLY_DROP': 'Fall from the year before',
                                               'BELOW_FORECAST': 'Below the forecast'}[k])
    search = f3.text_input('Item contains')
    shown = read("""SELECT alert_id, item_name, alert_year, alert_type, measure, compared_value, current_value,
                           drop_pct, status, action_note, closed_by
                    FROM v_alerts
                    WHERE (:s = 'All' OR status = :s) AND (:k = 'All' OR alert_type = :k)
                    AND UPPER(item_name) LIKE '%' || UPPER(:q) || '%'
                    ORDER BY alert_year DESC, drop_pct DESC FETCH FIRST 500 ROWS ONLY""",
                 s=status, k=kind, q=search or '')
    st.dataframe(shown, hide_index=True, height=300)
    source('Almanac alerts (at most 500 shown)', 'v_alerts')

    if 'CLOSE_ALERT' in user['actions']:
        st.markdown('#### Close an alert')
        open_ids = shown.loc[shown.status == 'OPEN', 'alert_id'].tolist()
        if open_ids:
            alert_id = st.selectbox('Alert', open_ids, format_func=lambda a: '{} {} ({:.1f}% fall)'.format(
                *shown.loc[shown.alert_id == a, ['item_name', 'alert_year', 'drop_pct']].iloc[0]))
            note = st.text_area('What was done (at least 10 characters)')
            if st.button('Close alert', type='primary'):
                show_result(lambda: call('pkg_alerts.close_alert', user['user_id'], int(alert_id), note)
                            or 'Alert closed with your note.')
        else:
            st.info('No open alerts match the filters.')

    if 'SET_THRESHOLD' in user['actions']:
        st.markdown('#### Alert settings')
        t1, t2 = st.columns(2)
        drop = t1.number_input('Raise an alert when a value falls by more than (%)',
                               value=float(settings.drop_threshold_pct), step=1.0)
        gap = t2.number_input('Raise an alert when a value is below its forecast by more than (%)',
                              value=float(settings.forecast_gap_pct), step=1.0)
        if st.button('Save settings', type='primary'):
            show_result(lambda: call('pkg_alerts.set_thresholds', user['user_id'], drop, gap)
                        or f'Settings saved: a fall of {drop:g}% or a gap of {gap:g}% below the forecast now raises an alert.')


def users(user):
    header('User accounts', 'Create accounts for MINAGRI, RAB and cooperative staff, and switch an account off when '
           'someone no longer needs access. A switched-off account cannot log in or do anything in Almanac.')
    accounts = read("""SELECT u.user_id, u.username, u.full_name, u.organisation, r.role_name AS role, u.status,
                              u.created_at
                       FROM users u JOIN roles r ON r.role_id = u.role_id ORDER BY u.user_id""")
    st.dataframe(accounts, hide_index=True)

    left, right = st.columns(2)
    with left:
        st.markdown('#### Create an account')
        username = st.text_input('Username')
        full_name = st.text_input('Full name')
        organisation = st.text_input('Organisation')
        role = st.selectbox('Role', ['ANALYST', 'COOPERATIVE_LEADER', 'ADMIN'],
                            format_func=lambda r: r.replace('_', ' ').title())
        if st.button('Create account', type='primary'):
            show_result(lambda: call('pkg_users.create_user', user['user_id'], username, full_name, organisation, role,
                                     out=(int,)) and f'Account created for {username.strip().lower()}.')
    with right:
        st.markdown('#### Switch an account on or off')
        target = st.selectbox('Account', accounts.user_id.tolist(), format_func=lambda u: '{} ({}, {})'.format(
            *accounts.loc[accounts.user_id == u, ['username', 'role', 'status']].iloc[0]).lower())
        status = st.radio('New status', ['INACTIVE', 'ACTIVE'], horizontal=True,
                          format_func=lambda s: 'Switch off' if s == 'INACTIVE' else 'Switch on')
        if st.button('Save', type='primary'):
            name = accounts.loc[accounts.user_id == target, 'username'].iloc[0]
            show_result(lambda: call('pkg_users.set_status', user['user_id'], int(target), status)
                        or f'Account {name} is now {"switched off" if status == "INACTIVE" else "switched on"}.')


def history(user):
    header('Change history', 'A log of every change made in Almanac: records added, corrected and approved, alerts '
           'raised and closed, accounts created or switched off, and alert settings changed. It shows who made each '
           'change, what changed and when. The log is written by the database itself and cannot be edited.')
    tables = {'All': 'All changes', 'PRODUCTION_RECORDS': 'Records', 'ALERTS': 'Alerts', 'USERS': 'User accounts',
              'ALERT_SETTINGS': 'Alert settings'}
    c1, c2 = st.columns([1, 2])
    table = c1.selectbox('Show', list(tables), format_func=tables.get)
    with_setup = c2.toggle('Include the automatic checks run when the data was first loaded')
    changes = read("""WITH setup AS (SELECT MIN(changed_at) + INTERVAL '2' MINUTE AS setup_end FROM change_history)
                      SELECT h.changed_at, u.username AS changed_by, h.db_user, h.action, h.table_name, h.record_id,
                             h.old_value, h.new_value
                      FROM change_history h CROSS JOIN setup s LEFT JOIN users u ON u.user_id = h.changed_by
                      WHERE (:t = 'All' OR h.table_name = :t)
                      AND (:w = 1 OR h.changed_at > s.setup_end)
                      ORDER BY h.history_id DESC FETCH FIRST 200 ROWS ONLY""", t=table, w=int(with_setup))
    if changes.empty:
        st.info('No changes yet. Changes made in Almanac will appear here.')
    else:
        st.dataframe(changes, hide_index=True)
    source('the Almanac change log (latest 200 changes)', 'change_history')

    st.markdown('#### Data loads')
    st.write('How many FAOSTAT rows each data load read, saved and rejected, and why rows were rejected.')
    st.dataframe(read('SELECT * FROM v_load_report ORDER BY run_id DESC, reason_code'), hide_index=True)


@st.cache_data(ttl=600, show_spinner=False)
def reader_identity():
    conn = asker.reader_connection()
    try:
        return asker.reader_identity(conn)
    finally:
        conn.close()


def bubble(text, kind):
    body, _, src = text.partition('\n\nSource: ')
    body = html.escape(body).replace('\n', '<br>')
    extra = f'<span class="src">Source: {html.escape(src)}</span>' if src else ''
    return f'<div class="bubble {kind}">{body}{extra}</div>'


def ask_page(user):
    header('Ask Alma', 'Alma answers your questions about Rwanda\'s crop and livestock figures in plain words. '
           'You can ask about yields, production, numbers of animals, changes over the years, next year\'s forecast '
           'and alerts, for example <i>"How did bean yield change over the last five years?"</i> or '
           '<i>"Which items are expected to fall next year?"</i> Alma only reads Almanac\'s figures: it cannot change '
           'anything, and when the figures are not in Almanac it says so instead of guessing.')
    try:
        me = reader_identity()
    except Exception as error:
        st.error(f'Alma cannot reach the data right now: {error}', icon='⛔')
        return
    st.info(f"🔒 Alma uses a read-only account (**{me['user']}**). It can look up Almanac's figures to answer "
            "your questions, but it can never add, change or delete anything, so please only ask questions.")
    with st.expander('What Alma is allowed to do'):
        st.write(f"Alma connects to the database as **{me['user']}**, which can only log in "
                 f"({', '.join(me['system_rights'])}) and read {len(me['views'])} published views: "
                 f"{', '.join(v.lower() for v in me['views'])}. Other rights: {', '.join(me['other_rights']) or 'none'}.")

    chat = st.session_state.setdefault('chat', [])
    question = st.chat_input('Ask Alma a question')
    if question and question.strip():
        with st.spinner('Asking Alma and reading the data...'):
            try:
                result = asker.ask(question)
            except Exception as error:
                result = asker.AskResult(question, 'error', f'Alma could not answer right now: {error}')
        chat.append(result)

    if not chat:
        st.caption('Type your question in the box at the bottom of the page.')
        return
    for result in chat:
        kind = 'a' if result.outcome == 'answered' else 'a warn'
        st.markdown(f'<div class="chat"><div class="chat-label">You</div>{bubble(result.question, "q")}'
                    f'<div class="chat-label a">Alma</div>{bubble(result.answer, kind)}</div>',
                    unsafe_allow_html=True)
        if result.sql:
            with st.expander('How Alma found this'):
                st.code(result.sql, language='sql')
                if not result.rows.empty:
                    st.dataframe(result.rows, hide_index=True)
    if st.button('Clear the conversation'):
        st.session_state.chat = []
        st.rerun()
