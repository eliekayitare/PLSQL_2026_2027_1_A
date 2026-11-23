"""
app.py - Step 8.5: the website (Flask). Run from this folder:   python app.py
Then open http://localhost:5000 in a browser.

Everything still goes through CHATBOT_APP: views for reading, ACTIONS_PKG for changes.
"""
import os
import secrets
import uuid

import oracledb
from flask import Flask, jsonify, redirect, render_template, request, session, url_for

import db
from ai import ChatSession

app = Flask(__name__)
app.secret_key = os.getenv('FLASK_SECRET', secrets.token_hex(16))
app.config['TEMPLATES_AUTO_RELOAD'] = True      # page changes show without restarting
app.config['SEND_FILE_MAX_AGE_DEFAULT'] = 0      # the browser always gets the newest CSS/JS
chats = {}              # one ChatSession per signed-in browser, kept in memory

SUGGESTIONS = {
    'POLICYMAKER': [
        'How did exports and imports change from 2014 to 2025?',
        'Are exports becoming less dependent on a few products and buyers?',
        'Which products does Rwanda import that it also exports?',
        'Who supplied rice to Rwanda in 2024?',
        'Which imports grew the most from 2020 to 2024?',
        'How did the share of exports going to Africa change?',
        'Which products are predicted to rise by more than 10% in 2026?',
        'Set a threshold of 25% from 2021 to 2025',
    ],
    'LOCAL_MANUFACTURER': [
        'Show my watchlist with the 2026 warnings',
        'Add sugar to my watchlist',
        'Who supplied sugar to Rwanda in 2025?',
        'Which products does Rwanda import that it also exports?',
        'Which products are predicted to rise by more than 10% in 2026?',
        'How did exports and imports change from 2014 to 2025?',
    ],
    'DATABASE_MANAGER': [
        'List all users and their roles',
        'Show the last 10 changes in the history',
        'Create a policymaker account for Alice Uwase with username policy3',
        'Deactivate policy2',
        'How did exports and imports change from 2014 to 2025?',
        'Which products are predicted to rise by more than 10% in 2026?',
    ],
}


def current_user():
    return session.get('user')


def current_chat():
    return chats.get(session.get('chat_id'))


@app.route('/')
def home():
    user = current_user()
    if not user or not current_chat():
        return redirect(url_for('signin'))
    return render_template('chat.html', user=user, suggestions=SUGGESTIONS.get(user['role_name'], []))


@app.route('/signin', methods=['GET', 'POST'])
def signin():
    _, users, _ = db.select("SELECT username, full_name, role_name, is_active FROM v_app_users ORDER BY username")
    if request.method == 'POST':
        user = next((u for u in users if u['username'] == request.form.get('username')), None)
        if user:
            chat_id = str(uuid.uuid4())
            chats[chat_id] = ChatSession(user['username'], user['full_name'], user['role_name'])
            session['user'], session['chat_id'] = user, chat_id
            return redirect(url_for('home'))
    return render_template('signin.html', users=users)


@app.route('/register', methods=['GET', 'POST'])
def register():
    """A new person creates their own account. All the rules are checked in PL/SQL by
    ACTIONS_PKG.REGISTER_SELF; this page only passes the form values and shows Oracle's message."""
    form = {'username': '', 'full_name': '', 'role_name': 'POLICYMAKER'}
    error = None
    if request.method == 'POST':
        form = {k: request.form.get(k, '').strip() for k in form}
        try:
            db.call_action('register_self', [form['username'], form['full_name'], form['role_name']])
        except oracledb.DatabaseError as e:
            error = str(e).splitlines()[0]
        else:
            _, rows, _ = db.select("SELECT username, full_name, role_name, is_active FROM v_app_users "
                                   "WHERE username = :u", {'u': form['username'].lower()})
            user = rows[0]
            chat_id = str(uuid.uuid4())
            chats[chat_id] = ChatSession(user['username'], user['full_name'], user['role_name'])
            session['user'], session['chat_id'] = user, chat_id
            return redirect(url_for('home'))
    return render_template('register.html', form=form, error=error)


@app.route('/signout')
def signout():
    chats.pop(session.get('chat_id'), None)
    session.clear()
    return redirect(url_for('signin'))


@app.post('/api/chat')
def api_chat():
    chat = current_chat()
    if not chat:
        return jsonify({'error': 'Please sign in again.'}), 401
    message = (request.get_json() or {}).get('message', '').strip()
    if not message:
        return jsonify({'error': 'Type a question first.'}), 400
    try:
        return jsonify(chat.send(message))
    except Exception as e:                       # show the problem on the page instead of crashing
        return jsonify({'error': f'{type(e).__name__}: {e}'}), 500


@app.post('/api/confirm/<int:action_id>')
def api_confirm(action_id):
    chat = current_chat()
    if not chat:
        return jsonify({'ok': False, 'message': 'Please sign in again.'}), 401
    return jsonify(chat.confirm(action_id))


@app.post('/api/cancel/<int:action_id>')
def api_cancel(action_id):
    chat = current_chat()
    if chat:
        chat.cancel(action_id)
    return jsonify({'ok': True})


@app.get('/api/panel')
def api_panel():
    """The side panel: what matters to this role, read from the views."""
    user = current_user()
    if not user:
        return jsonify({}), 401
    role = user['role_name']
    if role == 'LOCAL_MANUFACTURER':
        title = 'My watchlist'
        sql = ("SELECT hs_code, product_name, change_pct, warning FROM v_watchlists "
               "WHERE username = :username ORDER BY hs_code")
        binds = {'username': user['username']}
    elif role == 'POLICYMAKER':
        title = 'Thresholds and alerts'
        sql = ("SELECT threshold_id, set_by, growth_pct, start_year, end_year, alert_count "
               "FROM v_alert_thresholds ORDER BY threshold_id")
        binds = {}
    else:
        title = 'Users'
        sql = "SELECT username, full_name, role_name, is_active FROM v_app_users ORDER BY username"
        binds = {}
    _, rows, shown_sql = db.select(sql, binds)
    return jsonify({'title': title, 'rows': rows, 'sql': shown_sql, 'role': role})


if __name__ == '__main__':
    app.run(host='127.0.0.1', port=5000, debug=False, threaded=True)
