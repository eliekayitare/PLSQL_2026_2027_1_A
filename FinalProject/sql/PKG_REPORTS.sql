--------------------------------------------------------
--  DDL for Package PKG_REPORTS
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "STUDENT_SUPPORT"."PKG_REPORTS" AS
  PROCEDURE my_appointments(p_actor NUMBER, p_cur OUT SYS_REFCURSOR);
END pkg_reports;
