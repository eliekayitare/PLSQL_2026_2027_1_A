from src.database.oracle import get_registration_connection 
import oracledb

def staff_register(user_id, name,email,password,role):
    connection=None
    try:
        connection = get_registration_connection()
        cursor=connection.cursor()
        out_message=cursor.var(oracledb.DB_TYPE_VARCHAR)
        cursor.callproc("PKG_REGISTRATION.PR_REGISTER_STAFF",[user_id, name,email,password,role, out_message])
        connection.commit();
        return out_message.getvalue()
    
    except oracledb.IntegrityError:
            connection.rollback()
            return f"This user already exist!"
    except oracledb.Error as e:
         connection.rollback()
         return f"Unexpected error while registering staff"
    finally:
        if connection:
            connection.close()

#Pedestrian location
def get_pedestrian_location():
     connetcion = None
     try:
          connetcion=get_registration_connection()
          cursor = connetcion.cursor()
          query="""
          select location_name from pedestrian_locations order by location_name
          """
          cursor.execute(query)
          result=[name for name in cursor.fetchall()]
          cursor.close()
          return (name for name in result)
     except oracledb.Error as e:
          return "Unexpected error while fetching information"
     finally:
          if connetcion:
               connetcion.close()


#Pedestrian movement
def get_pedestrian_movement():
     connetcion = None
     try:
          connetcion=get_registration_connection()
          cursor = connetcion.cursor()
          query="""
          select movement_name from pedestrian_movements order by movement_name
          """
          cursor.execute(query)
          result=[name for name in cursor.fetchall()]
          cursor.close()
          return (name for name in result)
     except oracledb.Error as e:
          return "Unexpected error while retrieving data"
     finally:
          if connetcion:
               connetcion.close()


# Get details for logged-in user
def get_user_details(email):
    connection = None
    cursor = None

    try:
        connection = get_registration_connection()
        cursor = connection.cursor()

        user_details = []
        out_id = cursor.var(oracledb.DB_TYPE_NUMBER)
        out_name = cursor.var(oracledb.DB_TYPE_VARCHAR)
        out_role = cursor.var(oracledb.DB_TYPE_VARCHAR)
        out_status = cursor.var(oracledb.DB_TYPE_VARCHAR)

        cursor.callproc(
            "PKG_USER_MANAGEMENT.PR_GET_USER_DETAILS",
            [email,out_id, out_name, out_role, out_status]
        )

        user_details.append(out_id.getvalue())
        user_details.append(out_name.getvalue())
        user_details.append(out_role.getvalue())
        user_details.append(out_status.getvalue())

        return user_details

    finally:
        if cursor:
            cursor.close()

        if connection:
            connection.close()


def registerCasualty(user_id,collision_idx,casualty_ref,vehicle_ref,casualty_class,severity,sex,age,ped_loc,ped_move,road_work):
     connection = None
     try:
          connection=get_registration_connection()
          cursor = connection.cursor()
          out_message=cursor.var(oracledb.DB_TYPE_VARCHAR)
          cursor.callproc("PKG_REGISTRATION.PR_REGISTER_CASUALTY",[user_id,collision_idx,casualty_ref,vehicle_ref,casualty_class,severity,sex,age,ped_loc,ped_move,road_work,out_message])
          connection.commit()
          return out_message.getvalue()
     except oracledb.IntegrityError as e:
          connection.rollback()
          return "This data already exist or intergrity violation {e}"
     except oracledb.Error as e:
          connection.rollback()
          return "Unexpected error while registering casualty"
     finally:
          if cursor:
               cursor.close()
          if connection:
               connection.close()
     