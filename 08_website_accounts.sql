-- ==========================================================
-- 08_website_accounts.sql : Website Login Credentials
-- ==========================================================

CREATE TABLE website_credentials (
    user_id NUMBER PRIMARY KEY,
    password_hash VARCHAR2(512) NOT NULL,
    CONSTRAINT fk_web_credential_user
        FOREIGN KEY (user_id) REFERENCES app_users(user_id)
);