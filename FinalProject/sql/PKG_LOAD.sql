--------------------------------------------------------
--  DDL for Package PKG_LOAD
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "STUDENT_SUPPORT"."PKG_LOAD" AS
  PROCEDURE run_load(p_user_id IN NUMBER, p_full IN VARCHAR2 DEFAULT 'N');
END pkg_load;
