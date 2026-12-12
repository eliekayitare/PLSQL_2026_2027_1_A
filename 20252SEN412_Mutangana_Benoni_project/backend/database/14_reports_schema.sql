-- School reports: uploaded or typed marks, integrity flags, teacher review.
-- Status: pending (just saved) -> verified (no problems) or flagged (needs a reviewer)
--         flagged -> approved or rejected by a teacher / administrator.

CREATE TABLE report_required_subjects (
  class_level  VARCHAR2(5)   NOT NULL,
  subject_name VARCHAR2(100) NOT NULL,
  CONSTRAINT pk_rpt_required PRIMARY KEY (class_level, subject_name)
)
/

CREATE TABLE report_uploads (
  id               VARCHAR2(32)  DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  user_id          VARCHAR2(32)  NOT NULL,
  class_level      VARCHAR2(5)   NOT NULL,
  school_year      NUMBER(4)     NOT NULL,
  term             NUMBER(1)     NOT NULL,
  file_name        VARCHAR2(255),
  source           VARCHAR2(10)  DEFAULT 'manual' NOT NULL,
  stated_average   NUMBER(5,2),
  computed_average NUMBER(5,2),
  status           VARCHAR2(10)  DEFAULT 'pending' NOT NULL,
  flag_count       NUMBER        DEFAULT 0 NOT NULL,
  uploaded_at      TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  reviewed_by      VARCHAR2(32),
  reviewed_at      TIMESTAMP WITH TIME ZONE,
  review_note      VARCHAR2(500),
  CONSTRAINT pk_report_uploads PRIMARY KEY (id),
  CONSTRAINT fk_rpt_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_rpt_reviewer FOREIGN KEY (reviewed_by) REFERENCES users (id) ON DELETE SET NULL,
  CONSTRAINT ck_rpt_class CHECK (class_level IN ('S1','S2','S3','S4','S5','S6','L3','L4','L5')),
  CONSTRAINT ck_rpt_year CHECK (school_year BETWEEN 2000 AND 2100),
  CONSTRAINT ck_rpt_term CHECK (term BETWEEN 1 AND 3),
  CONSTRAINT ck_rpt_source CHECK (source IN ('pdf','manual')),
  CONSTRAINT ck_rpt_status CHECK (status IN ('pending','verified','flagged','approved','rejected'))
)
/
CREATE INDEX ix_rpt_user ON report_uploads (user_id, class_level, school_year, term)
/
CREATE INDEX ix_rpt_status ON report_uploads (status, uploaded_at)
/

CREATE TABLE report_marks (
  id           VARCHAR2(32)  DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  report_id    VARCHAR2(32)  NOT NULL,
  subject_name VARCHAR2(100) NOT NULL,
  mark_value   NUMBER(6,2)   NOT NULL,
  max_value    NUMBER(6,2)   DEFAULT 100 NOT NULL,
  CONSTRAINT pk_report_marks PRIMARY KEY (id),
  CONSTRAINT fk_rpm_report FOREIGN KEY (report_id) REFERENCES report_uploads (id) ON DELETE CASCADE
)
/
CREATE INDEX ix_rpm_report ON report_marks (report_id)
/

CREATE TABLE report_flags (
  id           VARCHAR2(32)  DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  report_id    VARCHAR2(32)  NOT NULL,
  flag_type    VARCHAR2(15)  NOT NULL,
  subject_name VARCHAR2(100),
  message      VARCHAR2(500) NOT NULL,
  created_at   TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_report_flags PRIMARY KEY (id),
  CONSTRAINT fk_rpf_report FOREIGN KEY (report_id) REFERENCES report_uploads (id) ON DELETE CASCADE,
  CONSTRAINT ck_rpf_type CHECK (flag_type IN ('missing','duplicate','inconsistent','out_of_range'))
)
/
CREATE INDEX ix_rpf_report ON report_flags (report_id)
/
