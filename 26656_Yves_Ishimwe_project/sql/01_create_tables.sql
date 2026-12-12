-- =====================================================================
-- MindCheck Rwanda - 01_create_tables.sql
-- INSY 8311 Final Project | Oracle 21c XE (PDB: XEPDB1)
-- Run as the project user (e.g. MINDCHECK), not SYS.
-- Staging table for the raw CSV is created later (02_staging.sql),
-- once the real column names are known.
-- =====================================================================

-- ---------- Re-run helper: drop in reverse dependency order ----------
BEGIN
  FOR t IN (SELECT column_value AS name FROM TABLE(sys.odcivarchar2list(
      'AUDIT_LOG','REJECTED_ROWS','COUNSELLOR_NOTES','ALERTS','CASES',
      'RECOMMENDATIONS','CHAT_MESSAGES','RESULTS','ANSWERS','SCREENINGS',
      'SEVERITY_BANDS','QUESTIONS','RESPONDENTS','USERS','ROLES'))) LOOP
    BEGIN
      EXECUTE IMMEDIATE 'DROP TABLE ' || t.name || ' CASCADE CONSTRAINTS PURGE';
    EXCEPTION WHEN OTHERS THEN
      IF SQLCODE != -942 THEN RAISE; END IF;   -- ignore "table does not exist"
    END;
  END LOOP;
END;
/

-- ---------- 1. ROLES ----------
CREATE TABLE roles (
  role_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  role_name  VARCHAR2(20) NOT NULL,
  CONSTRAINT pk_roles PRIMARY KEY (role_id),
  CONSTRAINT uq_roles_name UNIQUE (role_name),
  CONSTRAINT ck_roles_name CHECK (role_name IN ('CITIZEN','COUNSELLOR','ADMIN'))
);

-- ---------- 2. USERS ----------
CREATE TABLE users (
  user_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  full_name   VARCHAR2(100) NOT NULL,
  email       VARCHAR2(120) NOT NULL,
  role_id     NUMBER NOT NULL,
  is_active   CHAR(1) DEFAULT 'Y' NOT NULL,
  created_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_users PRIMARY KEY (user_id),
  CONSTRAINT uq_users_email UNIQUE (email),
  CONSTRAINT fk_users_role FOREIGN KEY (role_id) REFERENCES roles (role_id),
  CONSTRAINT ck_users_active CHECK (is_active IN ('Y','N'))
);

-- ---------- 3. RESPONDENTS (people behind screenings: dataset or chatbot) ----------
CREATE TABLE respondents (
  respondent_id  NUMBER GENERATED ALWAYS AS IDENTITY,
  source         VARCHAR2(10) NOT NULL,          -- DATASET or CHATBOT
  user_id        NUMBER,                         -- only for chatbot users
  country        VARCHAR2(60),
  age            NUMBER(3),
  gender         VARCHAR2(20),
  education      VARCHAR2(40),
  CONSTRAINT pk_respondents PRIMARY KEY (respondent_id),
  CONSTRAINT fk_resp_user FOREIGN KEY (user_id) REFERENCES users (user_id),
  CONSTRAINT ck_resp_source CHECK (source IN ('DATASET','CHATBOT')),
  CONSTRAINT ck_resp_age CHECK (age IS NULL OR age BETWEEN 10 AND 100),
  CONSTRAINT ck_resp_user_src CHECK (
       (source = 'CHATBOT' AND user_id IS NOT NULL)
    OR (source = 'DATASET' AND user_id IS NULL))
);

-- ---------- 4. QUESTIONS (the 42 DASS items) ----------
CREATE TABLE questions (
  question_no    NUMBER(2) NOT NULL,
  question_text  VARCHAR2(300) NOT NULL,
  subscale       CHAR(1) NOT NULL,               -- D, A or S
  CONSTRAINT pk_questions PRIMARY KEY (question_no),
  CONSTRAINT ck_q_no CHECK (question_no BETWEEN 1 AND 42),
  CONSTRAINT ck_q_subscale CHECK (subscale IN ('D','A','S'))
);

