-- 06_load_procedure.sql
CREATE OR REPLACE PROCEDURE load_rainfall_data AS
    -- Collections for BULK COLLECT
    TYPE t_rain_arr IS TABLE OF ext_rainfall_raw%ROWTYPE;
    v_rain_data t_rain_arr;

    TYPE t_disch_arr IS TABLE OF ext_discharge_raw%ROWTYPE;
    v_disch_data t_disch_arr;

    -- Staging collections for valid data
    TYPE t_valid_rain IS TABLE OF rainfall_readings%ROWTYPE;
    v_valid_rain t_valid_rain := t_valid_rain();

    TYPE t_valid_disch IS TABLE OF discharge_readings%ROWTYPE;
    v_valid_disch t_valid_disch := t_valid_disch();

    -- Error handling variables
    v_reject_count NUMBER := 0;
    
    -- Cursor to check for duplicates
    CURSOR c_check_rain(p_dist NUMBER, p_date DATE) IS 
        SELECT 1 FROM rainfall_readings WHERE district_id = p_dist AND reading_date = p_date;

BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Starting Data Load ---');

    -- 1. LOAD RAINFALL
    -- Fetch all rows from the external table
    SELECT * BULK COLLECT INTO v_rain_data FROM ext_rainfall_raw;

    FOR i IN 1 .. v_rain_data.COUNT LOOP
        DECLARE
            v_date DATE;
            v_rain NUMBER;
            v_dup  NUMBER;
        BEGIN
            -- Convert string to DATE
            v_date := TO_DATE(v_rain_data(i).reading_date_str, 'YYYY-MM-DD');
            
            -- Convert string to NUMBER, handle nulls
            IF v_rain_data(i).precipitation_sum IS NULL THEN
                v_rain := NULL;
            ELSE
                v_rain := TO_NUMBER(v_rain_data(i).precipitation_sum);
            END IF;

            -- Check Rule 1: Range
            IF v_rain IS NULL OR v_rain < 0 OR v_rain > 500 THEN
                INSERT INTO rejected_rows (source_file, district_id, reading_date, raw_value, reject_reason)
                VALUES ('rainfall_raw.csv', v_rain_data(i).district_id, v_rain_data(i).reading_date_str, v_rain_data(i).precipitation_sum, 'Rule 1: Rainfall out of bounds or NULL');
                v_reject_count := v_reject_count + 1;
                CONTINUE;
            END IF;

            -- Check Rule 3: Future Date
            IF v_date > TRUNC(SYSDATE) THEN
                INSERT INTO rejected_rows (source_file, district_id, reading_date, raw_value, reject_reason)
                VALUES ('rainfall_raw.csv', v_rain_data(i).district_id, v_rain_data(i).reading_date_str, v_rain_data(i).precipitation_sum, 'Rule 3: Date in future');
                v_reject_count := v_reject_count + 1;
                CONTINUE;
            END IF;

            -- Check Rule 2: Duplicates
            OPEN c_check_rain(v_rain_data(i).district_id, v_date);
            FETCH c_check_rain INTO v_dup;
            IF c_check_rain%FOUND THEN
                INSERT INTO rejected_rows (source_file, district_id, reading_date, raw_value, reject_reason)
                VALUES ('rainfall_raw.csv', v_rain_data(i).district_id, v_rain_data(i).reading_date_str, v_rain_data(i).precipitation_sum, 'Rule 2: Duplicate entry');
                v_reject_count := v_reject_count + 1;
                CLOSE c_check_rain;
                CONTINUE;
            END IF;
            CLOSE c_check_rain;

            
            v_valid_rain.EXTEND;
            v_valid_rain(v_valid_rain.LAST).district_id := v_rain_data(i).district_id;
            v_valid_rain(v_valid_rain.LAST).reading_date := v_date;
            v_valid_rain(v_valid_rain.LAST).rainfall_mm := v_rain;
            v_valid_rain(v_valid_rain.LAST).rain_sum_mm := v_rain;

        EXCEPTION WHEN OTHERS THEN
            INSERT INTO rejected_rows (source_file, district_id, reading_date, raw_value, reject_reason)
            VALUES ('rainfall_raw.csv', v_rain_data(i).district_id, v_rain_data(i).reading_date_str, v_rain_data(i).precipitation_sum, 'Parse Error: ' || SUBSTR(SQLERRM, 1, 100));
            v_reject_count := v_reject_count + 1;
        END;
    END LOOP;

    -- Insert valid rainfall data using FORALL
    IF v_valid_rain.COUNT > 0 THEN
        FORALL i IN 1 .. v_valid_rain.COUNT
            INSERT INTO rainfall_readings (district_id, reading_date, rainfall_mm, rain_sum_mm)
            VALUES (v_valid_rain(i).district_id, v_valid_rain(i).reading_date, v_valid_rain(i).rainfall_mm, v_valid_rain(i).rain_sum_mm);
    END IF;

    DBMS_OUTPUT.PUT_LINE('Rainfall: Inserted ' || v_valid_rain.COUNT || ' rows. Rejected ' || v_reject_count || ' rows.');
    COMMIT;
    
    -- Reset counters
    v_reject_count := 0;
    v_valid_rain.DELETE;

    -- 2. LOAD DISCHARGE
    SELECT * BULK COLLECT INTO v_disch_data FROM ext_discharge_raw;

    FOR i IN 1 .. v_disch_data.COUNT LOOP
        DECLARE
            v_date DATE;
            v_disch NUMBER;
            v_dup NUMBER;
            CURSOR c_check_disch(p_dist NUMBER, p_date DATE) IS 
                SELECT 1 FROM discharge_readings WHERE district_id = p_dist AND reading_date = p_date;
        BEGIN
            v_date := TO_DATE(v_disch_data(i).reading_date_str, 'YYYY-MM-DD');
            
            IF v_disch_data(i).river_discharge IS NULL THEN
                v_disch := NULL;
            ELSE
                v_disch := TO_NUMBER(v_disch_data(i).river_discharge);
            END IF;

            -- Check Rule 9: Discharge >= 0
            IF v_disch IS NULL OR v_disch < 0 THEN
                INSERT INTO rejected_rows (source_file, district_id, reading_date, raw_value, reject_reason)
                VALUES ('discharge_raw.csv', v_disch_data(i).district_id, v_disch_data(i).reading_date_str, v_disch_data(i).river_discharge, 'Rule 9: Discharge < 0 or NULL');
                v_reject_count := v_reject_count + 1;
                CONTINUE;
            END IF;

            -- Check Rule 3: Future Date
            IF v_date > TRUNC(SYSDATE) THEN
                INSERT INTO rejected_rows (source_file, district_id, reading_date, raw_value, reject_reason)
                VALUES ('discharge_raw.csv', v_disch_data(i).district_id, v_disch_data(i).reading_date_str, v_disch_data(i).river_discharge, 'Rule 3: Date in future');
                v_reject_count := v_reject_count + 1;
                CONTINUE;
            END IF;

            -- Check Duplicates
            OPEN c_check_disch(v_disch_data(i).district_id, v_date);
            FETCH c_check_disch INTO v_dup;
            IF c_check_disch%FOUND THEN
                INSERT INTO rejected_rows (source_file, district_id, reading_date, raw_value, reject_reason)
                VALUES ('discharge_raw.csv', v_disch_data(i).district_id, v_disch_data(i).reading_date_str, v_disch_data(i).river_discharge, 'Duplicate entry');
                v_reject_count := v_reject_count + 1;
                CLOSE c_check_disch;
                CONTINUE;
            END IF;
            CLOSE c_check_disch;

            v_valid_disch.EXTEND;
            v_valid_disch(v_valid_disch.LAST).district_id := v_disch_data(i).district_id;
            v_valid_disch(v_valid_disch.LAST).reading_date := v_date;
            v_valid_disch(v_valid_disch.LAST).discharge_m3s := v_disch;

        EXCEPTION WHEN OTHERS THEN
            INSERT INTO rejected_rows (source_file, district_id, reading_date, raw_value, reject_reason)
            VALUES ('discharge_raw.csv', v_disch_data(i).district_id, v_disch_data(i).reading_date_str, v_disch_data(i).river_discharge, 'Parse Error: ' || SUBSTR(SQLERRM, 1, 100));
            v_reject_count := v_reject_count + 1;
        END;
    END LOOP;

    IF v_valid_disch.COUNT > 0 THEN
        FORALL i IN 1 .. v_valid_disch.COUNT
            INSERT INTO discharge_readings (district_id, reading_date, discharge_m3s)
            VALUES (v_valid_disch(i).district_id, v_valid_disch(i).reading_date, v_valid_disch(i).discharge_m3s);
    END IF;

    DBMS_OUTPUT.PUT_LINE('Discharge: Inserted ' || v_valid_disch.COUNT || ' rows. Rejected ' || v_reject_count || ' rows.');
    COMMIT;

END;
/