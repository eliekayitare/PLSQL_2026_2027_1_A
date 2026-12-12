-- Analysis dataset: raw school marks (messy, simulated) are loaded into ds_raw_marks, then
-- pkg_dataset.clean_all validates and standardises them into ds_clean_marks.
-- Cleaning rules: unknown subject -> rejected; missing mark -> rejected; mark below 0 or above the
-- maximum -> rejected; marks out of 50 are converted to percentages; spelling variants are
-- standardised (fn_std_subject); for duplicates the latest valid record wins.

CREATE TABLE ds_raw_marks (
  record_id        NUMBER        NOT NULL,
  student_code     VARCHAR2(20)  NOT NULL,
  school_code      VARCHAR2(10),
  class_level      VARCHAR2(5),
  school_year      NUMBER(4),
  term             NUMBER(1),
  subject          VARCHAR2(60),
  mark             NUMBER(8,2),
  max_mark         NUMBER(6,2),
  study_hours_week NUMBER(5,1),
  practice_avg     NUMBER(5,1),
  CONSTRAINT pk_ds_raw PRIMARY KEY (record_id)
)
/
CREATE INDEX ix_ds_raw_key ON ds_raw_marks (student_code, term)
/

CREATE TABLE ds_clean_marks (
  student_code     VARCHAR2(20)  NOT NULL,
  school_code      VARCHAR2(10),
  term             NUMBER(1)     NOT NULL,
  subject_name     VARCHAR2(60)  NOT NULL,
  mark_pct         NUMBER(5,2)   NOT NULL,
  study_hours_week NUMBER(5,1),
  practice_avg     NUMBER(5,1),
  source_record_id NUMBER        NOT NULL,
  loaded_at        TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_ds_clean PRIMARY KEY (student_code, term, subject_name),
  CONSTRAINT ck_ds_clean_pct CHECK (mark_pct BETWEEN 0 AND 100),
  CONSTRAINT ck_ds_clean_term CHECK (term BETWEEN 1 AND 3)
)
/

CREATE TABLE ds_rejected (
  record_id NUMBER       NOT NULL,
  reason    VARCHAR2(30) NOT NULL,
  CONSTRAINT pk_ds_rejected PRIMARY KEY (record_id),
  CONSTRAINT ck_ds_rej_reason CHECK (reason IN ('missing', 'out_of_range', 'unknown_subject', 'duplicate_superseded'))
)
/

CREATE TABLE ds_cleaning_log (
  step      VARCHAR2(40) NOT NULL,
  row_count NUMBER       NOT NULL,
  logged_at TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_ds_log PRIMARY KEY (step)
)
/

-- Standardises the many spellings of a subject. Returns NULL for an unknown subject.
CREATE OR REPLACE FUNCTION fn_std_subject(p_name VARCHAR2) RETURN VARCHAR2 IS
  l_key VARCHAR2(60) := LOWER(TRIM(REPLACE(p_name, '.', '')));
BEGIN
  RETURN CASE l_key
    WHEN 'mathematics' THEN 'Mathematics'
    WHEN 'maths'       THEN 'Mathematics'
    WHEN 'math'        THEN 'Mathematics'
    WHEN 'english'     THEN 'English'
    WHEN 'kinyarwanda' THEN 'Kinyarwanda'
    WHEN 'biology'     THEN 'Biology'
    WHEN 'bio'         THEN 'Biology'
    WHEN 'chemistry'   THEN 'Chemistry'
    WHEN 'chem'        THEN 'Chemistry'
    WHEN 'physics'     THEN 'Physics'
    WHEN 'phys'        THEN 'Physics'
    WHEN 'geography'   THEN 'Geography'
    WHEN 'geo'         THEN 'Geography'
    WHEN 'history'     THEN 'History'
    WHEN 'hist'        THEN 'History'
    ELSE NULL
  END;
END fn_std_subject;
/

-- Safety net: whatever inserts into ds_clean_marks must use a known subject.
CREATE OR REPLACE TRIGGER trg_ds_clean_subject
BEFORE INSERT OR UPDATE OF subject_name ON ds_clean_marks
FOR EACH ROW
DECLARE
  l_std VARCHAR2(60) := fn_std_subject(:NEW.subject_name);
BEGIN
  IF l_std IS NULL THEN
    RAISE_APPLICATION_ERROR(-20010, 'Unknown subject: ' || :NEW.subject_name);
  END IF;
  :NEW.subject_name := l_std;
