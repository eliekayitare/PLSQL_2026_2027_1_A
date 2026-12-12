-- Standalone functions
CREATE OR REPLACE FUNCTION fn_age_group(p_birth_year IN NUMBER) RETURN VARCHAR2 DETERMINISTIC IS
  l_age NUMBER;
BEGIN
  IF p_birth_year IS NULL THEN RETURN 'UNKNOWN'; END IF;
  l_age := EXTRACT(YEAR FROM SYSDATE) - p_birth_year;
  RETURN CASE WHEN l_age < 5 THEN 'UNDER_5' WHEN l_age < 18 THEN 'CHILD_5_17'
              WHEN l_age < 60 THEN 'ADULT_18_59' ELSE 'OLDER_60_PLUS' END;
END fn_age_group;
/
CREATE OR REPLACE FUNCTION fn_is_valid_unit(p_unit_code IN VARCHAR2) RETURN NUMBER IS
  l_cnt NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_cnt FROM measurement_units WHERE unit_code = UPPER(p_unit_code);
  RETURN CASE WHEN l_cnt > 0 THEN 1 ELSE 0 END;
END fn_is_valid_unit;
/
CREATE OR REPLACE FUNCTION fn_pending_in_region(p_region_id IN NUMBER) RETURN NUMBER IS
  l_cnt NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_cnt
    FROM assistance_requests ar JOIN service_locations sl ON sl.location_id = ar.location_id
   WHERE sl.region_id = p_region_id AND ar.status IN ('PENDING','IN_PROGRESS');
  RETURN l_cnt;
END fn_pending_in_region;
/
