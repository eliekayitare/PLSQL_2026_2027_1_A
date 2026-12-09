"""Operator trip and recycle-bin page for the local Flask website."""
import oracledb
from flask import current_app, flash, g, redirect, render_template, request, url_for

import database


def positive_id(value):
    """Check the format of a trip or recycle-bin ID from a web form."""
    text = str(value or '').strip()
    if not text.isascii() or not text.isdecimal() or len(text) > 12:
        raise ValueError('Enter a positive whole-number ID.')
    number = int(text)
    if number < 1:
        raise ValueError('Enter a positive whole-number ID.')
    return number


def register_trip_pages(app, login_required):
    @app.route('/operator/trips', methods=['GET', 'POST'])
    @login_required('operator')
    def operator_trips(connection):
        if request.method == 'POST':
            try:
                action = request.form.get('action', '')
                if action == 'delete':
                    trip_id = positive_id(request.form.get('trip_id'))
                    database.action(connection, 'PKG_TAXI_TRIP_RECYCLE.DELETE_TRIP', [trip_id])
                    flash(f'Trip {trip_id} was moved to Recently Deleted.', 'success')
                elif action == 'restore':
                    recycle_id = positive_id(request.form.get('recycle_id'))
                    database.action(connection, 'PKG_TAXI_TRIP_RECYCLE.RESTORE_TRIP', [recycle_id])
                    flash(f'Recycle-bin record {recycle_id} was restored.', 'success')
                else:
                    raise ValueError('Unknown action.')
            except ValueError as error:
                connection.rollback()
                flash(str(error), 'danger')
            except oracledb.Error as error:
                connection.rollback()
                current_app.logger.warning('Trip action failed: %s', error)
                info = error.args[0] if error.args else None
                code = getattr(info, 'code', None)
                messages = {
                    20031: 'This account is inactive.',
                    20032: 'The Operator role is required.',
                    20074: 'This Oracle login has no linked application account.',
                    20211: 'The active trip was not found.',
                    20212: 'The recycle-bin record was not found.',
                    20213: 'The 30-day restore period has expired.',
                    20214: 'The trip ID or staging ID is already in use.',
                }
                flash(messages.get(code, 'The action could not be completed. Check the server output.'), 'danger')
            return redirect(url_for('operator_trips'))

        search = request.args.get('trip_id', '').strip()
        try:
            trip_id = positive_id(search) if search else None
        except ValueError as error:
            flash(str(error), 'danger')
            return redirect(url_for('operator_trips'))

        trips = database.rows(connection, 'PKG_OPERATOR_TRIP_LIST.GET_TRIPS', [trip_id, 50])
        deleted = database.rows(connection, 'PKG_TAXI_TRIP_RECYCLE.GET_RECENT')
        count = database.rows(connection, 'PKG_OPERATOR_TRIP_ENTRY.GET_ACTIVE_COUNT')[0]['active_trips']
        return render_template('operator_trips.html', profile=g.profile, trips=trips,
                               deleted=deleted, search=search, active_count=count)
