-- Learning module (INSY 8311 proposal): subjects, levels, topics, lessons, practice questions,
-- practice attempts, topic mastery, level progression and an audit log.
-- Same conventions as 01_schema.sql (32-char hex keys, NUMBER(1) booleans, TIMESTAMP WITH TIME ZONE).

CREATE TABLE subjects (
  id          VARCHAR2(32)  DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  code        VARCHAR2(20)  NOT NULL,
  name        VARCHAR2(100) NOT NULL,
  description VARCHAR2(500),
  is_active   NUMBER(1)     DEFAULT 1 NOT NULL,
  created_at  TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_subjects PRIMARY KEY (id),
  CONSTRAINT uq_subjects_code UNIQUE (code)
)
/

CREATE TABLE learning_levels (
  id               VARCHAR2(32)  DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  subject_id       VARCHAR2(32)  NOT NULL,
  level_no         NUMBER(2)     NOT NULL,
  name             VARCHAR2(100) NOT NULL,
  required_mastery NUMBER(5,2)   DEFAULT 70 NOT NULL,
  CONSTRAINT pk_learning_levels PRIMARY KEY (id),
  CONSTRAINT fk_ll_subject FOREIGN KEY (subject_id) REFERENCES subjects (id) ON DELETE CASCADE,
  CONSTRAINT uq_ll_subject_no UNIQUE (subject_id, level_no),
  CONSTRAINT ck_ll_no CHECK (level_no >= 1),
  CONSTRAINT ck_ll_req CHECK (required_mastery BETWEEN 1 AND 100)
)
/

CREATE TABLE topics (
  id         VARCHAR2(32)  DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  subject_id VARCHAR2(32)  NOT NULL,
  level_id   VARCHAR2(32)  NOT NULL,
  name       VARCHAR2(150) NOT NULL,
  sort_order NUMBER        DEFAULT 0 NOT NULL,
  CONSTRAINT pk_topics PRIMARY KEY (id),
  CONSTRAINT fk_topic_subject FOREIGN KEY (subject_id) REFERENCES subjects (id) ON DELETE CASCADE,
  CONSTRAINT fk_topic_level FOREIGN KEY (level_id) REFERENCES learning_levels (id) ON DELETE CASCADE,
  CONSTRAINT uq_topic_level_name UNIQUE (level_id, name)
)
/
CREATE INDEX ix_topic_subject ON topics (subject_id)
/

CREATE TABLE lessons (
  id           VARCHAR2(32)  DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  topic_id     VARCHAR2(32)  NOT NULL,
  title        VARCHAR2(200) NOT NULL,
  summary      VARCHAR2(1000),
  content      CLOB          NOT NULL,
  example_text CLOB,
  sort_order   NUMBER        DEFAULT 0 NOT NULL,
  created_by   VARCHAR2(32),
  created_at   TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  updated_at   TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_lessons PRIMARY KEY (id),
  CONSTRAINT fk_lesson_topic FOREIGN KEY (topic_id) REFERENCES topics (id) ON DELETE CASCADE,
  CONSTRAINT fk_lesson_user FOREIGN KEY (created_by) REFERENCES users (id) ON DELETE SET NULL
)
/
CREATE INDEX ix_lesson_topic ON lessons (topic_id, sort_order)
/

CREATE TABLE topic_questions (
  id            VARCHAR2(32)   DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  topic_id      VARCHAR2(32)   NOT NULL,
  question      VARCHAR2(1000) NOT NULL,
  choices       CLOB           NOT NULL,
  correct_index NUMBER(1)      NOT NULL,
  hint          VARCHAR2(500),
  explanation   VARCHAR2(1000),
  difficulty    VARCHAR2(10)   DEFAULT 'medium' NOT NULL,
  created_by    VARCHAR2(32),
  created_at    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_topic_questions PRIMARY KEY (id),
  CONSTRAINT fk_tq_topic FOREIGN KEY (topic_id) REFERENCES topics (id) ON DELETE CASCADE,
  CONSTRAINT fk_tq_user FOREIGN KEY (created_by) REFERENCES users (id) ON DELETE SET NULL,
  CONSTRAINT ck_tq_choices CHECK (choices IS JSON),
  CONSTRAINT ck_tq_correct CHECK (correct_index BETWEEN 0 AND 5),
  CONSTRAINT ck_tq_diff CHECK (difficulty IN ('easy','medium','hard'))
)
/
CREATE INDEX ix_tq_topic ON topic_questions (topic_id)
/

