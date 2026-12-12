--------------------------------------------------------
--  DDL for Package PKG_ADMIN
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "STUDENT_SUPPORT"."PKG_ADMIN" AS
  PROCEDURE create_staff(p_actor NUMBER, p_username VARCHAR2, p_full_name VARCHAR2,
                         p_email VARCHAR2, p_role VARCHAR2, p_department VARCHAR2,
                         p_user_id OUT NUMBER);
  PROCEDURE create_service(p_actor NUMBER, p_name VARCHAR2, p_category VARCHAR2,
                           p_minutes NUMBER, p_service_id OUT NUMBER);
  PROCEDURE assign_service(p_actor NUMBER, p_staff_id NUMBER, p_service_id NUMBER);
  PROCEDURE assign_module(p_actor NUMBER, p_lecturer_id NUMBER,
                          p_module VARCHAR2, p_presentation VARCHAR2);
  PROCEDURE set_account_status(p_actor NUMBER, p_user_id NUMBER, p_status VARCHAR2);
END pkg_admin;
