-- 07_seed_users.sql
-- Purpose: insert data in one of the four roles 
-- Run as TRADE_APP.

INSERT INTO app_role (role_id, role_name) VALUES (seq_app_role.NEXTVAL, 'Administrator');
INSERT INTO app_role (role_id, role_name) VALUES (seq_app_role.NEXTVAL, 'Trade Officer');
INSERT INTO app_role (role_id, role_name) VALUES (seq_app_role.NEXTVAL, 'Food Security Analyst');
INSERT INTO app_role (role_id, role_name) VALUES (seq_app_role.NEXTVAL, 'Trader');

INSERT INTO app_user (user_id, username, role_id, is_active)
SELECT seq_app_user.NEXTVAL, 'admin1', role_id, 'Y' FROM app_role WHERE role_name = 'Administrator';
INSERT INTO app_user (user_id, username, role_id, is_active)
SELECT seq_app_user.NEXTVAL, 'officer1', role_id, 'Y' FROM app_role WHERE role_name = 'Trade Officer';
INSERT INTO app_user (user_id, username, role_id, is_active)
SELECT seq_app_user.NEXTVAL, 'analyst1', role_id, 'Y' FROM app_role WHERE role_name = 'Food Security Analyst';
INSERT INTO app_user (user_id, username, role_id, is_active)
SELECT seq_app_user.NEXTVAL, 'trader1', role_id, 'Y' FROM app_role WHERE role_name = 'Trader';
INSERT INTO app_user (user_id, username, role_id, is_active)
SELECT seq_app_user.NEXTVAL, 'oldofficer', role_id, 'N' FROM app_role WHERE role_name = 'Trade Officer';

COMMIT;

