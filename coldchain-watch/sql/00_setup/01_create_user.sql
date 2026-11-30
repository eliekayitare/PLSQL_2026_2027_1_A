-- Phase 0.  Run as SYSTEM, connected to the pluggable DB XEPDB1 (NOT XE / the root).
-- Why XEPDB1? In the root container Oracle forces user names to start with C##
-- (error ORA-65096). Inside XEPDB1 we can name the user plainly.

CREATE USER coldchain IDENTIFIED BY "ColdChain#2026"
  DEFAULT TABLESPACE users
  QUOTA UNLIMITED ON users;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE, CREATE JOB TO coldchain;
