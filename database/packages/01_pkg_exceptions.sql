-- Custom exceptions mapped to ORA-20001..20010 (one per business rule / failure type)
CREATE OR REPLACE PACKAGE pkg_exceptions AS
  e_not_authenticated  EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_authenticated, -20001); -- Rule 1
  e_inactive_account   EXCEPTION; PRAGMA EXCEPTION_INIT(e_inactive_account,  -20002); -- Rule 1
  e_permission_denied  EXCEPTION; PRAGMA EXCEPTION_INIT(e_permission_denied, -20003); -- Rule 2
  e_out_of_scope       EXCEPTION; PRAGMA EXCEPTION_INIT(e_out_of_scope,      -20004); -- Rule 2
  e_duplicate_assist   EXCEPTION; PRAGMA EXCEPTION_INIT(e_duplicate_assist,  -20005); -- Rule 5
  e_invalid_quantity   EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_quantity,  -20006); -- Rule 4
  e_invalid_closure    EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_closure,   -20007); -- Rule 7
  e_invalid_context    EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_context,   -20008); -- Rule 3
  e_invalid_data       EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_data,      -20009); -- Rule 8
  e_sensitive_data     EXCEPTION; PRAGMA EXCEPTION_INIT(e_sensitive_data,    -20010); -- Rule 6
END pkg_exceptions;
/
