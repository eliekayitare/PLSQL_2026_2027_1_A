-- Run once as SYSTEM (or SYS) connected to FREEPDB1.  F5.
-- Run as SYSTEM or SYS (connected to the pluggable database FREEPDB1). Creates the schema owner and two least-privilege accounts.
-- Adjust passwords. Pluggable DB example: ALTER SESSION SET CONTAINER = FREEPDB1;
CREATE USER hca_owner IDENTIFIED BY "ChangeMe_Owner_2026" QUOTA UNLIMITED ON users;
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE PROCEDURE, CREATE TRIGGER, CREATE SEQUENCE, CREATE TYPE TO hca_owner;

-- Web application account: can only call the public packages. No table access.
CREATE USER hca_app IDENTIFIED BY "ChangeMe_App_2026";
GRANT CREATE SESSION TO hca_app;

-- Read-only "Ask Your System" account: SELECT on approved analytical views + session facade. Nothing else.
CREATE USER hca_ask_ro IDENTIFIED BY "ChangeMe_Ask_2026";
GRANT CREATE SESSION TO hca_ask_ro;

PROMPT Accounts created: HCA_OWNER, HCA_APP, HCA_ASK_RO