-- ---------- 5. SEVERITY_BANDS (cut-offs live in data, not in code) ----------
CREATE TABLE severity_bands (
  band_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  subscale    CHAR(1) NOT NULL,
  band_name   VARCHAR2(20) NOT NULL,
  min_score   NUMBER(3) NOT NULL,
  max_score   NUMBER(3) NOT NULL,
  CONSTRAINT pk_bands PRIMARY KEY (band_id),
  CONSTRAINT uq_bands UNIQUE (subscale, band_name),
  CONSTRAINT ck_band_subscale CHECK (subscale IN ('D','A','S')),
  CONSTRAINT ck_band_name CHECK (band_name IN
     ('NORMAL','MILD','MODERATE','SEVERE','EXTREMELY SEVERE')),
  CONSTRAINT ck_band_range CHECK (min_score <= max_score)
);

-- ---------- 6. SCREENINGS (one attempt at the questionnaire) ----------
CREATE TABLE screenings (
  screening_id        NUMBER GENERATED ALWAYS AS IDENTITY,
  respondent_id       NUMBER NOT NULL,
  status              VARCHAR2(12) DEFAULT 'IN_PROGRESS' NOT NULL,
  started_at          TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  completed_at        TIMESTAMP,
  completion_seconds  NUMBER,
  CONSTRAINT pk_screenings PRIMARY KEY (screening_id),
  CONSTRAINT fk_scr_resp FOREIGN KEY (respondent_id) REFERENCES respondents (respondent_id),
  CONSTRAINT ck_scr_status CHECK (status IN ('IN_PROGRESS','COMPLETED','ABANDONED')),
  CONSTRAINT ck_scr_done CHECK (status <> 'COMPLETED' OR completed_at IS NOT NULL)
);

-- ---------- 7. ANSWERS (one row per question per screening) ----------
CREATE TABLE answers (
  screening_id  NUMBER NOT NULL,
  question_no   NUMBER(2) NOT NULL,
  answer_value  NUMBER(1) NOT NULL,              -- stored on 0..3 scale
  answered_at   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_answers PRIMARY KEY (screening_id, question_no),
  CONSTRAINT fk_ans_scr FOREIGN KEY (screening_id) REFERENCES screenings (screening_id),
  CONSTRAINT fk_ans_q FOREIGN KEY (question_no) REFERENCES questions (question_no),
  CONSTRAINT ck_ans_value CHECK (answer_value BETWEEN 0 AND 3)
);

-- ---------- 8. RESULTS (calculated by PL/SQL, never typed by hand) ----------
CREATE TABLE results (
  screening_id   NUMBER NOT NULL,
  dep_score      NUMBER(3),
  anx_score      NUMBER(3),
  str_score      NUMBER(3),
  dep_band_id    NUMBER,
  anx_band_id    NUMBER,
  str_band_id    NUMBER,
  calculated_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_results PRIMARY KEY (screening_id),
  CONSTRAINT fk_res_scr FOREIGN KEY (screening_id) REFERENCES screenings (screening_id),
  CONSTRAINT fk_res_dep FOREIGN KEY (dep_band_id) REFERENCES severity_bands (band_id),
  CONSTRAINT fk_res_anx FOREIGN KEY (anx_band_id) REFERENCES severity_bands (band_id),
  CONSTRAINT fk_res_str FOREIGN KEY (str_band_id) REFERENCES severity_bands (band_id),
  CONSTRAINT ck_res_scores CHECK (
        dep_score BETWEEN 0 AND 42 AND anx_score BETWEEN 0 AND 42
    AND str_score BETWEEN 0 AND 42)
);

-- ---------- 9. CHAT_MESSAGES (the conversation log) ----------
CREATE TABLE chat_messages (
  message_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  screening_id  NUMBER NOT NULL,
  sender        VARCHAR2(4) NOT NULL,
  message_text  VARCHAR2(1000) NOT NULL,
  sent_at       TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_chat PRIMARY KEY (message_id),
  CONSTRAINT fk_chat_scr FOREIGN KEY (screening_id) REFERENCES screenings (screening_id),
  CONSTRAINT ck_chat_sender CHECK (sender IN ('BOT','USER'))
);

-- ---------- 10. RECOMMENDATIONS (advice text per severity band) ----------
CREATE TABLE recommendations (
  rec_id       NUMBER GENERATED ALWAYS AS IDENTITY,
  band_id      NUMBER NOT NULL,
  advice_text  VARCHAR2(1000) NOT NULL,
  seek_help    CHAR(1) DEFAULT 'N' NOT NULL,     -- Y = show "talk to a professional"
  CONSTRAINT pk_recs PRIMARY KEY (rec_id),
  CONSTRAINT fk_rec_band FOREIGN KEY (band_id) REFERENCES severity_bands (band_id),
  CONSTRAINT ck_rec_help CHECK (seek_help IN ('Y','N'))
);

