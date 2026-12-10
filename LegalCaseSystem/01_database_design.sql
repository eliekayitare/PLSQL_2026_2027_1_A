
SET SERVEROUTPUT ON

BEGIN
    FOR t IN (
        SELECT table_name FROM user_tables
         WHERE table_name IN (
            'TBL_USERS','TBL_COURTS','TBL_JUDGES','TBL_CASES',
            'TBL_PARTIES','TBL_CASE_PARTIES','TBL_HEARINGS',
            'TBL_DECISIONS','TBL_CASE_HISTORY','TBL_ALERTS',
            'TBL_DATA_LOAD_LOG','TBL_REJECTION_LOG','TBL_STAGING_CASES'
        )
    ) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS';
    END LOOP;
END;
/

BEGIN
    FOR s IN (
        SELECT sequence_name FROM user_sequences
         WHERE sequence_name IN (
            'SEQ_USER_ID','SEQ_COURT_ID','SEQ_JUDGE_ID','SEQ_CASE_ID',
            'SEQ_PARTY_ID','SEQ_HEARING_ID','SEQ_DECISION_ID',
            'SEQ_HISTORY_ID','SEQ_ALERT_ID','SEQ_LOAD_LOG_ID',
            'SEQ_REJECTION_ID'
        )
    ) LOOP
        EXECUTE IMMEDIATE 'DROP SEQUENCE ' || s.sequence_name;
    END LOOP;
END;
/

CREATE SEQUENCE seq_user_id      START WITH 1  INCREMENT BY 1;
CREATE SEQUENCE seq_court_id     START WITH 1  INCREMENT BY 1;
CREATE SEQUENCE seq_judge_id     START WITH 1  INCREMENT BY 1;
CREATE SEQUENCE seq_case_id      START WITH 1  INCREMENT BY 1;
CREATE SEQUENCE seq_party_id     START WITH 1  INCREMENT BY 1;
CREATE SEQUENCE seq_hearing_id   START WITH 1  INCREMENT BY 1;
CREATE SEQUENCE seq_decision_id  START WITH 1  INCREMENT BY 1;
CREATE SEQUENCE seq_history_id   START WITH 1  INCREMENT BY 1;
CREATE SEQUENCE seq_alert_id     START WITH 1  INCREMENT BY 1;
CREATE SEQUENCE seq_load_log_id  START WITH 1  INCREMENT BY 1;
CREATE SEQUENCE seq_rejection_id START WITH 1  INCREMENT BY 1;

CREATE TABLE tbl_users (
    user_id       NUMBER         PRIMARY KEY,
    username      VARCHAR2(50)   NOT NULL UNIQUE,
    full_name     VARCHAR2(100)  NOT NULL,
    email         VARCHAR2(100)  NOT NULL UNIQUE,
    role          VARCHAR2(20)   NOT NULL,
    status        VARCHAR2(10)   DEFAULT 'Active' NOT NULL,
    created_at    DATE           DEFAULT SYSDATE,
    CONSTRAINT chk_user_role   CHECK (role   IN ('Lawyer','Clerk','Judge','Admin')),
    CONSTRAINT chk_user_status CHECK (status IN ('Active','Inactive'))
);

CREATE TABLE tbl_courts (
    court_id      NUMBER         PRIMARY KEY,
    court_name    VARCHAR2(100)  NOT NULL,
    court_type    VARCHAR2(50)   NOT NULL,
    state         VARCHAR2(50)   NOT NULL,
    district      VARCHAR2(50),
    status        VARCHAR2(10)   DEFAULT 'Active' NOT NULL,
    CONSTRAINT chk_court_type   CHECK (court_type IN (
        'District Court','High Court','Supreme Court',
        'Family Court','Commercial Court','Magistrate Court')),
    CONSTRAINT chk_court_status CHECK (status IN ('Active','Inactive'))
);

CREATE TABLE tbl_judges (
    judge_id      NUMBER         PRIMARY KEY,
    user_id       NUMBER         NOT NULL,
    court_id      NUMBER         NOT NULL,
    full_name     VARCHAR2(100)  NOT NULL,
    specialization VARCHAR2(50),
    status        VARCHAR2(10)   DEFAULT 'Active' NOT NULL,
    appointed_date DATE,
    CONSTRAINT fk_judge_user   FOREIGN KEY (user_id)  REFERENCES tbl_users(user_id),
    CONSTRAINT fk_judge_court  FOREIGN KEY (court_id) REFERENCES tbl_courts(court_id),
    CONSTRAINT chk_judge_status CHECK (status IN ('Active','Inactive','Retired'))
);

