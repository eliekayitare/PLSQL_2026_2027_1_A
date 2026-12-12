--------------------------------------------------------
--  DDL for Package PKG_APP
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "STUDENT_SUPPORT"."PKG_APP" AS
  -- Custom exceptions of this package
  e_bad_format   EXCEPTION;   -- date typed in the wrong format
  e_unknown_view EXCEPTION;   -- view name not found
  PRAGMA EXCEPTION_INIT(e_bad_format,   -20080);
  PRAGMA EXCEPTION_INIT(e_unknown_view, -20081);

  -- ---------- Any logged-in user ----------
  PROCEDURE list_services(p_username VARCHAR2);

  -- ---------- Student ----------
  PROCEDURE student_open_slots(p_username VARCHAR2, p_service_id NUMBER);
  PROCEDURE student_book(p_username VARCHAR2, p_slot_id NUMBER,
                         p_service_id NUMBER, p_notes VARCHAR2 DEFAULT NULL);
  PROCEDURE student_my_appointments(p_username VARCHAR2, p_rows NUMBER DEFAULT 10);
  PROCEDURE student_my_alerts(p_username VARCHAR2);

  -- ---------- Student, lecturer, support, admin (pkg_booking decides) ----------
  PROCEDURE cancel_appointment(p_username VARCHAR2, p_appointment_id NUMBER,
                               p_reason VARCHAR2);

  -- ---------- Lecturer and support staff ----------
  PROCEDURE staff_create_slot(p_username VARCHAR2, p_start VARCHAR2, p_end VARCHAR2);
  PROCEDURE staff_my_slots(p_username VARCHAR2, p_rows NUMBER DEFAULT 10);
  PROCEDURE staff_my_appointments(p_username VARCHAR2, p_rows NUMBER DEFAULT 10);
  PROCEDURE staff_mark(p_username VARCHAR2, p_appointment_id NUMBER, p_status VARCHAR2);

  -- ---------- Lecturer ----------
  PROCEDURE lecturer_my_modules(p_username VARCHAR2);

  -- ---------- Admin ----------
  PROCEDURE admin_list_users(p_username VARCHAR2);
  PROCEDURE admin_create_staff(p_username VARCHAR2, p_new_username VARCHAR2,
                               p_full_name VARCHAR2, p_email VARCHAR2,
                               p_role VARCHAR2, p_department VARCHAR2);
  PROCEDURE admin_create_service(p_username VARCHAR2, p_name VARCHAR2,
                                 p_category VARCHAR2, p_minutes NUMBER);
  PROCEDURE admin_assign_service(p_username VARCHAR2, p_staff_username VARCHAR2,
                                 p_service_id NUMBER);
  PROCEDURE admin_assign_module(p_username VARCHAR2, p_lecturer_username VARCHAR2,
                                p_module VARCHAR2, p_presentation VARCHAR2);
  PROCEDURE admin_set_status(p_username VARCHAR2, p_target_username VARCHAR2,
                             p_status VARCHAR2);
  PROCEDURE admin_all_appointments(p_username VARCHAR2, p_rows NUMBER DEFAULT 15);
  PROCEDURE admin_audit_log(p_username VARCHAR2, p_rows NUMBER DEFAULT 10);

  -- ---------- Analytics (read-only, views only) ----------
  PROCEDURE list_views(p_username VARCHAR2);
  PROCEDURE show_view(p_username VARCHAR2, p_view VARCHAR2, p_rows NUMBER DEFAULT 15);
END pkg_app;
