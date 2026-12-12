-- 00_directory_setup.sql  (GENERATED - run as SYSTEM in FREEPDB1)
-- 1) Copy data.csv into: C:\mindcheck_data
--    (Oracle's service account usually cannot read your Downloads folder.)
-- 2) Run this script.
CREATE OR REPLACE DIRECTORY dass_dir AS 'C:\mindcheck_data';
GRANT READ, WRITE ON DIRECTORY dass_dir TO MINDCHECK;
