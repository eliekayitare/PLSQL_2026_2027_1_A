--------------------------------------------------------
--  DDL for View V_DEMO_ACCOUNTS
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_DEMO_ACCOUNTS" ("USER_ID", "FULL_NAME", "USERNAME", "ROLE", "STATUS") AS 
  SELECT user_id, full_name, username,
       CASE role_id WHEN 1 THEN 'STUDENT' WHEN 2 THEN 'LECTURER'
                    WHEN 3 THEN 'SUPPORT' WHEN 4 THEN 'ADMIN' END AS role,
       status
FROM users
WHERE user_id IN (1, 2, 4, 28786, 28787, 28788, 28790, 28791)
