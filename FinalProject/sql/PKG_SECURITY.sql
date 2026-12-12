--------------------------------------------------------
--  DDL for Package PKG_SECURITY
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "STUDENT_SUPPORT"."PKG_SECURITY" AS
  e_user_not_found   EXCEPTION;
  e_account_inactive EXCEPTION;
  e_not_allowed      EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_user_not_found,   -20001);
  PRAGMA EXCEPTION_INIT(e_account_inactive, -20002);
  PRAGMA EXCEPTION_INIT(e_not_allowed,      -20003);

  FUNCTION  get_role(p_user_id NUMBER) RETURN VARCHAR2;
  PROCEDURE require_active(p_user_id NUMBER);
  PROCEDURE require_role(p_user_id NUMBER, p_allowed VARCHAR2);
END pkg_security;
