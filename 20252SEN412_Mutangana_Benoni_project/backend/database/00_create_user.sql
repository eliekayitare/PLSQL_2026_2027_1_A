-- Run this once as SYSTEM (or SYS) connected to the pluggable database (XEPDB1 on Oracle XE).
-- It is NOT run by `npm run db:setup`, because it needs an admin account.
--
--   sqlplus system/<your-system-password>@localhost:1521/XEPDB1 @database/00_create_user.sql
--
-- Change the password below, then put the same value in ORACLE_PASSWORD in backend/.env.

CREATE USER revision IDENTIFIED BY "ChangeMe_123"
  DEFAULT TABLESPACE users
  QUOTA UNLIMITED ON users;

GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE PROCEDURE, CREATE VIEW, CREATE TRIGGER TO revision;
