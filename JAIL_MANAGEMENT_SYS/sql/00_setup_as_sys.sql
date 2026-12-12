
-- ================================================================
-- JailWatch - Database Setup Script
-- File: 00_setup_as_sys.sql
--
-- Run this script once using the SYS or SYSTEM account
-- while connected to your Oracle database PDB.
--
-- Supported databases:
-- Oracle XE 21c  : XEPDB1
-- Oracle 23ai   : FREEPDB1
--
-- This script prepares the database for the JailWatch system.
-- It creates the main database user, an AI read-only user,
-- a directory for storing CSV files, and network permissions
-- for connecting to the local Ollama AI model.
--
-- You can change the passwords and directory path if necessary.
-- ================================================================

SET DEFINE OFF
SET SERVEROUTPUT ON

-- 1. Create the main JailWatch database user

-- Remove the existing user if it already exists.
-- This allows the script to be run again without conflicts.
BEGIN
  EXECUTE IMMEDIATE 'DROP USER jailwatch CASCADE';
EXCEPTION
  WHEN OTHERS THEN NULL;
END;
/

-- Create the new JailWatch user.
CREATE USER jailwatch IDENTIFIED BY "JailWatch#2026"
  DEFAULT TABLESPACE users
  QUOTA UNLIMITED ON users;

-- Give JailWatch the permissions needed to manage
-- its tables, views, procedures, and other database objects.
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE, CREATE SYNONYM
TO jailwatch;

-- Allow JailWatch to use Oracle's HTTP package.
GRANT EXECUTE ON UTL_HTTP TO jailwatch;


-- 2. Create the AI read-only database user

-- Remove the previous AI user if it already exists.
BEGIN
  EXECUTE IMMEDIATE 'DROP USER jw_ai_reader CASCADE';
EXCEPTION
  WHEN OTHERS THEN NULL;
END;
/

-- Create a separate user for accessing AI-related database views.
CREATE USER jw_ai_reader IDENTIFIED BY "AiReader#2026";

-- Allow this user to connect to the database.
GRANT CREATE SESSION TO jw_ai_reader;


-- 3. Create the directory for CSV data files

-- This directory will be used to store the JailWatch CSV dataset.
-- Make sure the folder exists on the database server.
--
-- Linux / Docker: /opt/oracle/jw_data
-- Windows:        C:\jailwatch\data

CREATE OR REPLACE DIRECTORY jw_data_dir
AS '/opt/oracle/jw_data';

-- Allow the JailWatch user to read and write files in this folder.
GRANT READ, WRITE ON DIRECTORY jw_data_dir TO jailwatch;


-- 4. Configure network access for Ollama AI

-- Allow JailWatch to communicate with the local Ollama service
-- through port 11434 using Oracle's network access controls.

BEGIN
  FOR h IN (
    SELECT 'localhost' host FROM dual
    UNION ALL
    SELECT '127.0.0.1' FROM dual
    UNION ALL
    SELECT 'host.docker.internal' FROM dual
  ) LOOP

    DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
      host       => h.host,
      lower_port => 11434,
      upper_port => 11434,
      ace        => xs$ace_type(
                      privilege_list => xs$name_list('connect', 'http'),
                      principal_name => 'JAILWATCH',
                      principal_type => xs_acl.ptype_db
                    )
    );

  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Ollama network access configured successfully.');
END;
/

-- Setup completed successfully.
-- Next, connect using the JAILWATCH account
-- and execute the sql/run_all.sql script.

PROMPT JailWatch database setup completed!
PROMPT Connect as JAILWATCH and run sql/run_all.sql
