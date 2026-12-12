
import oracledb
import getpass

print("RWANDA POVERTY PROJECT - ORACLE CONNECTION TEST")

username = input("Oracle username: ")
password = getpass.getpass("Oracle password: ")

host = input("Oracle host [localhost]: ") or "localhost"
port = input("Oracle port [1521]: ") or "1521"
service = input("Oracle service name: ")

try:
    dsn = oracledb.makedsn(
        host,
        int(port),
        service_name=service
    )

    connection = oracledb.connect(
        user=username,
        password=password,
        dsn=dsn
    )

    print("\nSUCCESS: Connected to Oracle!")

    cursor = connection.cursor()

    cursor.execute("""
    SELECT VIEW_NAME
    FROM USER_VIEWS
    WHERE VIEW_NAME LIKE 'VW_%'
    ORDER BY VIEW_NAME
""")

    print("\nAvailable analytical views:")

    for row in cursor:
        print(row[0])

    cursor.close()
    connection.close()

except Exception as error:
    print("\nCONNECTION FAILED:")
    print(error)
