import getpass
import warnings

import oracledb

from database import get_connection


def main():
    print("Oracle connection test")
    print("Press Enter to accept a value shown in brackets.")
    print()

    user = input("Username [TAXI_PROJECT]: ").strip() or "TAXI_PROJECT"
    host = input("Hostname [localhost]: ").strip() or "localhost"
    port_text = input("Port [1521]: ").strip() or "1521"
    service_name = input("Service name [XEPDB1]: ").strip() or "XEPDB1"

    try:
        port = int(port_text)
    except ValueError:
        print("The port must be a number.")
        return

    # Refuse password input if the terminal cannot hide it.
    try:
        with warnings.catch_warnings():
            warnings.simplefilter("error", getpass.GetPassWarning)
            password = getpass.getpass("Oracle password: ")
    except getpass.GetPassWarning:
        print("Password input could not be hidden. Run this in Anaconda Prompt.")
        return

    try:
        with get_connection(user, password, host, port, service_name) as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    SELECT
                        SYS_CONTEXT('USERENV', 'SESSION_USER'),
                        SYS_CONTEXT('USERENV', 'CON_NAME')
                    FROM dual
                    """
                )

                session_user, container_name = cursor.fetchone()

                print()
                print("PASS - Connected to Oracle")
                print("Database user:", session_user)
                print("Container:", container_name)

                # Call the protected PL/SQL function created in Step 29.
                total_trips = cursor.callfunc(
                    "FN_ANALYST_TOTAL_TRIPS",
                    int,
                )

                print("PASS - Protected total-trips function returned:",
                      f"{total_trips:,}")

    except oracledb.Error as error:
        print()
        print("Oracle error:", error)


if __name__ == "__main__":
    main()