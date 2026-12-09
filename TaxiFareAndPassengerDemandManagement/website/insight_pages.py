"""Analyst trend and review screens."""
from datetime import date, datetime, timedelta
from flask import flash, g, redirect, render_template, request, url_for
import database


def serialise(rows):
    return [{key: value.isoformat() if isinstance(value, (date, datetime)) else value
             for key, value in row.items()} for row in rows]


def register_insight_pages(app, login_required):
    @app.get('/analytics/insights')
    @login_required('analyst')
    def analyst_insights(connection):
        try:
            start = date.fromisoformat(request.args.get('start', '2025-01-01'))
            end = date.fromisoformat(request.args.get('end', '2025-01-31'))
            if end < start or end == date.max:
                raise ValueError('Choose a valid date range.')
        except ValueError:
            flash('Choose a valid date range.', 'danger')
            return redirect(url_for('analyst_insights'))

        begin = datetime.combine(start, datetime.min.time())
        finish = datetime.combine(end + timedelta(days=1), datetime.min.time())
        args = [begin, finish]
        daily = database.rows(connection, 'PKG_ANALYST_INSIGHTS.GET_DAILY_DEMAND', args)
        bands = database.rows(connection, 'PKG_ANALYST_INSIGHTS.GET_DISTANCE_FARE', args)
        long_trips = database.rows(connection, 'PKG_ANALYST_INSIGHTS.GET_LONG_TRIP_REVIEW', args)
        charges = database.rows(connection, 'PKG_ANALYST_INSIGHTS.GET_CHARGE_REVIEW', args)
        return render_template('analyst_insights.html', profile=g.profile, start=start, end=end,
                               daily=serialise(daily), bands=serialise(bands),
                               long_trips=long_trips, charges=charges)
