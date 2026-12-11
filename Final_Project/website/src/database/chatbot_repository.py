
from src.database.oracle import get_ai_connection
import oracledb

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

        

        return severity_data

    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.close()


def get_hotspots():

    connection = None

    try:
        connection = get_ai_connection()
        cursor = connection.cursor()

        query = """
            SELECT
                LONGITUDE,
                LATITUDE,
                AREA_NAME,
                TOTAL_COLLISIONS,
                TOTAL_CASUALTIES,
                FATAL_SERIOUS_COLLISIONS
            FROM RSHMS.V_AI_HOTSPOTS
            ORDER BY TOTAL_COLLISIONS DESC
            FETCH FIRST 15 ROWS ONLY
        """

        cursor.execute(query)
        columns = [column[0].lower() for column in cursor.description]
        results = [dict(zip(columns, row)) for row in cursor.fetchall()]
        
        return results
    except oracledb.Error as e:
            return f"{e}"
    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.close()

def get_collision_summary():
    connection = None
    try:
        connection = get_ai_connection()
        cursor = connection.cursor()
        query="""
        SELECT
            SEVERITY_NAME,
            AREA_NAME,
            COUNT(*) AS TOTAL_COLLISIONS
            FROM RSHMS.V_AI_COLLISION_SUMMARY
            GROUP BY SEVERITY_NAME, AREA_NAME
        """
        cursor.execute(query)
        columns =[column[0].lower() for column in cursor.description]
        results =[dict(zip(columns, row)) for row in cursor.fetchall()]

        return results
    except oracledb.Error as e:
        return f"unexpected error"
    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.close()

def get_road_conditions():
    connection=None
    try:
        connection=get_ai_connection()
        cursor=connection.cursor()
        query ="""
        select * from rshms.v_ai_road_conditions fetch first 20 rows only
        """
        cursor.execute(query)
        columns=[column[0].lower() for column in cursor.description]
        results=[dict(zip(columns,row)) for row in cursor.fetchall()]
        return results
    
    except oracledb.Error as e:
        return f"Unexpected error"
    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.close()

def get_vehicle_summary():
    connection=None
    try:
        connection=get_ai_connection()
        cursor=connection.cursor()
        query = """select * from rshms.v_ai_vehicle_summary fetch first 20 rows only"""
        cursor.execute(query)
        columns=[column[0].lower() for column in cursor.description]
        results=[dict(zip(columns,row)) for row in cursor.fetchall()]
        return results
    except oracledb.Error as e:
        return "Unexpected error"
    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.cursor()
