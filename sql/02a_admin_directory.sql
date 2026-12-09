-- =====================================================
-- Script 02a: let Oracle read your CSV file
-- RUN THIS AS SYSTEM (the SYSTEM_ADMIN connection), not as BIKESHARE.
-- =====================================================

-- 1. Put the CSV file (metro-trips-2026-q3.csv) in a simple folder,
--    for example C:\bikeshare_data
--    The folder must be on the same computer as the Oracle database.

-- 2. A DIRECTORY is a name Oracle uses for a folder on the computer.
--    Change the path below if your folder is different.
CREATE OR REPLACE DIRECTORY bike_dir AS 'C:\bikeshare_data';

-- 3. Give your project user the right to read that folder
GRANT READ, WRITE ON DIRECTORY bike_dir TO bikeshare;

-- 4. Check it
SELECT directory_name, directory_path
FROM all_directories
WHERE directory_name = 'BIKE_DIR';
