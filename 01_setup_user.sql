-- 01_setup_user.sql
-- EcoTrail: National Park Visitation & Seasonal Trend Analyzer
-- Run as SYSTEM (admin) connection, NOT as ecotrail.

-- Move the session into the pluggable database
ALTER SESSION SET CONTAINER = XEPDB1;

-- Create the project schema (user)
CREATE USER ecotrail IDENTIFIED BY "<your_password>"
  DEFAULT TABLESPACE users
  QUOTA UNLIMITED ON users;

-- Give the permissions the project needs
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE TO ecotrail;