-- The level a student has reached in each subject. Only moves forward (see trg_student_levels_guard).
CREATE TABLE student_levels (
  user_id          VARCHAR2(32) NOT NULL,
  subject_id       VARCHAR2(32) NOT NULL,
  current_level_no NUMBER(2)    DEFAULT 1 NOT NULL,
  updated_at       TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_student_levels PRIMARY KEY (user_id, subject_id),
  CONSTRAINT fk_stlv_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_stlv_subject FOREIGN KEY (subject_id) REFERENCES subjects (id) ON DELETE CASCADE
)
/

CREATE TABLE lesson_progress (
  user_id      VARCHAR2(32) NOT NULL,
  lesson_id    VARCHAR2(32) NOT NULL,
  completed_at TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_lesson_progress PRIMARY KEY (user_id, lesson_id),
  CONSTRAINT fk_lp_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_lp_lesson FOREIGN KEY (lesson_id) REFERENCES lessons (id) ON DELETE CASCADE
)
/

CREATE TABLE practice_attempts (
  id              VARCHAR2(32) DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  user_id         VARCHAR2(32) NOT NULL,
  topic_id        VARCHAR2(32) NOT NULL,
  total_questions NUMBER       NOT NULL,
  correct_answers NUMBER       NOT NULL,
  score           NUMBER(5,2)  NOT NULL,
  taken_at        TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  details         CLOB         DEFAULT '[]' NOT NULL,
  CONSTRAINT pk_practice_attempts PRIMARY KEY (id),
  CONSTRAINT fk_pa_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_pa_topic FOREIGN KEY (topic_id) REFERENCES topics (id) ON DELETE CASCADE,
  CONSTRAINT ck_pa_score CHECK (score BETWEEN 0 AND 100),
  CONSTRAINT ck_pa_details CHECK (details IS JSON)
)
/
CREATE INDEX ix_pa_user_topic ON practice_attempts (user_id, topic_id, taken_at)
/

CREATE TABLE topic_mastery (
  user_id       VARCHAR2(32) NOT NULL,
  topic_id      VARCHAR2(32) NOT NULL,
  attempts      NUMBER       DEFAULT 0 NOT NULL,
  best_score    NUMBER(5,2)  DEFAULT 0 NOT NULL,
  mastery_score NUMBER(5,2)  DEFAULT 0 NOT NULL,
  status        VARCHAR2(15) DEFAULT 'not_started' NOT NULL,
  updated_at    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_topic_mastery PRIMARY KEY (user_id, topic_id),
  CONSTRAINT fk_tm_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_tm_topic FOREIGN KEY (topic_id) REFERENCES topics (id) ON DELETE CASCADE,
  CONSTRAINT ck_tm_status CHECK (status IN ('not_started','needs_teaching','improving','mastered'))
)
/

-- Written by triggers; never edited by the application.
CREATE TABLE audit_log (
  id         VARCHAR2(32)  DEFAULT LOWER(RAWTOHEX(SYS_GUID())) NOT NULL,
  table_name VARCHAR2(30)  NOT NULL,
  action     VARCHAR2(10)  NOT NULL,
  record_key VARCHAR2(100),
  old_value  VARCHAR2(1000),
  new_value  VARCHAR2(1000),
  changed_at TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_audit_log PRIMARY KEY (id)
)
/
CREATE INDEX ix_audit_table ON audit_log (table_name, changed_at)
/
