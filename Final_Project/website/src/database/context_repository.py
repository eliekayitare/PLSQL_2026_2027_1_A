import oracledb

def set_user_context(connection, user_id):
    cursor = None
    try:
        cursor=connection.cursor()
        out_message = cursor.var(oracledb.DB_TYPE_VARCHAR)
        cursor.callproc("PKG_RSHMS_CONTEXT.PR_SET_USER_CONTEXT", [user_id, out_message])
        return out_message.getvalue()

    finally:
        if cursor:
            cursor.close()
def clear_user_context(connection):
    cursor = None
    try:
       
        cursor=connection.cursor()

        out_message = cursor.var(oracledb.DB_TYPE_VARCHAR)

        cursor.callproc("PKG_RSHMS_CONTEXT.PR_CLEAR_USER_CONTEXT", [out_message])
        return out_message.getvalue()
   
    finally:
        if cursor:
            cursor.close()
        