-- Demo accounts (SYNTHETIC identities). Password for all: ChangeMe#2026  -> change before any real use.
SET SERVEROUTPUT ON
DECLARE
  l_rwa NUMBER; l_uga NUMBER; l_org1 NUMBER; l_org2 NUMBER;
BEGIN
  pkg_security.begin_system_job('SEED_USERS');
  SELECT country_id INTO l_rwa FROM countries WHERE iso3_code = 'RWA';
  SELECT country_id INTO l_uga FROM countries WHERE iso3_code = 'UGA';
  SELECT org_id INTO l_org1 FROM organisations WHERE org_name = 'Demo Relief Network';
  SELECT org_id INTO l_org2 FROM organisations WHERE org_name = 'Demo Health Alliance';
  pkg_security.create_user('admin1',   'Demo System Administrator', 'ChangeMe#2026', 'SYS_ADMIN',       NULL,   NULL);
  pkg_security.create_user('org1',     'Demo Organisation Officer', 'ChangeMe#2026', 'ORG_OFFICER',     l_org1, l_rwa);
  pkg_security.create_user('medic1',   'Demo Medical Officer RW',   'ChangeMe#2026', 'MEDICAL_OFFICER', l_org1, l_rwa);
  pkg_security.create_user('medic2',   'Demo Medical Officer UG',   'ChangeMe#2026', 'MEDICAL_OFFICER', l_org2, l_uga);
  pkg_security.create_user('social1',  'Demo Social Worker RW',     'ChangeMe#2026', 'SOCIAL_WORKER',   l_org1, l_rwa);
  pkg_security.create_user('social2',  'Demo Social Worker UG',     'ChangeMe#2026', 'SOCIAL_WORKER',   l_org2, l_uga);
  pkg_security.create_user('coord1',   'Demo Regional Coordinator', 'ChangeMe#2026', 'REGIONAL_COORD',  NULL,   l_rwa);
  pkg_security.create_user('analyst1', 'Demo Data Analyst',         'ChangeMe#2026', 'DATA_ANALYST',    NULL,   NULL);
  pkg_security.create_user('inactive1','Demo Inactive Account',     'ChangeMe#2026', 'SOCIAL_WORKER',   l_org1, l_rwa);
  UPDATE users_account SET status = 'INACTIVE' WHERE username = 'inactive1';
  pkg_security.end_system_job;
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Demo users created.');
END;
/
