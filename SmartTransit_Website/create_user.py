
import os
import getpass
import oracledb

from dotenv import load_dotenv
from werkzeug.security import generate_password_hash

load_dotenv()

def main():
    print("\n=== SMART TRANSIT USER CREATION ===")

    full_name = input("Full name: ").strip()
    email = input("Email address: ").strip().lower()

    print("\nChoose account role:")
    print("1. COMPANY")
    print("2. ADMIN")

    choice = input("Enter 1 or 2: ").strip()

    if choice == "1":
        role = "COMPANY"
    elif choice == "2":
        role = "ADMIN"
    else:
        print("Invalid role selection.")
        return

    password = getpass.getpass("Create password (minimum 8 characters): ")

    if len(password) < 8:
        print("Password must contain at least 8 characters.")
        return

    confirm = getpass.getpass("Confirm password: ")

    if password != confirm:
        print("Passwords do not match.")
        return

    connection = None

    try:
        connection = oracledb.connect(
            user=os.getenv("ORACLE_USER"),
            password=os.getenv("ORACLE_PASSWORD"),
            host=os.getenv("ORACLE_HOST", "localhost"),
            port=int(os.getenv("ORACLE_PORT", "1521")),
            service_name=os.getenv("ORACLE_SERVICE", "XEPDB1")
        )

        cursor = connection.cursor()

        cursor.execute("""
            INSERT INTO APP_USERS (
                FULL_NAME,
                EMAIL,
                PASSWORD_HASH,
                USER_ROLE,
                ACCOUNT_STATUS
            )
            VALUES (:full_name, :email, :password_hash, :role, 'ACTIVE')
        """, {
            "full_name": full_name,
            "email": email,
            "password_hash": generate_password_hash(password),
            "role": role
        })

        connection.commit()

        print(f"\nSUCCESS: {role} account created for {email}.")

    except oracledb.IntegrityError:
        print("\nERROR: This email is already registered.")

    except Exception as error:
        print("\nERROR:", error)

    finally:
        if connection:
            connection.close()


if __name__ == "__main__":
    main()
