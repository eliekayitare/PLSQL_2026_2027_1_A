/* =====================================================================
   Kliniki360 - 16_findings.sql
   Project rule 7: real findings from the data. Every number is computed
   from the database views when the script runs.
   The website's Insights page shows the same findings with charts.
   ===================================================================== */

SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

-- duplicates found during the load, per country (public-safe: counts only)
CREATE OR REPLACE VIEW v_finding_duplicates AS
SELECT REGEXP_SUBSTR(raw_row, '[^|]+', 1, 1) AS country,
       reason_code,
       COUNT(*) AS rows_rejected
FROM   rejected_row
GROUP  BY REGEXP_SUBSTR(raw_row, '[^|]+', 1, 1), reason_code;

GRANT SELECT ON v_finding_duplicates TO kliniki_web;
GRANT SELECT ON v_finding_duplicates TO kliniki_ai;

DECLARE
  v_total     NUMBER; v_unknown NUMBER; v_regions NUMBER; v_nohosp NUMBER;
  v_missing   NUMBER; v_suspect NUMBER; v_lowacc NUMBER;
  v_dups      NUMBER; v_text VARCHAR2(4000);
  v_lin       NUMBER; v_cagr NUMBER; v_lin_w NUMBER; v_cagr_w NUMBER; v_n NUMBER;

  PROCEDURE say (p_title VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(CHR(10) || p_title);
    DBMS_OUTPUT.PUT_LINE(RPAD('-', LENGTH(p_title), '-'));
    DBMS_OUTPUT.PUT_LINE(p_text);
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE('KLINIKI360 - FINDINGS FROM THE DATA');

  /* ---------- Finding 1: nearly a third of facilities have no recorded owner ---------- */
  SELECT SUM(facilities), SUM(unknown_owner) INTO v_total, v_unknown FROM v_country_summary;
  SELECT LISTAGG(country || ' ' || pct || '%', ', ') WITHIN GROUP (ORDER BY pct DESC)
  INTO   v_text
  FROM  (SELECT country, ROUND(100 * unknown_owner / facilities, 1) pct
         FROM v_country_summary WHERE facilities >= 100 AND unknown_owner > 0
         ORDER BY unknown_owner / facilities DESC FETCH FIRST 3 ROWS ONLY);
  say('Finding 1 - Who runs the facility is unknown for ' || ROUND(100 * v_unknown / v_total, 1) || '% of them',
      TO_CHAR(v_unknown, 'FM999G999') || ' of ' || TO_CHAR(v_total, 'FM999G999')
      || ' public facilities have no owner in the source data. Highest shares: ' || NVL(v_text, '-') || '. '
      || 'Planners cannot tell government, faith-based and NGO facilities apart there, '
      || 'so the ownership questions (Q4) are only reliable where this gap is small.');

  /* ---------- Finding 2: regions without any hospital ---------- */
  SELECT COUNT(*) INTO v_regions FROM admin1_region;
  SELECT COUNT(*) INTO v_nohosp  FROM v_q3_regions_without_hospital;
  SELECT LISTAGG(country || ' (' || n || ')', ', ') WITHIN GROUP (ORDER BY n DESC)
  INTO   v_text
  FROM  (SELECT country, COUNT(*) n FROM v_q3_regions_without_hospital
         GROUP BY country ORDER BY COUNT(*) DESC FETCH FIRST 3 ROWS ONLY);
  say('Finding 2 - ' || v_nohosp || ' of ' || v_regions || ' regions have no public hospital',
      ROUND(100 * v_nohosp / v_regions, 1) || '% of first-level regions have no facility recorded as a hospital. '
      || 'Most such regions: ' || NVL(v_text, '-') || '. '
      || 'People there must travel to another region for hospital care; these regions are '
      || 'the first candidates for new hospitals or referral support.');

  /* ---------- Finding 3: locations that cannot be trusted for "nearest" searches ---------- */
  SELECT SUM(missing), SUM(suspect), SUM(low_accuracy_source)
  INTO   v_missing, v_suspect, v_lowacc FROM v_q5_location_quality;
  SELECT LISTAGG(country || ' ' || pct_needing_check || '%', ', ') WITHIN GROUP (ORDER BY pct_needing_check DESC)
  INTO   v_text
  FROM  (SELECT country, pct_needing_check FROM v_q5_location_quality
         WHERE facilities >= 100 ORDER BY pct_needing_check DESC FETCH FIRST 3 ROWS ONLY);
  say('Finding 3 - ' || TO_CHAR(v_missing + v_suspect + v_lowacc, 'FM999G999') || ' facility locations need checking',
      v_missing || ' have no coordinates, ' || v_suspect || ' lie far outside the rest of their country, and '
      || v_lowacc || ' come from low-accuracy sources (Encarta, Fallingrain, other). '
      || 'Countries most affected: ' || NVL(v_text, '-') || '. '
      || 'Facilities with missing or suspect locations are left out of nearest-facility results until an '
      || 'officer fixes them; low-accuracy ones are still shown but should be re-surveyed with GPS.');

  /* ---------- Finding 4: the same facility listed twice ---------- */
  SELECT NVL(SUM(rows_rejected), 0) INTO v_dups FROM v_finding_duplicates WHERE reason_code = 'DUPLICATE_SAME_PLACE';
  SELECT LISTAGG(country || ' (' || rows_rejected || ')', ', ') WITHIN GROUP (ORDER BY rows_rejected DESC)
  INTO   v_text
  FROM  (SELECT country, rows_rejected FROM v_finding_duplicates
         WHERE reason_code = 'DUPLICATE_SAME_PLACE' ORDER BY rows_rejected DESC FETCH FIRST 3 ROWS ONLY);
  say('Finding 4 - ' || v_dups || ' facilities were listed twice within 100 m',
      'They have the same country, name and type less than 100 m apart, so they are almost certainly '
      || 'one facility entered twice (business rule 2 rejected the copies). Most in: ' || NVL(v_text, '-') || '. '
      || 'Without this check, counts per region would be too high and patients could be sent to a "second" '
      || 'facility that does not exist.');

  /* ---------- Finding 5: coverage will fall as populations grow ----------
     Dynamic SQL, so this script still runs before the forecast view exists. */
  BEGIN
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM v_density_forecast' INTO v_n;
  EXCEPTION
    WHEN OTHERS THEN v_n := 0;          -- view not created yet
  END;
  IF v_n > 0 THEN
    EXECUTE IMMEDIATE
      'SELECT ROUND(AVG(linear_error_pct), 2), ROUND(AVG(cagr_error_pct), 2),
              COUNT(CASE WHEN chosen_method = ''LINEAR'' THEN 1 END),
              COUNT(CASE WHEN chosen_method = ''CAGR'' THEN 1 END)
       FROM v_density_forecast'
      INTO v_lin, v_cagr, v_lin_w, v_cagr_w;
    EXECUTE IMMEDIATE
      'SELECT LISTAGG(country || '' -'' || drop_pct || ''%'', '', '') WITHIN GROUP (ORDER BY drop_pct DESC)
       FROM (SELECT country, drop_pct FROM v_density_forecast ORDER BY drop_pct DESC FETCH FIRST 3 ROWS ONLY)'
      INTO v_text;
    say('Finding 5 - Without new facilities, coverage falls as populations grow',
        'Population forecasts for ' || v_n || ' countries show public facilities per 10,000 people falling '
        || 'fastest in: ' || NVL(v_text, '-') || '. Method comparison on the 5 hidden years: straight-line '
        || 'average error ' || v_lin || '%, constant growth rate ' || v_cagr || '% (better method in '
        || v_lin_w || ' and ' || v_cagr_w || ' countries). Officers receive an alert for every country '
        || 'whose coverage would fall by ' || kl_util.setting('DENSITY_DROP_ALERT_PCT') || '% or more.');
  ELSE
    say('Finding 5 - (run 15_population_forecast.sql first)', 'No forecast yet.');
  END IF;
END;
/
