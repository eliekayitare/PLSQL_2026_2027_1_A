-- 09: DEMO operational data (not part of the real dataset). Run after the real data is loaded.
-- Registers 15 demo donors per blood type ("Demo Donor 0001"...), and 12 of each give blood today,
-- all through the normal procedures, so every rule and trigger fires. Stock is created by the triggers.
-- The other 3 donors per type stay eligible for the demo of rule R1 and Q2.
DECLARE
  TYPE t_codes IS TABLE OF VARCHAR2(3);
  l_codes   t_codes := t_codes('A+','A-','B+','B-','AB+','AB-','O+','O-');
  l_officer NUMBER := pkg_security.user_id_of('officer_grace');
  l_bank    NUMBER;
  l_donor   NUMBER;
  l_don     NUMBER;
  l_dist    VARCHAR2(60);
  l_k       NUMBER := 0;
  l_n       NUMBER := 0;
BEGIN
  DBMS_OUTPUT.DISABLE;                      -- keep the log short
  DBMS_RANDOM.SEED(42);                     -- same demo data every time
  SELECT hospital_id INTO l_bank FROM hospitals WHERE hospital_type = 'BLOOD_BANK' FETCH FIRST 1 ROWS ONLY;
  FOR t IN 1 .. l_codes.COUNT LOOP
    FOR i IN 1 .. 15 LOOP
      l_k := l_k + 1;
      SELECT district_name INTO l_dist
        FROM (SELECT district_name FROM districts ORDER BY DBMS_RANDOM.VALUE) WHERE ROWNUM = 1;
      pkg_donor.register_donor(l_officer, 'DEMO-' || LPAD(l_k, 4, '0'), 'Demo Donor ' || LPAD(l_k, 4, '0'),
                               CASE WHEN MOD(l_k, 2) = 0 THEN 'F' ELSE 'M' END,
                               ADD_MONTHS(TRUNC(SYSDATE), -12 * TRUNC(DBMS_RANDOM.VALUE(20, 60))),
                               l_codes(t), l_dist, NULL, l_donor);
      IF i <= 12 THEN
        pkg_donor.record_donation(l_officer, l_donor, l_bank, 450, TRUNC(SYSDATE), l_don);
        pkg_donor.verify_donation(l_officer, l_don);
        l_n := l_n + 1;
      END IF;
    END LOOP;
  END LOOP;
  -- link the demo donor account to a donor record (the Donor page needs it)
  pkg_donor.register_donor(pkg_security.user_id_of('donor_aline'), 'DEMO-ALINE', 'Aline Donor', 'F',
                           ADD_MONTHS(TRUNC(SYSDATE), -12 * 28), 'O+', 'Gasabo', NULL, l_donor);
  COMMIT;
  DBMS_OUTPUT.ENABLE(NULL);
  DBMS_OUTPUT.PUT_LINE(l_k || ' demo donors registered, ' || l_n || ' donations verified: stock created.');
END;
/
