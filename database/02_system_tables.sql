-- ============================================================
-- YOUTH EMPLOYMENT AND SKILLS GAP INTELLIGENCE SYSTEM
-- ORACLE DATABASE ROLES AND PRIVILEGES
-- ============================================================

-- IMPORTANT NOTES:
-- The source also contained earlier APP_ADMIN/APP_ANALYST/APP_USER role-creation and grant attempts, plus duplicate grants. The final C##APP_* role section is retained here because the project setup context identifies those as the roles used. CREATE ROLE statements will fail if the roles already exist; do not rerun blindly on your configured database. Run this script in the container required by your Oracle common-role configuration.

-- Common Oracle roles used by this project (run in the correct container as an authorised administrator)

CREATE ROLE C##APP_ADMIN CONTAINER=ALL;
CREATE ROLE C##APP_ANALYST CONTAINER=ALL;
CREATE ROLE C##APP_USER CONTAINER=ALL;

GRANT SELECT, INSERT, UPDATE, DELETE
ON APP_USERS TO C##APP_ADMIN;

GRANT SELECT, INSERT, UPDATE, DELETE
ON OCCUPATIONS TO C##APP_ADMIN;

GRANT SELECT, INSERT, UPDATE, DELETE
ON SKILLS TO C##APP_ADMIN;

GRANT SELECT ON OCCUPATIONS TO C##APP_ANALYST;
GRANT SELECT ON SKILLS TO C##APP_ANALYST;
GRANT SELECT ON OCCUPATION_SKILLS TO C##APP_ANALYST;

GRANT SELECT ON OCCUPATIONS TO C##APP_USER;
GRANT SELECT ON SKILLS TO C##APP_USER;

-- Session privileges for the common roles

GRANT CREATE SESSION TO C##APP_ADMIN;
GRANT CREATE SESSION TO C##APP_ANALYST;
GRANT CREATE SESSION TO C##APP_USER;
