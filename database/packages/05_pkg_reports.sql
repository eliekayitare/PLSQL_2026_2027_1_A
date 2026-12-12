-- Reporting with explicit, parameterised cursors, cursor FOR loops, BULK COLLECT and DBMS_OUTPUT.
CREATE OR REPLACE PACKAGE pkg_reports AS
  FUNCTION  completion_rate(p_category_id IN NUMBER) RETURN NUMBER;          -- % ADDRESSED among non-rejected
  PROCEDURE regional_summary(p_country_iso IN VARCHAR2);                     -- parameterised cursor + FOR loop
  PROCEDURE completion_by_category;                                          -- explicit cursor OPEN/FETCH/CLOSE
  PROCEDURE top_host_countries(p_year IN NUMBER, p_top_n IN NUMBER DEFAULT 10); -- BULK COLLECT
END pkg_reports;
/
CREATE OR REPLACE PACKAGE BODY pkg_reports AS

  FUNCTION completion_rate(p_category_id IN NUMBER) RETURN NUMBER IS
    l_total NUMBER; l_done NUMBER;
  BEGIN
    pkg_security.require_permission('ANALYTICS_READ');
    SELECT COUNT(*), COUNT(CASE WHEN status = 'ADDRESSED' THEN 1 END)
      INTO l_total, l_done
      FROM assistance_requests
     WHERE category_id = p_category_id AND status <> 'REJECTED';
    IF l_total = 0 THEN RETURN NULL; END IF;
    RETURN ROUND(100 * l_done / l_total, 1);
  END;

  PROCEDURE regional_summary(p_country_iso IN VARCHAR2) IS
    l_country_id NUMBER;
    -- parameterised cursor
    CURSOR c_region(p_cid NUMBER) IS
      SELECT rg.region_name,
             COUNT(ar.request_id) AS total_requests,
             COUNT(CASE WHEN ar.status IN ('PENDING','IN_PROGRESS') THEN 1 END) AS unmet
        FROM regions rg
        LEFT JOIN service_locations sl ON sl.region_id = rg.region_id
        LEFT JOIN assistance_requests ar ON ar.location_id = sl.location_id
       WHERE rg.country_id = p_cid
       GROUP BY rg.region_name
       ORDER BY unmet DESC;
  BEGIN
    pkg_security.require_permission('REGION_REPORT');
    SELECT country_id INTO l_country_id FROM countries WHERE iso3_code = UPPER(p_country_iso);
    IF pkg_security.g_country_id IS NOT NULL AND pkg_security.g_country_id <> l_country_id THEN
      RAISE_APPLICATION_ERROR(-20004, 'Access denied: ' || p_country_iso || ' is outside your authorised country.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Regional summary for ' || UPPER(p_country_iso));
    FOR r IN c_region(l_country_id) LOOP                                  -- cursor FOR loop
      DBMS_OUTPUT.PUT_LINE(RPAD(r.region_name, 24) || ' requests=' || r.total_requests || ' unmet=' || r.unmet);
    END LOOP;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20009, 'Unknown country code ' || p_country_iso);
  END;

  PROCEDURE completion_by_category IS
    CURSOR c_cat IS
      SELECT category_id, category_name FROM assistance_categories WHERE pillar = 'SOCIAL' ORDER BY category_name;
    l_id NUMBER; l_name VARCHAR2(80); l_rate NUMBER;
  BEGIN
    pkg_security.require_permission('ANALYTICS_READ');
    OPEN c_cat;
    LOOP
      FETCH c_cat INTO l_id, l_name;
      EXIT WHEN c_cat%NOTFOUND;
      l_rate := completion_rate(l_id);
      DBMS_OUTPUT.PUT_LINE(RPAD(l_name, 28) || NVL(TO_CHAR(l_rate), 'n/a') || '% addressed');
    END LOOP;
    CLOSE c_cat;
  END;

  PROCEDURE top_host_countries(p_year IN NUMBER, p_top_n IN NUMBER DEFAULT 10) IS
    TYPE t_names IS TABLE OF VARCHAR2(120);
    TYPE t_vals  IS TABLE OF NUMBER;
    l_names t_names; l_vals t_vals;
  BEGIN
    pkg_security.require_permission('ANALYTICS_READ');
    SELECT c.country_name, SUM(p.population_value)
      BULK COLLECT INTO l_names, l_vals
      FROM unhcr_population p JOIN countries c ON c.country_id = p.coa_country_id
     WHERE p.data_year = p_year
     GROUP BY c.country_name
     ORDER BY SUM(p.population_value) DESC
     FETCH FIRST p_top_n ROWS ONLY;
    IF l_names.COUNT = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No UNHCR data loaded for ' || p_year);
      RETURN;
    END IF;
    FOR i IN 1 .. l_names.COUNT LOOP
      DBMS_OUTPUT.PUT_LINE(LPAD(i, 2) || '. ' || RPAD(l_names(i), 34) || TO_CHAR(l_vals(i), '999,999,999,999'));
    END LOOP;
  END;
END pkg_reports;
/
