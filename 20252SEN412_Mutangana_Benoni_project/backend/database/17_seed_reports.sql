-- Sample list of subjects a class normally reports. Edit it to match your schools' reports.
INSERT INTO report_required_subjects (class_level, subject_name)
SELECT l.column_value, s.column_value
  FROM TABLE(SYS.ODCIVARCHAR2LIST('S1', 'S2', 'S3')) l
 CROSS JOIN TABLE(SYS.ODCIVARCHAR2LIST('Mathematics', 'English', 'Kinyarwanda', 'Biology',
                                       'Chemistry', 'Physics', 'Geography', 'History')) s
/
INSERT INTO report_required_subjects (class_level, subject_name)
SELECT l.column_value, 'English'
  FROM TABLE(SYS.ODCIVARCHAR2LIST('S4', 'S5', 'S6')) l
/
COMMIT
/
