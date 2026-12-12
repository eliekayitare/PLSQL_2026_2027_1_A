
from db import get_connection

try:
    connection = get_connection()
    print("SUCCESS: Flask connected to Oracle!")

    cursor = connection.cursor()

    cursor.execute("""
        SELECT POVERTY_LEVEL, HOUSEHOLD_COUNT, PERCENTAGE
        FROM VW_POVERTY_CATEGORY_DISTRIBUTION
        ORDER BY POVERTY_CATEGORY
    """)

    print("\nPoverty Category Results:")

    for row in cursor:
        print(row)

    cursor.close()
    connection.close()

except Exception as error:
    print("DATABASE ERROR:")
    print(error)
