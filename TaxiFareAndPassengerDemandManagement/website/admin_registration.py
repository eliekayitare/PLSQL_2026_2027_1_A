"""Register an existing Oracle login as an application account."""
import oracledb
from flask import current_app, flash, g, redirect, render_template, request, url_for


def register_admin_pages(app, login_required):
    @app.route('/administration/register', methods=['GET', 'POST'])
    @login_required('administrator')
    def admin_register(connection):
        if request.method == 'POST':
            try:
                with connection.cursor() as cursor:
                    user_id = cursor.var(oracledb.DB_TYPE_NUMBER)
                    cursor.callproc('TAXI_PROJECT.PKG_ADMIN_REGISTRATION.REGISTER_USER', [
                        request.form.get('oracle_username', ''), request.form.get('full_name', ''),
                        request.form.get('email', ''), request.form.get('role', ''), user_id])
                    created = int(user_id.getvalue())
                connection.commit()
                flash(f'Application account {created} created and linked. The user can sign in after the website grants are applied.', 'success')
                return redirect(url_for('administration'))
            except oracledb.Error as error:
                connection.rollback()
                info = error.args[0] if error.args else None
                code = getattr(info, 'code', None)
                messages = {20340:'Enter a dedicated Oracle username with 3–30 letters, numbers or underscores.',
                    20341:'Enter a full name and valid email address.', 20342:'Select a valid role.',
                    20343:'This Oracle login does not exist. Ask the database administrator to create it first.',
                    20344:'This Oracle login is already linked to an application account.',
                    1:'The username, email or mapping already exists.'}
                current_app.logger.warning('Account registration failed with Oracle code %s', code)
                flash(messages.get(code, 'The account could not be created. Check the database setup.'), 'danger')
        return render_template('admin_registration.html', profile=g.profile)
