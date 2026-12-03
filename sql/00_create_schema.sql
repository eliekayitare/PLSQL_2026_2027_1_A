-- Creates the ALMANAC database user (schema) and gives it the rights it needs.

ACCEPT almanac_pwd CHAR PROMPT 'Password for the ALMANAC user: ' HIDE

CREATE USER almanac IDENTIFIED BY "&almanac_pwd"
  DEFAULT TABLESPACE users
  QUOTA UNLIMITED ON users;

GRANT CREATE SESSION   TO almanac;
GRANT CREATE TABLE     TO almanac;
GRANT CREATE VIEW      TO almanac;
GRANT CREATE PROCEDURE TO almanac;
GRANT CREATE TRIGGER   TO almanac;
GRANT CREATE SEQUENCE  TO almanac;