END trg_ds_clean_subject;
/

CREATE OR REPLACE VIEW v_student_term AS
SELECT student_code,
       MAX(school_code)                 AS school_code,
       term,
       COUNT(*)                         AS subjects_reported,
       ROUND(AVG(mark_pct), 2)          AS avg_pct,
       MAX(study_hours_week)            AS study_hours_week,
       MAX(practice_avg)                AS practice_avg
  FROM ds_clean_marks
 GROUP BY student_code, term
HAVING COUNT(*) >= 6
/

CREATE OR REPLACE PACKAGE pkg_dataset AS
  -- Cleans ds_raw_marks into ds_clean_marks. Returns the counts as JSON.
  PROCEDURE clean_all(p_result OUT CLOB);
END pkg_dataset;
/

CREATE OR REPLACE PACKAGE BODY pkg_dataset AS

  PROCEDURE clean_all(p_result OUT CLOB) IS
    CURSOR c_raw IS
      SELECT record_id, student_code, school_code, term, subject, mark, max_mark, study_hours_week, practice_avg
        FROM ds_raw_marks
       ORDER BY record_id;

    e_reject   EXCEPTION;
    l_reason   VARCHAR2(30);
    l_subject  VARCHAR2(60);
    l_pct      NUMBER;
    l_prev     NUMBER;
    l_raw      PLS_INTEGER := 0;
    l_new      PLS_INTEGER := 0;
    l_obj      JSON_OBJECT_T := JSON_OBJECT_T();
    l_rejected JSON_OBJECT_T := JSON_OBJECT_T();
    l_n        NUMBER;
  BEGIN
    DELETE FROM ds_cleaning_log;
    DELETE FROM ds_rejected;
    DELETE FROM ds_clean_marks;

    FOR r IN c_raw LOOP
      l_raw := l_raw + 1;
      BEGIN
        l_subject := fn_std_subject(r.subject);
        IF l_subject IS NULL THEN
          l_reason := 'unknown_subject';
          RAISE e_reject;
        END IF;
        IF r.mark IS NULL THEN
          l_reason := 'missing';
          RAISE e_reject;
        END IF;
        IF r.max_mark IS NULL OR r.max_mark <= 0 OR r.mark < 0 OR r.mark > r.max_mark THEN
          l_reason := 'out_of_range';
          RAISE e_reject;
        END IF;

        l_pct := ROUND(r.mark / r.max_mark * 100, 2);

        BEGIN
          SELECT source_record_id INTO l_prev
            FROM ds_clean_marks
           WHERE student_code = r.student_code AND term = r.term AND subject_name = l_subject;
          -- a later valid record replaces the earlier one
          INSERT INTO ds_rejected (record_id, reason) VALUES (l_prev, 'duplicate_superseded');
          UPDATE ds_clean_marks
             SET mark_pct = l_pct, source_record_id = r.record_id,
                 study_hours_week = r.study_hours_week, practice_avg = r.practice_avg
           WHERE student_code = r.student_code AND term = r.term AND subject_name = l_subject;
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            INSERT INTO ds_clean_marks (student_code, school_code, term, subject_name, mark_pct,
                                        study_hours_week, practice_avg, source_record_id)
            VALUES (r.student_code, r.school_code, r.term, l_subject, l_pct,
                    r.study_hours_week, r.practice_avg, r.record_id);
            l_new := l_new + 1;
        END;
      EXCEPTION
        WHEN e_reject THEN
          INSERT INTO ds_rejected (record_id, reason) VALUES (r.record_id, l_reason);
      END;
    END LOOP;

    FOR x IN (SELECT reason, COUNT(*) AS n FROM ds_rejected GROUP BY reason) LOOP
      INSERT INTO ds_cleaning_log (step, row_count) VALUES ('rejected: ' || x.reason, x.n);
      pkg_util.put_num(l_rejected, x.reason, x.n);
    END LOOP;
    INSERT INTO ds_cleaning_log (step, row_count) VALUES ('raw rows', l_raw);
    SELECT COUNT(*) INTO l_n FROM ds_clean_marks;
    INSERT INTO ds_cleaning_log (step, row_count) VALUES ('clean rows', l_n);

    pkg_util.put_num(l_obj, 'rawRows', l_raw);
    pkg_util.put_num(l_obj, 'cleanRows', l_n);
    l_obj.put('rejected', l_rejected);
    p_result := l_obj.to_clob();
  END clean_all;

END pkg_dataset;
/
