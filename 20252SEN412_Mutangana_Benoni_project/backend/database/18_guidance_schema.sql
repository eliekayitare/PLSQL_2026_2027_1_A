-- Guidance module: interests, S3 pathways, S6/L5 university programmes and saved recommendations.
-- The pathway and programme rows installed by 20_seed_guidance.sql are SAMPLE data. Replace them
-- with the official criteria (REB, NESA, RTB, University of Rwanda, Higher Education Council).

-- Different spellings of the same subject on a school report
CREATE TABLE subject_aliases (
  alias     VARCHAR2(100) NOT NULL,
  canonical VARCHAR2(100) NOT NULL,
  CONSTRAINT pk_subject_aliases PRIMARY KEY (alias)
)
/

CREATE TABLE interests (
  code VARCHAR2(30)  NOT NULL,
  name VARCHAR2(100) NOT NULL,
  CONSTRAINT pk_interests PRIMARY KEY (code)
)
/

CREATE TABLE student_interests (
  user_id       VARCHAR2(32) NOT NULL,
  interest_code VARCHAR2(30) NOT NULL,
  CONSTRAINT pk_student_interests PRIMARY KEY (user_id, interest_code),
  CONSTRAINT fk_sint_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_sint_interest FOREIGN KEY (interest_code) REFERENCES interests (code) ON DELETE CASCADE
)
/

-- S3 students choosing an upper-secondary combination or pathway
CREATE TABLE pathways (
  id          VARCHAR2(32)  DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  code        VARCHAR2(20)  NOT NULL,
  name        VARCHAR2(150) NOT NULL,
  description VARCHAR2(1000),
  source_note VARCHAR2(300),
  CONSTRAINT pk_pathways PRIMARY KEY (id),
  CONSTRAINT uq_pathways_code UNIQUE (code)
)
/

CREATE TABLE pathway_requirements (
  pathway_id   VARCHAR2(32)  NOT NULL,
  subject_name VARCHAR2(100) NOT NULL,
  min_mark     NUMBER(5,2)   NOT NULL,
  weight       NUMBER(3,1)   DEFAULT 1 NOT NULL,
  CONSTRAINT pk_pathway_req PRIMARY KEY (pathway_id, subject_name),
  CONSTRAINT fk_pwr_pathway FOREIGN KEY (pathway_id) REFERENCES pathways (id) ON DELETE CASCADE,
  CONSTRAINT ck_pwr_min CHECK (min_mark BETWEEN 0 AND 100),
  CONSTRAINT ck_pwr_weight CHECK (weight > 0)
)
/

CREATE TABLE pathway_interests (
  pathway_id    VARCHAR2(32) NOT NULL,
  interest_code VARCHAR2(30) NOT NULL,
  CONSTRAINT pk_pathway_int PRIMARY KEY (pathway_id, interest_code),
  CONSTRAINT fk_pwi_pathway FOREIGN KEY (pathway_id) REFERENCES pathways (id) ON DELETE CASCADE,
  CONSTRAINT fk_pwi_interest FOREIGN KEY (interest_code) REFERENCES interests (code) ON DELETE CASCADE
)
/

-- University (S6) and L5 programmes
CREATE TABLE programmes (
  id          VARCHAR2(32)  DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  institution VARCHAR2(150) NOT NULL,
  name        VARCHAR2(150) NOT NULL,
  entry_level VARCHAR2(2)   NOT NULL,
  min_average NUMBER(5,2)   DEFAULT 0 NOT NULL,
  description VARCHAR2(1000),
  source_note VARCHAR2(300),
  CONSTRAINT pk_programmes PRIMARY KEY (id),
  CONSTRAINT ck_prog_level CHECK (entry_level IN ('S6','L5')),
  CONSTRAINT ck_prog_avg CHECK (min_average BETWEEN 0 AND 100)
)
/
CREATE INDEX ix_prog_level ON programmes (entry_level)
/

CREATE TABLE programme_requirements (
  programme_id VARCHAR2(32)  NOT NULL,
  subject_name VARCHAR2(100) NOT NULL,
  min_mark     NUMBER(5,2)   NOT NULL,
  weight       NUMBER(3,1)   DEFAULT 1 NOT NULL,
  CONSTRAINT pk_programme_req PRIMARY KEY (programme_id, subject_name),
  CONSTRAINT fk_pgr_programme FOREIGN KEY (programme_id) REFERENCES programmes (id) ON DELETE CASCADE,
  CONSTRAINT ck_pgr_min CHECK (min_mark BETWEEN 0 AND 100),
  CONSTRAINT ck_pgr_weight CHECK (weight > 0)
)
/

CREATE TABLE programme_interests (
  programme_id  VARCHAR2(32) NOT NULL,
  interest_code VARCHAR2(30) NOT NULL,
  CONSTRAINT pk_programme_int PRIMARY KEY (programme_id, interest_code),
  CONSTRAINT fk_pgi_programme FOREIGN KEY (programme_id) REFERENCES programmes (id) ON DELETE CASCADE,
  CONSTRAINT fk_pgi_interest FOREIGN KEY (interest_code) REFERENCES interests (code) ON DELETE CASCADE
)
/

-- Result of the last recommendation run for a student and report
CREATE TABLE recommendations (
  id          VARCHAR2(32)  DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  user_id     VARCHAR2(32)  NOT NULL,
  report_id   VARCHAR2(32)  NOT NULL,
  kind        VARCHAR2(10)  NOT NULL,
  target_id   VARCHAR2(32)  NOT NULL,
  target_name VARCHAR2(150) NOT NULL,
  institution VARCHAR2(150),
  score       NUMBER(5,2)   NOT NULL,
  eligible    NUMBER(1)     NOT NULL,
  provisional NUMBER(1)     DEFAULT 0 NOT NULL,
  explanation CLOB          DEFAULT '{}' NOT NULL,
  created_at  TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_recommendations PRIMARY KEY (id),
  CONSTRAINT fk_rec_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_rec_report FOREIGN KEY (report_id) REFERENCES report_uploads (id) ON DELETE CASCADE,
  CONSTRAINT ck_rec_kind CHECK (kind IN ('pathway','programme')),
  CONSTRAINT ck_rec_score CHECK (score BETWEEN 0 AND 100),
  CONSTRAINT ck_rec_expl CHECK (explanation IS JSON)
)
/
CREATE INDEX ix_rec_user ON recommendations (user_id, report_id, kind)
/
