-- Standalone stored procedures
CREATE OR REPLACE PROCEDURE sp_print_audit_trail(p_table IN VARCHAR2, p_days IN NUMBER DEFAULT 7) IS
  CURSOR c_aud(p_tab VARCHAR2, p_since DATE) IS               -- parameterised cursor
    SELECT audit_id, operation, record_key, app_user_id, TO_CHAR(event_date,'YYYY-MM-DD HH24:MI:SS') AS ts
      FROM audit_log WHERE table_name = UPPER(p_tab) AND event_date >= p_since ORDER BY audit_id DESC;
BEGIN
  pkg_security.require_permission('AUDIT_READ');
  FOR a IN c_aud(p_table, SYSDATE - p_days) LOOP
    DBMS_OUTPUT.PUT_LINE(a.ts || ' ' || a.operation || ' key=' || a.record_key || ' app_user=' || NVL(TO_CHAR(a.app_user_id),'-'));
  END LOOP;
END sp_print_audit_trail;
/
CREATE OR REPLACE PROCEDURE sp_unmet_needs_report(p_country_iso IN VARCHAR2) IS
  TYPE t_vc  IS TABLE OF VARCHAR2(160);
  TYPE t_num IS TABLE OF NUMBER;
  l_regions t_vc; l_unmet t_num;
BEGIN
  pkg_security.require_permission('REGION_REPORT');
  SELECT rg.region_name, COUNT(*)
    BULK COLLECT INTO l_regions, l_unmet
    FROM assistance_requests ar
    JOIN service_locations sl ON sl.location_id = ar.location_id
    JOIN regions rg ON rg.region_id = sl.region_id
    JOIN countries c ON c.country_id = rg.country_id
   WHERE c.iso3_code = UPPER(p_country_iso) AND ar.status IN ('PENDING','IN_PROGRESS')
     AND pkg_security.in_scope_location(ar.location_id) = 1
   GROUP BY rg.region_name ORDER BY COUNT(*) DESC;
  IF l_regions.COUNT = 0 THEN
    DBMS_OUTPUT.PUT_LINE('No unmet requests visible for ' || p_country_iso);
  END IF;
  FOR i IN 1 .. l_regions.COUNT LOOP
    DBMS_OUTPUT.PUT_LINE(RPAD(l_regions(i), 28) || l_unmet(i) || ' unmet');
  END LOOP;
END sp_unmet_needs_report;
/
CREATE OR REPLACE PROCEDURE sp_mark_alerts_read(p_region_id IN NUMBER) IS
BEGIN
  pkg_security.require_permission('REGION_REPORT');
  UPDATE notifications SET is_read = 'Y' WHERE region_id = p_region_id AND is_read = 'N';
END sp_mark_alerts_read;
/
