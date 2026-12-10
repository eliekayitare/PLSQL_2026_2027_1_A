#!/usr/bin/env python3
"""Create a bcrypt hash for the seeded 'admin' account (one-time setup).

    python make_hash.py
Copy the printed EXEC line into SQL Developer, connected as AGRI, and run it.
After that, log in to the API as admin with the password you typed.
"""
import getpass
import bcrypt

pw = getpass.getpass("New password for admin: ")
if len(pw) < 8 or pw != getpass.getpass("Repeat: "):
    raise SystemExit("Passwords differ or are shorter than 8 characters")
h = bcrypt.hashpw(pw.encode(), bcrypt.gensalt()).decode()
print("\nRun this in SQL Developer as AGRI:\n")
print(f"EXEC AGRI_SEC_PKG.SET_PASSWORD_HASH('admin', '{h}');")
