-- 07_test_reject.sql
-- Appends bad rows 
DECLARE
    v_file UTL_FILE.FILE_TYPE;
BEGIN
    v_file := UTL_FILE.FOPEN('RAIN_DATA_DIR', 'rainfall_raw.csv', 'A');
    
    -- 1. Negative rainfall (Rule 1)
    UTL_FILE.PUT_LINE(v_file, '1,Nyarugenge,2026-01-01,-50.0,-50.0');
    
    -- 2. Rainfall > 500 (Rule 1)
    UTL_FILE.PUT_LINE(v_file, '1,Nyarugenge,2026-01-02,999.9,999.9');
    
    -- 3. Future Date (Rule 3)
    UTL_FILE.PUT_LINE(v_file, '1,Nyarugenge,2099-12-31,10.0,10.0');
    
    -- 4. Duplicate (Rule 2)
    UTL_FILE.PUT_LINE(v_file, '1,Nyarugenge,2000-01-01,0.1,0.1');
    
    UTL_FILE.FCLOSE(v_file);
    DBMS_OUTPUT.PUT_LINE('Fake bad rows appended to CSV.');
END;
/