-- ---------- 11. CASES (follow-up for at-risk screenings) ----------
CREATE TABLE cases (
  case_id        NUMBER GENERATED ALWAYS AS IDENTITY,
  screening_id   NUMBER NOT NULL,
  counsellor_id  NUMBER,
  status         VARCHAR2(12) DEFAULT 'OPEN' NOT NULL,
  opened_at      TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  closed_at      TIMESTAMP,
  CONSTRAINT pk_cases PRIMARY KEY (case_id),
  CONSTRAINT uq_cases_scr UNIQUE (screening_id),
  CONSTRAINT fk_case_scr FOREIGN KEY (screening_id) REFERENCES screenings (screening_id),
  CONSTRAINT fk_case_couns FOREIGN KEY (counsellor_id) REFERENCES users (user_id),
  CONSTRAINT ck_case_status CHECK (status IN ('OPEN','IN_PROGRESS','CLOSED')),
  CONSTRAINT ck_case_closed CHECK (status <> 'CLOSED' OR closed_at IS NOT NULL)
);

-- ---------- 12. ALERTS (created automatically by triggers) ----------
CREATE TABLE alerts (
  alert_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  screening_id  NUMBER NOT NULL,
  alert_type    VARCHAR2(30) NOT NULL,
  alert_message VARCHAR2(300) NOT NULL,
  is_read       CHAR(1) DEFAULT 'N' NOT NULL,
  created_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_alerts PRIMARY KEY (alert_id),
  CONSTRAINT fk_alert_scr FOREIGN KEY (screening_id) REFERENCES screenings (screening_id),
  CONSTRAINT ck_alert_read CHECK (is_read IN ('Y','N'))
);

-- ---------- 13. COUNSELLOR_NOTES ----------
CREATE TABLE counsellor_notes (
  note_id        NUMBER GENERATED ALWAYS AS IDENTITY,
  case_id        NUMBER NOT NULL,
  counsellor_id  NUMBER NOT NULL,
  note_text      VARCHAR2(1000) NOT NULL,
  created_at     TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_notes PRIMARY KEY (note_id),
  CONSTRAINT fk_note_case FOREIGN KEY (case_id) REFERENCES cases (case_id),
  CONSTRAINT fk_note_couns FOREIGN KEY (counsellor_id) REFERENCES users (user_id)
);

-- ---------- 14. AUDIT_LOG (who changed what and when) ----------
CREATE TABLE audit_log (
  log_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  table_name  VARCHAR2(30) NOT NULL,
  record_id   VARCHAR2(40),
  action      VARCHAR2(10) NOT NULL,
  old_value   VARCHAR2(500),
  new_value   VARCHAR2(500),
  changed_by  VARCHAR2(60) DEFAULT USER NOT NULL,
  changed_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_audit PRIMARY KEY (log_id),
  CONSTRAINT ck_audit_action CHECK (action IN ('INSERT','UPDATE','DELETE'))
);

-- ---------- 15. REJECTED_ROWS (bad data kept, with the reason) ----------
CREATE TABLE rejected_rows (
  reject_id       NUMBER GENERATED ALWAYS AS IDENTITY,
  source_row_no   NUMBER,
  reject_reason   VARCHAR2(200) NOT NULL,
  raw_data        CLOB,
  rejected_at     TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_rejected PRIMARY KEY (reject_id)
);

-- ---------- Indexes on foreign keys used in joins/reports ----------
CREATE INDEX ix_users_role     ON users (role_id);
CREATE INDEX ix_scr_resp       ON screenings (respondent_id);
CREATE INDEX ix_res_dep        ON results (dep_band_id);
CREATE INDEX ix_case_couns     ON cases (counsellor_id);
CREATE INDEX ix_alert_scr      ON alerts (screening_id);
CREATE INDEX ix_resp_country   ON respondents (country);

-- ---------- Seed roles (the only data this file inserts) ----------
INSERT INTO roles (role_name) VALUES ('CITIZEN');
INSERT INTO roles (role_name) VALUES ('COUNSELLOR');
INSERT INTO roles (role_name) VALUES ('ADMIN');
COMMIT;
