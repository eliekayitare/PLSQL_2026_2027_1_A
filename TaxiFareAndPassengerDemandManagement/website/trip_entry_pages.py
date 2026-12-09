"""Create and correct trips via the Oracle cleaning procedure."""
import json
import oracledb
from flask import current_app, flash, g, redirect, render_template, request, url_for
import database

FIELDS = [
    ('pickup_datetime', 'Pickup date and time', True),
    ('dropoff_datetime', 'Drop-off date and time', True),
    ('pulocationid', 'Pickup zone', True), ('dolocationid', 'Drop-off zone', True),
    ('trip_distance', 'Distance (miles)', True), ('fare_amount', 'Base fare ($)', True),
    ('total_amount', 'Total amount ($)', True), ('passenger_count', 'Passenger count', False),
    ('vendor_id', 'Vendor ID', False), ('ratecode_id', 'Rate code ID', False),
    ('payment_type', 'Payment type ID', False), ('store_and_fwd_flag', 'Store-and-forward flag (Y or N)', False),
    ('extra', 'Extra ($)', False), ('mta_tax', 'MTA tax ($)', False),
    ('tip_amount', 'Tip ($)', False), ('tolls_amount', 'Tolls ($)', False),
    ('improvement_surcharge', 'Improvement surcharge ($)', False),
    ('congestion_surcharge', 'Congestion surcharge ($)', False),
    ('airport_fee', 'Airport fee ($)', False), ('cbd_congestion_fee', 'CBD congestion fee ($)', False),
]


def submit(connection, trip_id, values):
    # Create a temporary Oracle CLOB containing the form data.
    payload = connection.createlob(
        oracledb.DB_TYPE_CLOB,
        json.dumps(values)
    )

    # Call the existing Oracle procedure and read its results.
    with connection.cursor() as cursor, \
         connection.cursor() as results, \
         connection.cursor() as reasons:

        cursor.callproc(
            'TAXI_PROJECT.PKG_OPERATOR_TRIP_ENTRY.SUBMIT_TRIP',
            [trip_id, payload, results, reasons]
        )

        outcome_columns = [
            item[0].lower()
            for item in results.description
        ]

        outcome = dict(
            zip(outcome_columns, results.fetchone())
        )

        reason_columns = [
            item[0].lower()
            for item in reasons.description
        ]

        problems = [
            dict(zip(reason_columns, row))
            for row in reasons
        ]

    # Save the accepted or rejected submission and its history.
    connection.commit()

    return outcome, problems


def register_trip_entry_pages(app, login_required):
    @app.route('/operator/trips/new', defaults={'trip_id': None}, methods=['GET', 'POST'])
    @app.route('/operator/trips/<int:trip_id>/edit', methods=['GET', 'POST'])
    @login_required('operator')
    def trip_entry(connection, trip_id):
        zones = database.rows(connection, 'PKG_OPERATOR_TRIP_ENTRY.GET_ZONES')
        values = {key: '' for key, _, _ in FIELDS}
        problems = []
        if request.method == 'GET' and trip_id is not None:
            rows = database.rows(connection, 'PKG_OPERATOR_TRIP_ENTRY.GET_EDIT_SOURCE', [trip_id])
            if not rows:
                flash('The active trip was not found.', 'danger')
                return redirect(url_for('operator_trips'))
            for key in values:
                values[key] = rows[0].get('raw_' + key) or ''
        if request.method == 'POST':
            values = {key: request.form.get(key, '').strip() for key in values}
            try:
                outcome, problems = submit(connection, trip_id, values)
                if outcome['process_status'] == 'ACCEPTED':
                    flash(f"Trip {outcome['trip_id']} was saved successfully.", 'success')
                    return redirect(url_for('operator_trips', trip_id=outcome['trip_id']))
            except oracledb.Error as error:
                connection.rollback()
                current_app.logger.warning('Trip submission failed: %s', error)
                flash('The trip could not be processed. Check the server output.', 'danger')
        return render_template('trip_entry.html', profile=g.profile, trip_id=trip_id,
                               fields=FIELDS, values=values, zones=zones, problems=problems)
