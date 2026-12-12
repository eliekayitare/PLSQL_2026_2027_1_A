-- Audit trail for reports and a lock on verified marks.

CREATE OR REPLACE TRIGGER trg_report_uploads_audit
AFTER INSERT OR UPDATE OF status ON report_uploads
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (table_name, action, record_key, new_value)
    VALUES ('REPORT_UPLOADS', 'INSERT', :NEW.id, :NEW.status);
  ELSIF UPDATING AND :OLD.status <> :NEW.status THEN
    INSERT INTO audit_log (table_name, action, record_key, old_value, new_value)
    VALUES ('REPORT_UPLOADS', 'UPDATE', :NEW.id, :OLD.status,
            :NEW.status || CASE WHEN :NEW.reviewed_by IS NOT NULL
                                THEN ' (reviewer ' || :NEW.reviewed_by || ')' END);
  END IF;
END trg_report_uploads_audit;
/

-- Marks of a verified or approved report can no longer be edited.
CREATE OR REPLACE TRIGGER trg_report_marks_lock
BEFORE UPDATE ON report_marks
FOR EACH ROW
DECLARE
  l_status report_uploads.status%TYPE;
BEGIN
  SELECT status INTO l_status FROM report_uploads WHERE id = :OLD.report_id;
  IF l_status IN ('verified', 'approved') THEN
    RAISE_APPLICATION_ERROR(-20005, 'The marks of a verified report cannot be changed');
  END IF;
END trg_report_marks_lock;
/
