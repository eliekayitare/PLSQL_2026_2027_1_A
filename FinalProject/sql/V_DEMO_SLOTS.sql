--------------------------------------------------------
--  DDL for View V_DEMO_SLOTS
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_DEMO_SLOTS" ("SLOT_ID", "STAFF", "SLOT_START", "SLOT_END", "STATUS") AS 
  SELECT s.slot_id, u.full_name AS staff, s.slot_start, s.slot_end, s.status
FROM availability_slots s
JOIN users u ON u.user_id = s.staff_user_id
WHERE s.slot_start >= DATE '2026-12-14'
  AND s.staff_user_id IN (28787, 28788, 28790, 28791)
