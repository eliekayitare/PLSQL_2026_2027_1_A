-- Triggers for the learning module: business-rule guards and audit records.

-- Rule: a student never moves back to a lower level.
CREATE OR REPLACE TRIGGER trg_student_levels_guard
BEFORE UPDATE OF current_level_no ON student_levels
FOR EACH ROW
BEGIN
  IF :NEW.current_level_no < :OLD.current_level_no THEN
    RAISE_APPLICATION_ERROR(-20004, 'A student cannot move back to a lower level');
  END IF;
  :NEW.updated_at := SYSTIMESTAMP;
END trg_student_levels_guard;
/

-- Audit: every level a student starts at or advances to is recorded.
CREATE OR REPLACE TRIGGER trg_student_levels_audit
AFTER INSERT OR UPDATE ON student_levels
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (table_name, action, record_key, new_value)
    VALUES ('STUDENT_LEVELS', 'INSERT', :NEW.user_id || ':' || :NEW.subject_id, TO_CHAR(:NEW.current_level_no));
  ELSIF UPDATING AND :OLD.current_level_no <> :NEW.current_level_no THEN
    INSERT INTO audit_log (table_name, action, record_key, old_value, new_value)
    VALUES ('STUDENT_LEVELS', 'UPDATE', :NEW.user_id || ':' || :NEW.subject_id,
            TO_CHAR(:OLD.current_level_no), TO_CHAR(:NEW.current_level_no));
  END IF;
END trg_student_levels_audit;
/

-- Audit: changes of a student's topic status (for example needs_teaching -> mastered).
CREATE OR REPLACE TRIGGER trg_topic_mastery_audit
AFTER UPDATE OF status ON topic_mastery
FOR EACH ROW
WHEN (OLD.status <> NEW.status)
BEGIN
  INSERT INTO audit_log (table_name, action, record_key, old_value, new_value)
  VALUES ('TOPIC_MASTERY', 'UPDATE', :NEW.user_id || ':' || :NEW.topic_id, :OLD.status, :NEW.status);
END trg_topic_mastery_audit;
/

-- Rule: a question has 2 to 6 choices (JSON array) and the correct index points at one of them.
CREATE OR REPLACE TRIGGER trg_topic_questions_validate
BEFORE INSERT OR UPDATE ON topic_questions
FOR EACH ROW
DECLARE
  l_arr JSON_ARRAY_T;
  l_size PLS_INTEGER;
BEGIN
  BEGIN
    l_arr := JSON_ARRAY_T.parse(:NEW.choices);
  EXCEPTION
    WHEN OTHERS THEN
      RAISE_APPLICATION_ERROR(-20001, 'Choices must be a JSON array of answer texts');
  END;
  l_size := l_arr.get_size;
  IF l_size < 2 OR l_size > 6 THEN
    RAISE_APPLICATION_ERROR(-20001, 'A question needs between 2 and 6 choices');
  END IF;
  IF :NEW.correct_index >= l_size THEN
    RAISE_APPLICATION_ERROR(-20001, 'The correct choice number is outside the list of choices');
  END IF;
END trg_topic_questions_validate;
/

CREATE OR REPLACE TRIGGER trg_lessons_touch
BEFORE UPDATE ON lessons
FOR EACH ROW
BEGIN
  :NEW.updated_at := SYSTIMESTAMP;
END trg_lessons_touch;
/
