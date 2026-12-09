import atexit
import csv
import io
import os
import re
import secrets
import json
from pathlib import Path
from urllib.request import urlopen
from datetime import date, datetime, timedelta
from functools import wraps

import oracledb
from flask import Flask, Response, abort, flash, g, redirect, render_template, request, session, url_for
from plotly.offline import get_plotlyjs

import database
import sessions

app = Flask(__name__)
app.secret_key = os.environ.get('TAXI_SESSION_SECRET') or secrets.token_hex(32)
app.config.update(SESSION_COOKIE_HTTPONLY=True, SESSION_COOKIE_SAMESITE='Lax', MAX_CONTENT_LENGTH=1024 * 1024)
atexit.register(sessions.close_all)


def csrf_token():
    if 'csrf' not in session:
        session['csrf'] = secrets.token_urlsafe(32)
    return session['csrf']


app.jinja_env.globals['csrf_token'] = csrf_token


@app.before_request
def protect_post():
    if request.method == 'POST':
        actual = request.form.get('csrf', '')
        expected = session.get('csrf', '')
        if not expected or not secrets.compare_digest(actual, expected):
            abort(400, 'The form expired. Reload the page and try again.')


def login_required(role=None):
    def decorate(function):
        @wraps(function)
        def wrapped(*args, **kwargs):
            token = session.get('token')
            if not token:
                return redirect(url_for('login'))
            try:
                with sessions.use(token) as connection:
                    g.profile = database.profile(connection)
                    if role and not g.profile.get(role):
                        abort(403)
                    return function(connection, *args, **kwargs)
            except sessions.SessionExpired:
                session.clear()
                flash('Your session ended. Sign in again.', 'warning')
                return redirect(url_for('login'))
            except oracledb.Error as error:
                app.logger.warning('Oracle operation failed: %s', error)
                flash('The database could not complete this request. Check the server output.', 'danger')
                return render_template('error.html', profile=getattr(g, 'profile', None)), 503
        return wrapped
    return decorate


def period():
    start = date.fromisoformat(request.args.get('start', '2025-01-01'))
    end = date.fromisoformat(request.args.get('end', '2025-01-31'))
    if start > end or end == date.max:
        raise ValueError('Choose a valid date range.')
    return start, end, end + timedelta(days=1)


def as_datetime(day):
    return datetime.combine(day, datetime.min.time())


def serial(row):
    return {k: (v.isoformat() if isinstance(v, (date, datetime)) else v) for k, v in row.items()}


def named_rows(records, names):
    return [dict(zip(names, row.values())) for row in records]


@app.get('/plotly.js')
def plotly_script():
    return Response(get_plotlyjs(), mimetype='application/javascript')


_boundaries = None


@app.get('/zone-boundaries')
@login_required('analyst')
def zone_boundaries(connection):
    global _boundaries
    if _boundaries is None:
        local_file = Path(__file__).parent / 'data' / 'taxi_zones.geojson'
        try:
            if local_file.exists():
                content = local_file.read_text(encoding='utf-8')
            else:
                url = 'https://data.cityofnewyork.us/resource/8meu-9t5y.geojson?$limit=1000'
                with urlopen(url, timeout=20) as response:
                    content = response.read(15_000_000).decode('utf-8')
            parsed = json.loads(content)
            if parsed.get('type') != 'FeatureCollection' or not parsed.get('features'):
                raise ValueError('Invalid taxi zone boundaries')
            _boundaries = parsed
        except (OSError, ValueError) as error:
            app.logger.warning('Could not load taxi-zone boundaries: %s', error)
            return {'error': 'Taxi-zone boundaries are unavailable.'}, 503
    return _boundaries


@app.route('/login', methods=['GET', 'POST'])
def login():
    if request.method == 'POST':
        username = request.form.get('username', '').strip()
        password = request.form.get('password', '')
        connection = None
        if not re.fullmatch(r'[A-Za-z][A-Za-z0-9_$#]{0,127}', username) or not password:
            flash('Enter your Oracle username and password.', 'danger')
            return render_template('login.html')
        try:
            connection = database.connect(username, password)
            profile = database.profile(connection)
            if not any(profile[role] for role in ('analyst', 'operator', 'administrator')):
                connection.close()
                flash('The account has no active application role.', 'danger')
                return render_template('login.html')
            sessions.remove(session.get('token'))
            session.clear()
            session['token'] = sessions.create(connection)
            csrf_token()
            if profile['analyst']:
                return redirect(url_for('dashboard'))
            if profile['operator']:
                return redirect(url_for('operations'))
            return redirect(url_for('administration'))
        except (oracledb.Error, ValueError):
            if connection:
                connection.close()
            flash('Sign-in failed. Check the Oracle login and linked active account.', 'danger')
    return render_template('login.html')


