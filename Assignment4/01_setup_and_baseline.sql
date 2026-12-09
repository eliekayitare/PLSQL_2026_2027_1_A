-- Assignment 4 — Phase 1: Setup and SQL Baseline
-- Name: David Iyera
-- ID:   28055
-- Course: INSY 8311 — Database Development with PL/SQL

-- 1.1 Create registrar log table
CREATE TABLE registrar_log (
    log_id     NUMBER PRIMARY KEY,
    action     VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id  NUMBER,
    details    VARCHAR2(400),
    logged_by  VARCHAR2(30) DEFAULT USER,
    logged_at  DATE DEFAULT SYSDATE,
    CONSTRAINT ck_registrar_log_action CHECK
      (action IN ('enroll','enroll_rejected','score','score_rejected','gpa_update'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

-- 1.2 Baseline SQL queries
-- TODO: Add your baseline SQL queries here
