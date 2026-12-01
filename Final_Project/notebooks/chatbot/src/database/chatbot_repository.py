
from src.database.oracle import get_ai_connection


def get_total_collisions():
    connection = None

    try:
        connection = get_ai_connection()

        cursor = connection.cursor()

        cursor.execute("""
            SELECT COUNT(*)
            FROM RSHMS.V_AI_COLLISION_SUMMARY
        """)

        result = cursor.fetchone()

        return result[0]

    finally:
        if connection:
            connection.close()



def get_severity_summary():
    connection = None

    try:
        connection = get_ai_connection()
        cursor = connection.cursor()

        cursor.execute("""
            SELECT
                SEVERITY_NAME,
                TOTAL_COLLISIONS
            FROM RSHMS.V_AI_SEVERITY
        """)

        results = cursor.fetchall()

        severity_data = []

        for row in results:
            severity_data.append({
                "severity": row[0],
                "total_collisions": row[1]
            })

        cursor.close()

        return severity_data

    finally:
        if connection:
            connection.close()
