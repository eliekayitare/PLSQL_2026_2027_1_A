-- 08_predict_pkg.sql
-- forecast of number of buildings per sector.
-- we only have 2 years (2009 and 2015) so i tried 2 simple methods:
--   linear:   c2015 + (c2015 - c2009)/6 * (year - 2015)
--   compound: c2015 * (c2015/c2009) ^ ((year-2015)/6)
-- compound gets very big for small sectors that grew fast, so the
-- warnings use the linear one.

CREATE OR REPLACE PACKAGE kb_predict_pkg IS
  c_base_year  CONSTANT NUMBER := 2015;
  c_first_year CONSTANT NUMBER := 2009;

  FUNCTION predict_linear(p_c2009 IN NUMBER, p_c2015 IN NUMBER, p_year IN NUMBER) RETURN NUMBER;
  FUNCTION predict_compound(p_c2009 IN NUMBER, p_c2015 IN NUMBER, p_year IN NUMBER) RETURN NUMBER;

  PROCEDURE run_forecast(p_username IN VARCHAR2, p_target_year IN NUMBER);
END kb_predict_pkg;
/

CREATE OR REPLACE PACKAGE BODY kb_predict_pkg IS

  FUNCTION predict_linear(p_c2009 IN NUMBER, p_c2015 IN NUMBER, p_year IN NUMBER) RETURN NUMBER IS
    v_per_year NUMBER := (p_c2015 - p_c2009) / (c_base_year - c_first_year);
  BEGIN
    RETURN GREATEST(0, ROUND(p_c2015 + v_per_year * (p_year - c_base_year)));
  END predict_linear;

  FUNCTION predict_compound(p_c2009 IN NUMBER, p_c2015 IN NUMBER, p_year IN NUMBER) RETURN NUMBER IS
  BEGIN
    IF NVL(p_c2009,0) = 0 OR NVL(p_c2015,0) = 0 THEN
      RETURN NULL;
    END IF;
    RETURN ROUND(p_c2015 * POWER(p_c2015 / p_c2009,
                 (p_year - c_base_year) / (c_base_year - c_first_year)));
  END predict_compound;

  PROCEDURE run_forecast(p_username IN VARCHAR2, p_target_year IN NUMBER) IS
    TYPE t_num IS TABLE OF NUMBER;
    l_sector t_num; l_c09 t_num; l_c15 t_num;
    l_lin    t_num := t_num();
    l_cmp    t_num := t_num();
    v_inserted NUMBER := 0;
    v_sectors  NUMBER;
    v_actor    VARCHAR2(30);
  BEGIN
    kb_sec_pkg.check_access(p_username, 'RUN_FORECAST');
    v_actor := kb_sec_pkg.current_actor;

    IF p_target_year IS NULL OR p_target_year NOT BETWEEN 2016 AND 2050 THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_value,
        'Target year must be between 2016 and 2050.');
    END IF;

    SELECT se.sector_id,
           NVL(MAX(CASE WHEN st.period_id = 1 THEN st.building_count END), 0),
           NVL(MAX(CASE WHEN st.period_id = 2 THEN st.building_count END), 0)
      BULK COLLECT INTO l_sector, l_c09, l_c15
      FROM sectors se
      LEFT JOIN sector_stats st ON st.sector_id = se.sector_id
     GROUP BY se.sector_id
    HAVING NVL(MAX(CASE WHEN st.period_id = 2 THEN st.building_count END), 0) > 0;

    IF l_sector.COUNT = 0 THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_not_found,
        'No building data found. Load the data before running a forecast.');
    END IF;

    l_lin.EXTEND(l_sector.COUNT);
    l_cmp.EXTEND(l_sector.COUNT);
    FOR i IN 1 .. l_sector.COUNT LOOP
      l_lin(i) := predict_linear(l_c09(i), l_c15(i), p_target_year);
      l_cmp(i) := NVL(predict_compound(l_c09(i), l_c15(i), p_target_year), l_lin(i));
    END LOOP;

    -- delete old forecast for this year
    DELETE FROM predictions WHERE target_year = p_target_year;

    FORALL i IN 1 .. l_sector.COUNT
      INSERT INTO predictions (sector_id, target_year, method, base_count_2015, predicted_count, created_by)
      VALUES (l_sector(i), p_target_year, 'LINEAR', l_c15(i), l_lin(i), v_actor);
    v_inserted := v_inserted + SQL%ROWCOUNT;

    FORALL i IN 1 .. l_sector.COUNT
      INSERT INTO predictions (sector_id, target_year, method, base_count_2015, predicted_count, created_by)
      VALUES (l_sector(i), p_target_year, 'COMPOUND', l_c15(i), l_cmp(i), v_actor);
    v_inserted := v_inserted + SQL%ROWCOUNT;

    v_sectors := l_sector.COUNT;   -- .COUNT cant be used inside the insert
    INSERT INTO audit_log (table_name, record_id, action, new_value, changed_by)
    VALUES ('PREDICTIONS', TO_CHAR(p_target_year), 'FORECAST',
            v_inserted || ' forecasts created for ' || v_sectors || ' sectors',
            v_actor);
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END run_forecast;

END kb_predict_pkg;
/
