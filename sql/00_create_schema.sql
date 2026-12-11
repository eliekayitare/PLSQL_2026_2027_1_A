-- Creates the ALMANAC database user (schema), the folder link to the CSV, and gives it the rights it needs.

SET VERIFY OFF
ACCEPT almanac_pwd CHAR PROMPT 'Password for the ALMANAC user: ' HIDE
ACCEPT data_path   CHAR PROMPT 'Full path of the data/raw folder: '

CREATE USER almanac IDENTIFIED BY "&almanac_pwd"
  DEFAULT TABLESPACE users
  QUOTA UNLIMITED ON users;

GRANT CREATE SESSION   TO almanac;
GRANT CREATE TABLE     TO almanac;
GRANT CREATE VIEW      TO almanac;
GRANT CREATE PROCEDURE TO almanac;
GRANT CREATE TRIGGER   TO almanac;
GRANT CREATE SEQUENCE  TO almanac;

CREATE OR REPLACE DIRECTORY almanac_data AS '&data_path';
GRANT READ, WRITE ON DIRECTORY almanac_data TO almanac;