@app.post('/logout')
def logout():
    sessions.remove(session.get('token'))
    session.clear()
    return redirect(url_for('login'))


@app.get('/')
@login_required('analyst')
def dashboard(connection):
    try:
        start, end, exclusive = period()
    except ValueError:
        abort(400, 'Choose a valid date range.')
    begin, finish = as_datetime(start), as_datetime(exclusive)
    stats = database.metrics(connection)
    zones = database.rows(connection, 'PKG_WEBSITE_SUPPORT.GET_ZONE_DEMAND', [begin, finish])
    peak = named_rows(database.rows(connection, 'PKG_ANALYST_REPORTS.GET_PEAK_HOURS', [begin, finish]),
                      ('hour', 'pickups', 'percent', 'period_total'))
    weekdays = named_rows(database.rows(connection, 'PKG_ANALYST_REPORTS.GET_WEEKDAY_DEMAND', [begin, finish]),
                          ('weekday', 'days', 'pickups', 'daily_average'))
    summary = named_rows(database.rows(connection, 'PKG_ANALYST_REPORTS.GET_FARE_DISTANCE_SUMMARY', [begin, finish]),
                         ('trips', 'average_fare', 'average_distance', 'total_fare'))
    fares = named_rows(database.rows(connection, 'PKG_ANALYST_REPORTS.GET_TOP_FARE_ZONES', [begin, finish]),
                       ('location_id', 'borough', 'zone_name', 'pickups', 'average_fare', 'total_fare', 'all_zones_fare'))
    return render_template('dashboard.html', profile=g.profile, stats=stats, start=start, end=end,
        zones=zones, peak=peak, weekdays=weekdays, summary=summary[0] if summary else None,
        fares=fares, zone_data=[serial(row) for row in zones], peak_data=[serial(row) for row in peak],
        weekday_data=[serial(row) for row in weekdays], fare_data=[serial(row) for row in fares])


@app.get('/zones.csv')
@login_required('analyst')
def zones_csv(connection):
    try:
        start, end, exclusive = period()
    except ValueError:
        abort(400, 'Choose a valid date range.')
    data = database.rows(connection, 'PKG_WEBSITE_SUPPORT.GET_ZONE_DEMAND', [as_datetime(start), as_datetime(exclusive)])
    stream = io.StringIO(newline='')
    writer = csv.writer(stream)
    writer.writerow(['Location ID', 'Borough', 'Zone', 'Pickups'])
    for row in data:
        writer.writerow([row['location_id'], row['borough'], row['zone_name'], row['pickup_trips']])
    return Response(stream.getvalue(), mimetype='text/csv', headers={'Content-Disposition': 'attachment; filename=zone_demand.csv'})


@app.get('/forecasts')
@login_required('analyst')
def forecasts(connection):
    runs = database.rows(connection, 'PKG_ANALYST_FORECAST_REPORTS.GET_PREDICTION_RUNS')
    completed = [r for r in runs if r['run_status'] == 'COMPLETED']
    requested = request.args.get('run_id', type=int)
    run_id = requested if requested is not None else (max(r['run_id'] for r in completed) if completed else None)
    if run_id is not None and not any(r['run_id'] == run_id for r in completed):
        abort(404, 'Forecast run not found.')
    totals = database.rows(connection, 'PKG_ANALYST_FORECAST_REPORTS.GET_DAILY_TOTALS', [run_id]) if run_id is not None else []
    zones = database.rows(connection, 'PKG_ANALYST_FORECAST_REPORTS.GET_ZONE_FORECASTS', [run_id]) if run_id is not None else []
    return render_template('forecasts.html', profile=g.profile, runs=completed, run_id=run_id,
                           totals=totals, zone_forecasts=zones, chart=[serial(row) for row in totals],
                           python_comparison=session.get('python_comparison'))