CREATE TABLE tbl_cases (
    case_id         NUMBER         PRIMARY KEY,
    case_number     VARCHAR2(50)   NOT NULL UNIQUE,
    case_type       VARCHAR2(50)   NOT NULL,
    filing_date     DATE           NOT NULL,
    court_id        NUMBER         NOT NULL,
    judge_id        NUMBER,
    status          VARCHAR2(20)   DEFAULT 'Filed' NOT NULL,
    priority        VARCHAR2(10)   DEFAULT 'Normal',
    act_name        VARCHAR2(200),
    section_number  VARCHAR2(50),
    description     VARCHAR2(500),
    decision_date   DATE,
    disposal_type   VARCHAR2(50),
    created_by      NUMBER         NOT NULL,
    created_at      DATE           DEFAULT SYSDATE,
    CONSTRAINT fk_case_court   FOREIGN KEY (court_id)   REFERENCES tbl_courts(court_id),
    CONSTRAINT fk_case_judge   FOREIGN KEY (judge_id)   REFERENCES tbl_judges(judge_id),
    CONSTRAINT fk_case_user    FOREIGN KEY (created_by) REFERENCES tbl_users(user_id),
    CONSTRAINT chk_case_type   CHECK (case_type IN (
        'Criminal','Civil','Family','Commercial',
        'Constitutional','Labour','Land','Other')),
    CONSTRAINT chk_case_status CHECK (status IN (
        'Filed','Hearing','Decision','Disposed','Transferred','Dismissed')),
    CONSTRAINT chk_case_priority CHECK (priority IN ('Low','Normal','High','Urgent')),
    CONSTRAINT chk_decision_after_filing
        CHECK (decision_date IS NULL OR decision_date >= filing_date)
);

CREATE TABLE tbl_parties (
    party_id      NUMBER         PRIMARY KEY,
    full_name     VARCHAR2(100)  NOT NULL,
    party_type    VARCHAR2(20)   NOT NULL,
    id_number     VARCHAR2(50),
    contact_phone VARCHAR2(20),
    contact_email VARCHAR2(100),
    address       VARCHAR2(200),
    CONSTRAINT chk_party_type CHECK (party_type IN (
        'Plaintiff','Defendant','Appellant',
        'Respondent','Witness','Other'))
);

CREATE TABLE tbl_case_parties (
    case_id       NUMBER  NOT NULL,
    party_id      NUMBER  NOT NULL,
    role_in_case  VARCHAR2(20) NOT NULL,
    lawyer_id     NUMBER,
    PRIMARY KEY (case_id, party_id),
    CONSTRAINT fk_cp_case   FOREIGN KEY (case_id)   REFERENCES tbl_cases(case_id),
    CONSTRAINT fk_cp_party  FOREIGN KEY (party_id)  REFERENCES tbl_parties(party_id),
    CONSTRAINT fk_cp_lawyer FOREIGN KEY (lawyer_id) REFERENCES tbl_users(user_id)
);

CREATE TABLE tbl_hearings (
    hearing_id    NUMBER         PRIMARY KEY,
    case_id       NUMBER         NOT NULL,
    hearing_date  DATE           NOT NULL,
    hearing_type  VARCHAR2(50)   NOT NULL,
    judge_id      NUMBER         NOT NULL,
    outcome       VARCHAR2(50),
    next_date     DATE,
    notes         VARCHAR2(400),
    created_by    NUMBER         NOT NULL,
    created_at    DATE           DEFAULT SYSDATE,
    CONSTRAINT fk_hearing_case  FOREIGN KEY (case_id)    REFERENCES tbl_cases(case_id),
    CONSTRAINT fk_hearing_judge FOREIGN KEY (judge_id)   REFERENCES tbl_judges(judge_id),
    CONSTRAINT fk_hearing_user  FOREIGN KEY (created_by) REFERENCES tbl_users(user_id),
    CONSTRAINT chk_hearing_type CHECK (hearing_type IN (
        'First Hearing','Evidence','Arguments',
        'Judgement','Mention','Other')),
    CONSTRAINT chk_hearing_outcome CHECK (outcome IS NULL OR outcome IN (
        'Adjourned','Part Heard','Concluded',
        'Dismissed','Transferred','Decided'))
);

