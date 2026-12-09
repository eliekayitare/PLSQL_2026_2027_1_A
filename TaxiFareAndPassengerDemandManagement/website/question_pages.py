"""Question-led Analyst reports using existing role-checked Oracle packages."""
from datetime import date, datetime, timedelta
from decimal import Decimal
from flask import abort, g, render_template, request
import database


def serialise(rows):
    return [{key: (value.isoformat() if isinstance(value, (date, datetime)) else
                   float(value) if isinstance(value, Decimal) else value)
             for key, value in row.items()} for row in rows]


def rename_rows(rows, names):
    return [dict(zip(names, row.values())) for row in rows]


def register_question_pages(app, login_required):
    @app.get('/analytics/questions')
    @login_required('analyst')
    def question_dashboard(connection):
        try:
            start = date.fromisoformat(request.args.get('start', '2025-01-01'))
            end = date.fromisoformat(request.args.get('end', '2025-01-31'))
            if end < start or end == date.max:
                raise ValueError
        except ValueError:
            abort(400, 'Choose a valid start and end date.')

        begin = datetime.combine(start, datetime.min.time())
        finish = datetime.combine(end + timedelta(days=1), datetime.min.time())
        period = [begin, finish]
        zones = database.rows(connection, 'PKG_WEBSITE_SUPPORT.GET_ZONE_DEMAND', period)
        hours = rename_rows(database.rows(connection, 'PKG_ANALYST_REPORTS.GET_PEAK_HOURS', period),
                            ('hour', 'pickups', 'percent', 'period_total'))
        weekdays = rename_rows(database.rows(connection, 'PKG_ANALYST_REPORTS.GET_WEEKDAY_DEMAND', period),
                               ('weekday', 'days', 'pickups', 'daily_average'))
        summary = rename_rows(database.rows(connection, 'PKG_ANALYST_REPORTS.GET_FARE_DISTANCE_SUMMARY', period),
                              ('trips', 'average_fare', 'average_distance', 'total_fare'))
        fare_zones = rename_rows(database.rows(connection, 'PKG_ANALYST_REPORTS.GET_TOP_FARE_ZONES', period),
                                 ('location_id', 'borough', 'zone_name', 'pickups', 'average_fare',
                                  'total_fare', 'all_zones_fare'))
        bands = database.rows(connection, 'PKG_ANALYST_INSIGHTS.GET_DISTANCE_FARE', period)
        runs = [r for r in database.rows(connection, 'PKG_ANALYST_FORECAST_REPORTS.GET_PREDICTION_RUNS')
                if r['run_status'] == 'COMPLETED']
        raw_run_id = request.args.get('run_id', '')
        try:
            requested = int(raw_run_id) if raw_run_id else None
        except ValueError:
            abort(400, 'Select a valid forecast run.')
        if requested is not None and not any(row['run_id'] == requested for row in runs):
            abort(404, 'The forecast run was not found.')
        run_id = requested if requested is not None else (max(row['run_id'] for row in runs) if runs else None)
        selected = next((row for row in runs if row['run_id'] == run_id), None)
        daily = database.rows(connection, 'PKG_ANALYST_FORECAST_REPORTS.GET_DAILY_TOTALS', [run_id]) if run_id is not None else []
        forecasts = database.rows(connection, 'PKG_ANALYST_FORECAST_REPORTS.GET_ZONE_FORECASTS', [run_id]) if run_id is not None else []
        payload = dict(zones=serialise(zones), hours=serialise(hours), weekdays=serialise(weekdays),
                       summary=serialise(summary[:1]), fares=serialise(fare_zones), bands=serialise(bands),
                       daily=serialise(daily), forecasts=serialise(forecasts),
                       run=serialise([selected])[0] if selected else None)
        return render_template('question_dashboard.html', profile=g.profile, start=start, end=end,
                               runs=runs, run_id=run_id, report=payload)
