--------------------------------------------------------
--  DDL for Package Body PKG_SECURITY
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STUDENT_SUPPORT"."PKG_SECURITY" AS

  PROCEDURE load_user(p_user_id NUMBER, p_role OUT VARCHAR2, p_status OUT VARCHAR2) IS
  BEGIN
    SELECT r.role_name, u.status INTO p_role, p_status
    FROM users u JOIN roles r ON r.role_id = u.role_id
    WHERE u.user_id = p_user_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001,
        'Access denied: user ' || NVL(TO_CHAR(p_user_id), 'NULL') || ' does not exist.');
  END load_user;

  FUNCTION get_role(p_user_id NUMBER) RETURN VARCHAR2 IS
    v_role VARCHAR2(20); v_status VARCHAR2(10);
  BEGIN
    load_user(p_user_id, v_role, v_status);
    RETURN v_role;
  END get_role;

  PROCEDURE require_active(p_user_id NUMBER) IS
    v_role VARCHAR2(20); v_status VARCHAR2(10);
  BEGIN
    load_user(p_user_id, v_role, v_status);
    IF v_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20002,
        'Access denied: the account of user ' || p_user_id || ' is inactive.');
    END IF;
  END require_active;

  PROCEDURE require_role(p_user_id NUMBER, p_allowed VARCHAR2) IS
    v_role VARCHAR2(20); v_status VARCHAR2(10);
  BEGIN
    load_user(p_user_id, v_role, v_status);
    IF v_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20002,
        'Access denied: the account of user ' || p_user_id || ' is inactive.');
    END IF;
    IF INSTR(',' || p_allowed || ',', ',' || v_role || ',') = 0 THEN
      RAISE_APPLICATION_ERROR(-20003,
        'Access denied: role ' || v_role || ' cannot perform this action (allowed: '
        || p_allowed || ').');
    END IF;
    DBMS_SESSION.SET_IDENTIFIER('user_id=' || p_user_id);
  END require_role;

END pkg_security;