@app.post('/forecasts/compare')
@login_required('analyst')
def compare_forecasts(connection):
    from forecast_compare import compare
    start, finish = datetime(2025, 1, 4), datetime(2025, 2, 1)
    zones = database.rows(connection, 'PKG_WEBSITE_SUPPORT.GET_ZONE_DEMAND', [start, finish])
    history = database.rows(connection, 'PKG_WEBSITE_SUPPORT.GET_DAILY_ZONE_HISTORY', [start, finish])
    session['python_comparison'] = compare(history, [row['location_id'] for row in zones])
    flash('Python comparison completed using the January test period.', 'success')
    return redirect(url_for('forecasts'))


@app.route('/operations', methods=['GET', 'POST'])
@login_required('operator')
def operations(connection):
    if request.method == 'POST':
        action = request.form.get('action')
        try:
            if action == 'status':
                database.action(connection, 'PKG_OPERATOR_ALERTS.SET_ALERT_STATUS',
                                [int(request.form['alert_id']), request.form['status']])
                flash('Alert status updated.', 'success')
            elif action == 'refresh':
                database.action(connection, 'PRC_OPERATOR_REFRESH_FORECAST_ALERTS', [int(request.form['run_id'])])
                flash('Forecast alert rules applied.', 'success')
            elif action == 'import':
                database.action(connection, 'PRC_OPERATOR_IMPORT_NEXT', [int(request.form['batch_size'])])
                flash('Import operation completed. Check the import records for details.', 'success')
            else:
                abort(400)
        except (ValueError, KeyError, oracledb.Error) as error:
            connection.rollback()
            app.logger.warning('Operator action failed: %s', error)
            flash('The action could not be completed. Check the server output.', 'danger')
        return redirect(url_for('operations', run_id=request.form.get('run_id', '')))
    runs = database.rows(connection, 'PKG_WEBSITE_SUPPORT.GET_COMPLETED_RUNS')
    requested = request.args.get('run_id', type=int)
    run_id = requested if requested is not None else (runs[0]['run_id'] if runs else None)
    if run_id is not None and not any(r['run_id'] == run_id for r in runs):
        abort(404, 'Forecast run not found.')
    alerts = database.rows(connection, 'PKG_OPERATOR_ALERTS.GET_FORECAST_ALERTS', [run_id]) if run_id is not None else []
    totals, reasons = database.quality(connection)
    return render_template('operations.html', profile=g.profile, runs=runs, run_id=run_id,
                           alerts=alerts, totals=totals, reasons=reasons)


@app.route('/administration', methods=['GET', 'POST'])
@login_required('administrator')
def administration(connection):
    if request.method == 'POST':
        try:
            action = request.form.get('action')
            if action == 'account':
                database.action(connection, 'PRC_ADMIN_SET_ACCOUNT_STATUS', [int(request.form['user_id']), request.form['status']])
            elif action in ('assign', 'revoke'):
                name = 'PRC_ADMIN_ASSIGN_ROLE' if action == 'assign' else 'PRC_ADMIN_REVOKE_ROLE'
                database.action(connection, name, [int(request.form['user_id']), request.form['role']])
            elif action == 'rule':
                location_text = request.form.get('location', '').strip()
                location = int(location_text) if location_text else None
                from decimal import Decimal
                database.create_rule(connection, request.form['rule_name'], request.form['comparison'],
                                     Decimal(request.form['threshold']), location)
            else:
                abort(400)
            flash('Administrator action completed.', 'success')
        except (ValueError, KeyError, ArithmeticError, oracledb.Error) as error:
            connection.rollback()
            app.logger.warning('Administrator action failed: %s', error)
            flash('The action could not be completed. Check the server output.', 'danger')
        return redirect(url_for('administration'))
    users = database.rows(connection, 'PKG_WEBSITE_SUPPORT.GET_USERS')
    return render_template('administration.html', profile=g.profile, users=users)


@app.errorhandler(403)
def forbidden(error):
    return render_template('error.html', profile=getattr(g, 'profile', None), message='Your active role does not allow this page.'), 403


@app.errorhandler(404)
def missing(error):
    return render_template('error.html', profile=getattr(g, 'profile', None), message='The requested page or record was not found.'), 404


if __name__ == '__main__':
    app.run(host='127.0.0.1', port=5000, debug=False)
