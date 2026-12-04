from src.database.oracle import (get_registration_connection)
import oracledb
def check_email(email):
     connection = None
     try:
          connection=get_registration_connection()
          cursor=connection.cursor()
          message=cursor.callfunc("fn_check_email",oracledb.DB_TYPE_VARCHAR,[email])
          cursor.close()
          return message
     except oracledb.Error as e:
          return e
     finally:
          if connection:
               connection.close()


def verify_password(ph, VerificationError, email, password):
     connection =None
     message=check_email(email)
     try:
          connection = get_registration_connection()
          cursor=connection.cursor()
          if message =='ok':
               hashed_password=cursor.callfunc("fn_get_hashed_password",oracledb.DB_TYPE_VARCHAR, [email])
               cursor.close()
               try:
                    ph.verify(hashed_password, password)
                    return 'ok'
               except VerificationError:
                    return 'Invalid password'
          else:
               return message
     except oracledb.Error as e:
          return e
     finally:
          if connection:
               connection.close()
          