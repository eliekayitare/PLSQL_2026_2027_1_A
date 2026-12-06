import streamlit as st
from src.database.oracle import (get_registration_connection)
import oracledb
import time

from argon2.exceptions import (VerificationError, VerifyMismatchError)


def verify_password(ph, email, password):
    connection = None
    cursor = None

    try:
        connection = get_registration_connection()
        cursor = connection.cursor()

        hashed_password = cursor.callfunc(
            "PKG_AUTHENTICATION.FN_GET_HASHED_PASSWORD",
            oracledb.DB_TYPE_VARCHAR,
            [email]
        )

        if not hashed_password:
            return 'Invalid email or password'

        try:
            ph.verify(hashed_password, password)
            return 'ok'

        except VerifyMismatchError:
            return 'Invalid email or password'

        except VerificationError:
            return 'Unable to verify credentials'

    finally:
        if cursor:
            cursor.close()

        if connection:
            connection.close()


def require_login():
    if not st.session_state.get("logged_in", False):
        st.warning("Please log in first.")
     
        time.sleep(1)
        st.switch_page("pages/4_Login.py")