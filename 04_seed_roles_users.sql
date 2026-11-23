-- 04_seed_roles_users.sql
-- The 3 roles and 4 sample users (fictional names).
-- Small reference data, typed by hand. Run in the FINAL_PROJECT connection with F5.

-- Roles
INSERT INTO roles (role_id, role_name, description)
VALUES (1, 'DATABASE_MANAGER', 'Loads the data once, fixes data problems, manages and deactivates accounts');

INSERT INTO roles (role_id, role_name, description)
VALUES (2, 'POLICYMAKER', 'Views data, asks questions, sets alert thresholds, marks priority products');

INSERT INTO roles (role_id, role_name, description)
VALUES (3, 'LOCAL_MANUFACTURER', 'Views data, asks questions, keeps a personal watchlist');

-- Users (user_id is generated automatically; the first user gets 1)
INSERT INTO app_users (username, full_name, role_id, is_active)
VALUES ('dbmanager', 'Eric Habimana', 1, 'Y');

INSERT INTO app_users (username, full_name, role_id, is_active)
VALUES ('policy1', 'Grace Mukamana', 2, 'Y');

INSERT INTO app_users (username, full_name, role_id, is_active)
VALUES ('maker1', 'Patrick Niyonzima', 3, 'Y');

-- Inactive account, used to show that rule 6 blocks every action
INSERT INTO app_users (username, full_name, role_id, is_active)
VALUES ('maker2', 'Diane Ingabire', 3, 'N');

COMMIT;
