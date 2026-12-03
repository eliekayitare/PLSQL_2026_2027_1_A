from src.database.oracle import get_registration_connection 
import oracledb

def staff_register(user_id, name,email,password,role):
    connection=None
    try:
        connection = get_registration_connection()
        cursor=connection.cursor()
        out_message=cursor.var(str)
        cursor.callproc("PKG_USER_MANAGEMENT.PR_REGISTER_STAFF",[user_id, name,email,password,role, out_message])
        connection.commit();
        return out_message.getvalue()
    
    except oracledb.IntegrityError:
            return f"This user already exist!"
    except oracledb.Error as e:
         return f"Database error {e}"
    finally:
        if connection:
            connection.close()

def get_admin_ids():
     connection=None
     try:
          connection=get_registration_connection()
          cursor=connection.cursor()
          cursor.execute("""select id from users where role='ADMIN' """)
          return (row[0] for row in cursor.fetchall())
     
     except oracledb.Error as e:
          return f"Error: {e}"
     finally:
          if connection:
               connection.close()


def get_analyst_ids():
     connection=None
     try:
          connection=get_registration_connection()
          cursor = connection.cursor()
          return cursor.fetchall()
     except oracledb.Error as e:
          return f"Error: {e}"
     finally:
          if connection:
               connection.close()