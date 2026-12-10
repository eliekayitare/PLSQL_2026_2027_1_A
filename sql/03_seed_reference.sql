-- 03: reference data (roles, blood types, 30 districts, facilities, demo accounts). Run as BLOOD_BANK.
INSERT INTO roles (role_name) VALUES ('DONOR');
INSERT INTO roles (role_name) VALUES ('HOSPITAL_STAFF');
INSERT INTO roles (role_name) VALUES ('BLOOD_OFFICER');
INSERT INTO roles (role_name) VALUES ('ADMIN');

INSERT INTO blood_types (code, abo_group, is_rare) VALUES ('A+','A','N');
INSERT INTO blood_types (code, abo_group, is_rare) VALUES ('A-','A','N');
INSERT INTO blood_types (code, abo_group, is_rare) VALUES ('B+','B','N');
INSERT INTO blood_types (code, abo_group, is_rare) VALUES ('B-','B','Y');
INSERT INTO blood_types (code, abo_group, is_rare) VALUES ('AB+','AB','N');
INSERT INTO blood_types (code, abo_group, is_rare) VALUES ('AB-','AB','Y');
INSERT INTO blood_types (code, abo_group, is_rare) VALUES ('O+','O','N');
INSERT INTO blood_types (code, abo_group, is_rare) VALUES ('O-','O','N');

INSERT INTO districts (district_name, province) VALUES ('Gasabo','Kigali');
INSERT INTO districts (district_name, province) VALUES ('Kicukiro','Kigali');
INSERT INTO districts (district_name, province) VALUES ('Nyarugenge','Kigali');
INSERT INTO districts (district_name, province) VALUES ('Gisagara','Southern');
INSERT INTO districts (district_name, province) VALUES ('Huye','Southern');
INSERT INTO districts (district_name, province) VALUES ('Kamonyi','Southern');
INSERT INTO districts (district_name, province) VALUES ('Muhanga','Southern');
INSERT INTO districts (district_name, province) VALUES ('Nyamagabe','Southern');
INSERT INTO districts (district_name, province) VALUES ('Nyanza','Southern');
INSERT INTO districts (district_name, province) VALUES ('Nyaruguru','Southern');
INSERT INTO districts (district_name, province) VALUES ('Ruhango','Southern');
INSERT INTO districts (district_name, province) VALUES ('Karongi','Western');
INSERT INTO districts (district_name, province) VALUES ('Ngororero','Western');
INSERT INTO districts (district_name, province) VALUES ('Nyabihu','Western');
INSERT INTO districts (district_name, province) VALUES ('Nyamasheke','Western');
INSERT INTO districts (district_name, province) VALUES ('Rubavu','Western');
INSERT INTO districts (district_name, province) VALUES ('Rusizi','Western');
INSERT INTO districts (district_name, province) VALUES ('Rutsiro','Western');
INSERT INTO districts (district_name, province) VALUES ('Burera','Northern');
INSERT INTO districts (district_name, province) VALUES ('Gakenke','Northern');
INSERT INTO districts (district_name, province) VALUES ('Gicumbi','Northern');
INSERT INTO districts (district_name, province) VALUES ('Musanze','Northern');
INSERT INTO districts (district_name, province) VALUES ('Rulindo','Northern');
INSERT INTO districts (district_name, province) VALUES ('Bugesera','Eastern');
INSERT INTO districts (district_name, province) VALUES ('Gatsibo','Eastern');
INSERT INTO districts (district_name, province) VALUES ('Kayonza','Eastern');
INSERT INTO districts (district_name, province) VALUES ('Kirehe','Eastern');
INSERT INTO districts (district_name, province) VALUES ('Ngoma','Eastern');
INSERT INTO districts (district_name, province) VALUES ('Nyagatare','Eastern');
INSERT INTO districts (district_name, province) VALUES ('Rwamagana','Eastern');

-- Facility names are examples: edit to your own list
INSERT INTO hospitals (hospital_name, hospital_type, district_id)
  SELECT 'National Center for Blood Transfusion (NCBT)', 'BLOOD_BANK', district_id FROM districts WHERE district_name='Nyarugenge';
INSERT INTO hospitals (hospital_name, hospital_type, district_id)
  SELECT 'CHUK University Teaching Hospital', 'HOSPITAL', district_id FROM districts WHERE district_name='Nyarugenge';
INSERT INTO hospitals (hospital_name, hospital_type, district_id)
  SELECT 'King Faisal Hospital Kigali', 'HOSPITAL', district_id FROM districts WHERE district_name='Gasabo';
INSERT INTO hospitals (hospital_name, hospital_type, district_id)
  SELECT 'CHUB Butare Teaching Hospital', 'HOSPITAL', district_id FROM districts WHERE district_name='Huye';
INSERT INTO hospitals (hospital_name, hospital_type, district_id)
  SELECT 'Ruhengeri Referral Hospital', 'HOSPITAL', district_id FROM districts WHERE district_name='Musanze';

-- Demo accounts (no passwords in the DB: the Streamlit login is a demo picker; see README)
INSERT INTO app_users (username, full_name, role_id, hospital_id)
  SELECT 'admin_eric', 'Eric Admin', r.role_id, NULL FROM roles r WHERE r.role_name='ADMIN';
INSERT INTO app_users (username, full_name, role_id, hospital_id)
  SELECT 'officer_grace', 'Grace Officer', r.role_id, h.hospital_id FROM roles r, hospitals h
   WHERE r.role_name='BLOOD_OFFICER' AND h.hospital_type='BLOOD_BANK';
INSERT INTO app_users (username, full_name, role_id, hospital_id)
  SELECT 'officer_paul', 'Paul Officer', r.role_id, h.hospital_id FROM roles r, hospitals h
   WHERE r.role_name='BLOOD_OFFICER' AND h.hospital_type='BLOOD_BANK';
INSERT INTO app_users (username, full_name, role_id, hospital_id)
  SELECT 'staff_chuk', 'CHUK Staff', r.role_id, h.hospital_id FROM roles r, hospitals h
   WHERE r.role_name='HOSPITAL_STAFF' AND h.hospital_name LIKE 'CHUK%';
INSERT INTO app_users (username, full_name, role_id, hospital_id)
  SELECT 'staff_kfh', 'KFH Staff', r.role_id, h.hospital_id FROM roles r, hospitals h
   WHERE r.role_name='HOSPITAL_STAFF' AND h.hospital_name LIKE 'King Faisal%';
INSERT INTO app_users (username, full_name, role_id, hospital_id)
  SELECT 'donor_aline', 'Aline Donor', r.role_id, NULL FROM roles r WHERE r.role_name='DONOR';

COMMIT;
