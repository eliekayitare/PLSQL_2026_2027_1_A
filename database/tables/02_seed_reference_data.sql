-- Reference data. Operational names below are FICTIONAL / SYNTHETIC placeholders.
INSERT INTO roles (role_code, role_name, description) VALUES ('SYS_ADMIN','System Administrator','Accounts, roles, reference data, audit');
INSERT INTO roles (role_code, role_name, description) VALUES ('ORG_OFFICER','Humanitarian Organisation Officer','Programmes, locations, activities');
INSERT INTO roles (role_code, role_name, description) VALUES ('MEDICAL_OFFICER','Medical Officer','Health needs, referrals, health activities');
INSERT INTO roles (role_code, role_name, description) VALUES ('SOCIAL_WORKER','Social Worker','Social requests, distributions, follow-up');
INSERT INTO roles (role_code, role_name, description) VALUES ('REGIONAL_COORD','Regional Coordinator','Regional dashboards, alerts, reports');
INSERT INTO roles (role_code, role_name, description) VALUES ('DATA_ANALYST','Data Analyst','De-identified analytical views only');

INSERT INTO permissions (permission_code, description) VALUES ('USER_MANAGE','Create/deactivate accounts, assign roles');
INSERT INTO permissions (permission_code, description) VALUES ('REF_DATA_MANAGE','Manage countries/regions/settings');
INSERT INTO permissions (permission_code, description) VALUES ('AUDIT_READ','Read audit history');
INSERT INTO permissions (permission_code, description) VALUES ('PROGRAMME_WRITE','Register programmes and locations');
INSERT INTO permissions (permission_code, description) VALUES ('ACTIVITY_WRITE','Record humanitarian activities');
INSERT INTO permissions (permission_code, description) VALUES ('HEALTH_READ','Read identifiable medical information');
INSERT INTO permissions (permission_code, description) VALUES ('HEALTH_WRITE','Record health needs and referrals');
INSERT INTO permissions (permission_code, description) VALUES ('SOCIAL_READ','Read social-assistance records');
INSERT INTO permissions (permission_code, description) VALUES ('SOCIAL_WRITE','Record social requests and distributions');
INSERT INTO permissions (permission_code, description) VALUES ('DUPLICATE_EXCEPTION','Record documented duplicate-assistance exceptions');
INSERT INTO permissions (permission_code, description) VALUES ('REGION_REPORT','Regional dashboards and alerts');
INSERT INTO permissions (permission_code, description) VALUES ('ANALYTICS_READ','Read de-identified analytical views');

-- Role -> permission matrix (Rule 2). Medical has NO social write; Social has NO health read.
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='SYS_ADMIN'
  AND p.permission_code IN ('USER_MANAGE','REF_DATA_MANAGE','AUDIT_READ');
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='ORG_OFFICER'
  AND p.permission_code IN ('PROGRAMME_WRITE','ACTIVITY_WRITE','ANALYTICS_READ');
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='MEDICAL_OFFICER'
  AND p.permission_code IN ('HEALTH_READ','HEALTH_WRITE','ACTIVITY_WRITE','ANALYTICS_READ');
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='SOCIAL_WORKER'
  AND p.permission_code IN ('SOCIAL_READ','SOCIAL_WRITE','DUPLICATE_EXCEPTION','ACTIVITY_WRITE');
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='REGIONAL_COORD'
  AND p.permission_code IN ('REGION_REPORT','SOCIAL_READ','ANALYTICS_READ');
INSERT INTO role_permissions SELECT r.role_id, p.permission_id FROM roles r, permissions p WHERE r.role_code='DATA_ANALYST'
  AND p.permission_code IN ('ANALYTICS_READ');

INSERT INTO system_settings VALUES ('UNMET_THRESHOLD','50','Pending requests per region that trigger a coordinator alert');
INSERT INTO system_settings VALUES ('MAX_FAILED_LOGINS','5','Failed logins before account is LOCKED');
INSERT INTO system_settings VALUES ('SESSION_MINUTES','60','Web session lifetime');

INSERT INTO measurement_units (unit_code, unit_name) VALUES ('KG','Kilograms');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('LITRE','Litres');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('PIECE','Pieces / items');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('KIT','Kits');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('DOSE','Doses');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('SESSION','Sessions / visits');
INSERT INTO measurement_units (unit_code, unit_name) VALUES ('PLACE','School places');

INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('VACCINATION','Vaccination','HEALTH');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('NUTRITION','Nutrition monitoring','HEALTH');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('GEN_HEALTH','General medical care','HEALTH');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('FOOD','Food assistance','SOCIAL');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('WATER','Clean water & sanitation','SOCIAL');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('SHELTER','Shelter assistance','SOCIAL');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('EDUCATION','Educational support','SOCIAL');
INSERT INTO assistance_categories (category_code, category_name, pillar) VALUES ('ESSENTIALS','Essential items','SOCIAL');

-- Great Lakes focus countries (ISO3). Other countries are added by the UNHCR cleaning procedure.
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('BDI','Burundi','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('COD','Dem. Rep. of the Congo','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('KEN','Kenya','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('RWA','Rwanda','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('SSD','South Sudan','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('TZA','United Rep. of Tanzania','Y');
INSERT INTO countries (iso3_code, country_name, is_great_lakes) VALUES ('UGA','Uganda','Y');

-- Operational regions (synthetic administrative areas used for operational demo data)
INSERT INTO regions (country_id, region_name) SELECT country_id,'Eastern Province'  FROM countries WHERE iso3_code='RWA';
INSERT INTO regions (country_id, region_name) SELECT country_id,'Southern Province' FROM countries WHERE iso3_code='RWA';
INSERT INTO regions (country_id, region_name) SELECT country_id,'Western Uganda'    FROM countries WHERE iso3_code='UGA';
INSERT INTO regions (country_id, region_name) SELECT country_id,'West Nile'         FROM countries WHERE iso3_code='UGA';
INSERT INTO regions (country_id, region_name) SELECT country_id,'North Kivu'        FROM countries WHERE iso3_code='COD';
INSERT INTO regions (country_id, region_name) SELECT country_id,'Kigoma Region'     FROM countries WHERE iso3_code='TZA';
INSERT INTO regions (country_id, region_name) SELECT country_id,'Turkana County'    FROM countries WHERE iso3_code='KEN';
INSERT INTO regions (country_id, region_name) SELECT country_id,'Ngozi Province'    FROM countries WHERE iso3_code='BDI';

-- Fictional organisations (SYNTHETIC)
INSERT INTO organisations (org_name, org_type, country_id) SELECT 'Demo Relief Network','INGO', country_id FROM countries WHERE iso3_code='RWA';
INSERT INTO organisations (org_name, org_type, country_id) SELECT 'Demo Health Alliance','NGO', country_id FROM countries WHERE iso3_code='UGA';
INSERT INTO organisations (org_name, org_type, country_id) SELECT 'Demo Community Aid','COMMUNITY', country_id FROM countries WHERE iso3_code='COD';
COMMIT;