CREATE TABLE tbl_decisions (
    decision_id   NUMBER         PRIMARY KEY,
    case_id       NUMBER         NOT NULL UNIQUE,
    judge_id      NUMBER         NOT NULL,
    decision_date DATE           NOT NULL,
    decision_type VARCHAR2(50)   NOT NULL,
    summary       VARCHAR2(1000),
    recorded_by   NUMBER         NOT NULL,
    recorded_at   DATE           DEFAULT SYSDATE,
    CONSTRAINT fk_decision_case  FOREIGN KEY (case_id)     REFERENCES tbl_cases(case_id),
    CONSTRAINT fk_decision_judge FOREIGN KEY (judge_id)    REFERENCES tbl_judges(judge_id),
    CONSTRAINT fk_decision_user  FOREIGN KEY (recorded_by) REFERENCES tbl_users(user_id),
    CONSTRAINT chk_decision_type CHECK (decision_type IN (
        'Convicted','Acquitted','Dismissed','Settled',
        'Transferred','Partly Allowed','Allowed','Rejected'))
);

CREATE TABLE tbl_case_history (
    history_id    NUMBER         PRIMARY KEY,
    case_id       NUMBER         NOT NULL,
    action        VARCHAR2(50)   NOT NULL,
    old_value     VARCHAR2(200),
    new_value     VARCHAR2(200),
    changed_by    NUMBER         NOT NULL,
    changed_at    DATE           DEFAULT SYSDATE,
    notes         VARCHAR2(400),
    CONSTRAINT fk_history_case FOREIGN KEY (case_id)    REFERENCES tbl_cases(case_id),
    CONSTRAINT fk_history_user FOREIGN KEY (changed_by) REFERENCES tbl_users(user_id),
    CONSTRAINT chk_history_action CHECK (action IN (
        'STATUS_CHANGE','JUDGE_ASSIGNED','HEARING_SCHEDULED',
        'HEARING_UPDATED','DECISION_RECORDED','CASE_TRANSFERRED',
        'PRIORITY_CHANGED','CASE_FILED'))
);

CREATE TABLE tbl_alerts (
    alert_id      NUMBER         PRIMARY KEY,
    case_id       NUMBER         NOT NULL,
    alert_type    VARCHAR2(50)   NOT NULL,
    message       VARCHAR2(400)  NOT NULL,
    severity      VARCHAR2(10)   DEFAULT 'Medium',
    status        VARCHAR2(10)   DEFAULT 'Open',
    created_at    DATE           DEFAULT SYSDATE,
    resolved_at   DATE,
    resolved_by   NUMBER,
    CONSTRAINT fk_alert_case FOREIGN KEY (case_id)      REFERENCES tbl_cases(case_id),
    CONSTRAINT fk_alert_user FOREIGN KEY (resolved_by)  REFERENCES tbl_users(user_id),
    CONSTRAINT chk_alert_type CHECK (alert_type IN (
        'LONG_PENDING','MAX_HEARINGS','NO_JUDGE',
        'OVERDUE_DECISION','HIGH_WORKLOAD')),
    CONSTRAINT chk_alert_severity CHECK (severity IN ('Low','Medium','High','Critical')),
    CONSTRAINT chk_alert_status   CHECK (status   IN ('Open','Resolved','Dismissed'))
);

CREATE TABLE tbl_data_load_log (
    load_id       NUMBER         PRIMARY KEY,
    load_date     DATE           DEFAULT SYSDATE,
    source_file   VARCHAR2(200),
    total_rows    NUMBER         DEFAULT 0,
    loaded_rows   NUMBER         DEFAULT 0,
    rejected_rows NUMBER         DEFAULT 0,
    cleaned_rows  NUMBER         DEFAULT 0,
    loaded_by     VARCHAR2(50)   DEFAULT USER,
    notes         VARCHAR2(400)
);

CREATE TABLE tbl_rejection_log (
    rejection_id  NUMBER         PRIMARY KEY,
    load_id       NUMBER,
    raw_case_id   VARCHAR2(50),
    raw_data      VARCHAR2(1000),
    rejection_reason VARCHAR2(400) NOT NULL,
    rejected_at   DATE           DEFAULT SYSDATE,
    CONSTRAINT fk_rejection_load FOREIGN KEY (load_id) REFERENCES tbl_data_load_log(load_id)
);

