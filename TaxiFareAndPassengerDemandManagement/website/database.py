"""Oracle calls used by the website. Business checks remain in PL/SQL."""
import os
import oracledb

SCHEMA = 'TAXI_PROJECT'


def connect(username, password):
    host = os.getenv('TAXI_DB_HOST', 'localhost')
    port = int(os.getenv('TAXI_DB_PORT', '1521'))
    service = os.getenv('TAXI_DB_SERVICE', 'XEPDB1')
    dsn = oracledb.makedsn(host, port, service_name=service)
    return oracledb.connect(user=username, password=password, dsn=dsn)


def rows(connection, name, parameters=None, cursor_position=None):
    parameters = list(parameters or [])
    with connection.cursor() as cursor, connection.cursor() as result:
        if cursor_position is None:
            parameters.append(result)
        else:
            parameters.insert(cursor_position, result)
        cursor.callproc(f'{SCHEMA}.{name}', parameters)
        columns = [item[0].lower() for item in result.description]
        return [dict(zip(columns, record)) for record in result]


def profile(connection):
    result = rows(connection, 'PKG_WEBSITE_SUPPORT.GET_PROFILE')
    if len(result) != 1:
        raise ValueError('No application profile was returned')
    return result[0]


def metrics(connection):
    with connection.cursor() as cursor:
        cursor.execute(f'''SELECT {SCHEMA}.FN_ANALYST_TOTAL_TRIPS(),
            {SCHEMA}.PKG_ANALYST_METRICS.GET_TOTAL_REVENUE(),
            {SCHEMA}.PKG_ANALYST_METRICS.GET_AVERAGE_FARE(),
            {SCHEMA}.PKG_ANALYST_METRICS.GET_AVERAGE_DISTANCE() FROM dual''')
        trips, amount, fare, distance = cursor.fetchone()
    return dict(trips=trips, amount=amount, fare=fare, distance=distance)


def quality(connection):
    with connection.cursor() as cursor, connection.cursor() as result, connection.cursor() as reasons:
        cursor.callproc(f'{SCHEMA}.PKG_WEBSITE_SUPPORT.GET_QUALITY', [result, reasons])
        totals = dict(zip([item[0].lower() for item in result.description], result.fetchone()))
        cols = [item[0].lower() for item in reasons.description]
        return totals, [dict(zip(cols, row)) for row in reasons]


def action(connection, name, parameters):
    with connection.cursor() as cursor:
        cursor.callproc(f'{SCHEMA}.{name}', parameters)
    connection.commit()


def create_rule(connection, name, operator, threshold, location):
    with connection.cursor() as cursor:
        result = cursor.var(oracledb.DB_TYPE_NUMBER)
        cursor.callproc(f'{SCHEMA}.PRC_ADMIN_CREATE_FORECAST_RULE',
                        [name, operator, threshold, result, location])
        rule_id = result.getvalue()
    connection.commit()
    return rule_id