CREATE TABLE tbl_staging_cases (
    staging_id       NUMBER         PRIMARY KEY,
    raw_case_id      VARCHAR2(50),
    raw_filing_year  VARCHAR2(10),
    raw_decision_year VARCHAR2(10),
    raw_filing_date  VARCHAR2(20),
    raw_decision_date VARCHAR2(20),
    raw_court_name   VARCHAR2(200),
    raw_state        VARCHAR2(100),
    raw_case_type    VARCHAR2(100),
    raw_act          VARCHAR2(500),
    raw_section      VARCHAR2(200),
    raw_judge_name   VARCHAR2(200),
    raw_disposal_type VARCHAR2(100),
    load_id          NUMBER,
    is_processed     VARCHAR2(1)    DEFAULT 'N',
    CONSTRAINT chk_processed CHECK (is_processed IN ('Y','N'))
);

CREATE SEQUENCE seq_staging_id START WITH 1 INCREMENT BY 1;

CREATE OR REPLACE VIEW vw_pending_cases AS
    SELECT
        c.case_id,
        c.case_number,
        c.case_type,
        c.filing_date,
        TRUNC(SYSDATE - c.filing_date)  AS days_pending,
        ct.court_name,
        ct.state,
        j.full_name                     AS judge_name,
        c.priority,
        c.status
    FROM tbl_cases c
    JOIN tbl_courts ct ON ct.court_id = c.court_id
    LEFT JOIN tbl_judges j ON j.judge_id = c.judge_id
    WHERE c.status NOT IN ('Disposed','Dismissed','Transferred');

CREATE OR REPLACE VIEW vw_judge_workload AS
    SELECT
        j.judge_id,
        j.full_name                                AS judge_name,
        ct.court_name,
        COUNT(c.case_id)                           AS total_cases,
        SUM(CASE WHEN c.status NOT IN
            ('Disposed','Dismissed','Transferred')
            THEN 1 ELSE 0 END)                     AS pending_cases,
        SUM(CASE WHEN c.status IN
            ('Disposed','Dismissed','Transferred')
            THEN 1 ELSE 0 END)                     AS resolved_cases
    FROM tbl_judges j
    JOIN tbl_courts ct ON ct.court_id = j.court_id
    LEFT JOIN tbl_cases c ON c.judge_id = j.judge_id
    GROUP BY j.judge_id, j.full_name, ct.court_name;

CREATE OR REPLACE VIEW vw_case_type_stats AS
    SELECT
        case_type,
        COUNT(*)                                   AS total_cases,
        SUM(CASE WHEN status NOT IN
            ('Disposed','Dismissed','Transferred')
            THEN 1 ELSE 0 END)                     AS pending,
        SUM(CASE WHEN status IN
            ('Disposed','Dismissed','Transferred')
            THEN 1 ELSE 0 END)                     AS resolved,
        ROUND(AVG(CASE WHEN decision_date IS NOT NULL
            THEN decision_date - filing_date END), 1) AS avg_days_to_resolve
    FROM tbl_cases
    GROUP BY case_type;

CREATE OR REPLACE VIEW vw_cases_search AS
    SELECT
        c.case_id,
        c.case_number,
        c.case_type,
        c.status,
        c.act_name,
        c.section_number,
        c.filing_date,
        TRUNC(SYSDATE - c.filing_date) AS days_pending,
        ct.court_name,
        ct.state,
        j.full_name AS judge_name
    FROM tbl_cases c
    JOIN tbl_courts ct ON ct.court_id = c.court_id
    LEFT JOIN tbl_judges j ON j.judge_id = c.judge_id;

PROMPT === Tables Created ===
SELECT table_name FROM user_tables
 WHERE table_name LIKE 'TBL_%'
 ORDER BY table_name;

PROMPT === Sequences Created ===
SELECT sequence_name FROM user_sequences
 WHERE sequence_name LIKE 'SEQ_%'
 ORDER BY sequence_name;

PROMPT === Views Created ===
SELECT view_name FROM user_views
 WHERE view_name LIKE 'VW_%'
 ORDER BY view_name;
