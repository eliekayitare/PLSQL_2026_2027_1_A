-- School reports: save marks, run the integrity checks, review flagged reports and compare
-- school marks with practice results over time.
--
-- Integrity rules (check_integrity):
--   out_of_range  a mark below 0, a maximum of 0 or less, or a mark above its maximum
--   duplicate     the same subject twice in one report, or a report already saved for the
--                 same class, year and term
--   missing       a subject that class level normally has (report_required_subjects) is absent
--   inconsistent  the average printed on the report differs from the computed average by more
--                 than c_avg_tolerance points, or a subject mark differs from the student's own
--                 practice average by more than c_quiz_gap points (needs c_min_attempts attempts)
-- A report with no flags is 'verified'; otherwise it is 'flagged' and waits for a reviewer.

CREATE OR REPLACE PACKAGE pkg_reports AS
  c_avg_tolerance CONSTANT NUMBER := 1.5;
  c_quiz_gap      CONSTANT NUMBER := 40;
  c_min_attempts  CONSTANT NUMBER := 3;

  FUNCTION report_average(p_report_id VARCHAR2) RETURN NUMBER;
  -- Student's average practice score in the subject, or NULL when there are too few attempts
  FUNCTION practice_average(p_user_id VARCHAR2, p_subject_name VARCHAR2) RETURN NUMBER;

  PROCEDURE check_integrity(p_report_id VARCHAR2);

  -- p_marks: JSON array [{"subject": "Mathematics", "mark": 78, "max": 100}]
  PROCEDURE submit_report(p_user_id VARCHAR2, p_class_level VARCHAR2, p_year NUMBER, p_term NUMBER,
                          p_file_name VARCHAR2, p_source VARCHAR2, p_stated_average NUMBER,
                          p_marks CLOB, p_result OUT CLOB);
  PROCEDURE list_my_reports(p_user_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE get_report(p_user_id VARCHAR2, p_report_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE list_flagged(p_user_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE review_report(p_user_id VARCHAR2, p_report_id VARCHAR2, p_decision VARCHAR2,
                          p_note VARCHAR2, p_result OUT CLOB);
  PROCEDURE marks_vs_quiz(p_user_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE required_subjects(p_class_level VARCHAR2, p_result OUT CLOB);
END pkg_reports;
/

CREATE OR REPLACE PACKAGE BODY pkg_reports AS

  ----------------------------------------------------------------------------------------
  -- Private helpers
  ----------------------------------------------------------------------------------------
  FUNCTION is_staff(p_user_id VARCHAR2) RETURN NUMBER IS
    l_role users.user_role%TYPE;
  BEGIN
    SELECT user_role INTO l_role FROM users WHERE id = p_user_id;
    IF l_role IN ('teacher', 'manager', 'admin') THEN
      RETURN 1;
    END IF;
    RETURN 0;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 0;
  END is_staff;

  PROCEDURE add_flag(p_report_id VARCHAR2, p_type VARCHAR2, p_subject VARCHAR2, p_message VARCHAR2) IS
  BEGIN
    INSERT INTO report_flags (report_id, flag_type, subject_name, message)
    VALUES (p_report_id, p_type, p_subject, SUBSTR(p_message, 1, 500));
  END add_flag;

  FUNCTION report_obj(p_report_id VARCHAR2) RETURN JSON_OBJECT_T IS
    r        report_uploads%ROWTYPE;
    l_name   VARCHAR2(120);
    l_email  users.email%TYPE;
    l_obj    JSON_OBJECT_T := JSON_OBJECT_T();
    l_marks  JSON_ARRAY_T  := JSON_ARRAY_T();
    l_flags  JSON_ARRAY_T  := JSON_ARRAY_T();
    o        JSON_OBJECT_T;
    st       JSON_OBJECT_T := JSON_OBJECT_T();
    CURSOR c_marks IS
      SELECT subject_name, mark_value, max_value
        FROM report_marks WHERE report_id = p_report_id ORDER BY subject_name;
    CURSOR c_flags IS
      SELECT flag_type, subject_name, message
        FROM report_flags WHERE report_id = p_report_id ORDER BY created_at, id;
  BEGIN
    BEGIN
      SELECT * INTO r FROM report_uploads WHERE id = p_report_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Report not found');
    END;

    SELECT first_name || ' ' || last_name, email INTO l_name, l_email FROM users WHERE id = r.user_id;

    FOR m IN c_marks LOOP
      o := JSON_OBJECT_T();
      pkg_util.put_str(o, 'subject', m.subject_name);
      pkg_util.put_num(o, 'mark', m.mark_value);
      pkg_util.put_num(o, 'max', m.max_value);
      IF m.max_value > 0 THEN
        pkg_util.put_num(o, 'percent', ROUND(m.mark_value / m.max_value * 100, 2));
      END IF;
      l_marks.append(o);
    END LOOP;

    FOR f IN c_flags LOOP
      o := JSON_OBJECT_T();
      pkg_util.put_str(o, 'type', f.flag_type);
      pkg_util.put_str(o, 'subject', f.subject_name);
      pkg_util.put_str(o, 'message', f.message);
      l_flags.append(o);
    END LOOP;

    pkg_util.put_str(st, 'name', l_name);
    pkg_util.put_str(st, 'email', l_email);
    pkg_util.put_str(st, '_id', r.user_id);

    pkg_util.put_str(l_obj, '_id', r.id);
    pkg_util.put_str(l_obj, 'classLevel', r.class_level);
    pkg_util.put_num(l_obj, 'schoolYear', r.school_year);
    pkg_util.put_num(l_obj, 'term', r.term);
    pkg_util.put_str(l_obj, 'fileName', r.file_name);
    pkg_util.put_str(l_obj, 'source', r.source);
    pkg_util.put_num(l_obj, 'statedAverage', r.stated_average);
    pkg_util.put_num(l_obj, 'computedAverage', r.computed_average);
    pkg_util.put_str(l_obj, 'status', r.status);
    pkg_util.put_num(l_obj, 'flagCount', r.flag_count);
    pkg_util.put_ts(l_obj, 'uploadedAt', r.uploaded_at);
    pkg_util.put_ts(l_obj, 'reviewedAt', r.reviewed_at);
    pkg_util.put_str(l_obj, 'reviewNote', r.review_note);
    l_obj.put('student', st);
    l_obj.put('marks', l_marks);
    l_obj.put('flags', l_flags);
    RETURN l_obj;
  END report_obj;

  ----------------------------------------------------------------------------------------
  -- Functions
  ----------------------------------------------------------------------------------------
  FUNCTION report_average(p_report_id VARCHAR2) RETURN NUMBER IS
    l_avg NUMBER;
  BEGIN
    SELECT ROUND(AVG(mark_value / max_value * 100), 2)
      INTO l_avg
      FROM report_marks
     WHERE report_id = p_report_id AND max_value > 0 AND mark_value BETWEEN 0 AND max_value;
    RETURN l_avg;
  END report_average;

  FUNCTION practice_average(p_user_id VARCHAR2, p_subject_name VARCHAR2) RETURN NUMBER IS
    l_avg NUMBER;
    l_n   NUMBER;
  BEGIN
    SELECT AVG(pa.score), COUNT(*)
      INTO l_avg, l_n
      FROM practice_attempts pa
      JOIN topics t ON t.id = pa.topic_id
      JOIN subjects s ON s.id = t.subject_id
     WHERE pa.user_id = p_user_id
       AND LOWER(TRIM(s.name)) = LOWER(TRIM(p_subject_name));
    IF l_n < c_min_attempts THEN
      RETURN NULL;
    END IF;
    RETURN ROUND(l_avg, 2);
  END practice_average;

  ----------------------------------------------------------------------------------------
  -- Integrity checks
  ----------------------------------------------------------------------------------------
  PROCEDURE check_integrity(p_report_id VARCHAR2) IS
    r        report_uploads%ROWTYPE;
    l_n      NUMBER;
    l_avg    NUMBER;
    l_pct    NUMBER;
    l_prac   NUMBER;
    l_flags  NUMBER;
    l_status VARCHAR2(10);

    CURSOR c_range IS
      SELECT subject_name, mark_value, max_value
        FROM report_marks
       WHERE report_id = p_report_id
         AND (mark_value < 0 OR max_value <= 0 OR mark_value > max_value);
    CURSOR c_dupsub IS
      SELECT MIN(subject_name) AS shown, COUNT(*) AS n
        FROM report_marks
       WHERE report_id = p_report_id
       GROUP BY LOWER(TRIM(subject_name))
      HAVING COUNT(*) > 1;
    CURSOR c_missing(cp_level VARCHAR2) IS
      SELECT rs.subject_name
        FROM report_required_subjects rs
       WHERE rs.class_level = cp_level
         AND NOT EXISTS (SELECT 1 FROM report_marks m
                          WHERE m.report_id = p_report_id
                            AND LOWER(TRIM(m.subject_name)) = LOWER(rs.subject_name))
       ORDER BY rs.subject_name;
    CURSOR c_valid IS
      SELECT subject_name, mark_value, max_value
        FROM report_marks
       WHERE report_id = p_report_id AND max_value > 0 AND mark_value BETWEEN 0 AND max_value;
  BEGIN
    BEGIN
      SELECT * INTO r FROM report_uploads WHERE id = p_report_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Report not found');
    END;

    DELETE FROM report_flags WHERE report_id = p_report_id;

    -- 1. values outside the allowed range
    FOR x IN c_range LOOP
      add_flag(p_report_id, 'out_of_range', x.subject_name,
               x.subject_name || ': mark ' || x.mark_value || ' out of ' || x.max_value
               || ' is not a valid mark.');
    END LOOP;

    -- 2. the same subject twice in this report
    FOR x IN c_dupsub LOOP
      add_flag(p_report_id, 'duplicate', x.shown,
               x.shown || ' appears ' || x.n || ' times in this report.');
    END LOOP;

    -- 2b. a report for the same class, year and term already exists
    SELECT COUNT(*) INTO l_n
      FROM report_uploads
     WHERE user_id = r.user_id AND class_level = r.class_level
       AND school_year = r.school_year AND term = r.term
       AND id <> r.id AND status IN ('pending', 'verified', 'flagged', 'approved');
    IF l_n > 0 THEN
      add_flag(p_report_id, 'duplicate', NULL,
               'A report for ' || r.class_level || ', ' || r.school_year || ', term ' || r.term
               || ' has already been submitted.');
    END IF;

    -- 3. subjects the class normally has but the report does not show
    FOR x IN c_missing(r.class_level) LOOP
      add_flag(p_report_id, 'missing', x.subject_name,
               x.subject_name || ' is missing from this ' || r.class_level || ' report.');
    END LOOP;

    -- 4. printed average against the computed average
    l_avg := report_average(p_report_id);
    IF r.stated_average IS NOT NULL AND l_avg IS NOT NULL
       AND ABS(l_avg - r.stated_average) > c_avg_tolerance THEN
      add_flag(p_report_id, 'inconsistent', NULL,
               'The average on the report (' || r.stated_average || '%) does not match the average of the marks ('
               || l_avg || '%).');
    END IF;

    -- 5. school mark against the student's own practice results
    FOR x IN c_valid LOOP
      l_pct  := x.mark_value / x.max_value * 100;
      l_prac := practice_average(r.user_id, x.subject_name);
      IF l_prac IS NOT NULL AND ABS(l_pct - l_prac) > c_quiz_gap THEN
        add_flag(p_report_id, 'inconsistent', x.subject_name,
                 x.subject_name || ': school mark ' || ROUND(l_pct) || '% but practice average '
                 || ROUND(l_prac) || '%.');
      END IF;
    END LOOP;

    SELECT COUNT(*) INTO l_flags FROM report_flags WHERE report_id = p_report_id;
    IF l_flags = 0 THEN
      l_status := 'verified';
    ELSE
      l_status := 'flagged';
    END IF;

    UPDATE report_uploads
       SET computed_average = l_avg, flag_count = l_flags, status = l_status
     WHERE id = p_report_id;
  END check_integrity;

  ----------------------------------------------------------------------------------------
  -- Procedures
  ----------------------------------------------------------------------------------------
  PROCEDURE submit_report(p_user_id VARCHAR2, p_class_level VARCHAR2, p_year NUMBER, p_term NUMBER,
                          p_file_name VARCHAR2, p_source VARCHAR2, p_stated_average NUMBER,
                          p_marks CLOB, p_result OUT CLOB) IS
    CURSOR c_rows(cp_marks CLOB) IS
      SELECT TRIM(jt.subj) AS subj, jt.mk, NVL(jt.mx, 100) AS mx
        FROM JSON_TABLE(cp_marks, '$[*]'
               COLUMNS (subj VARCHAR2(100) PATH '$.subject',
                        mk   NUMBER        PATH '$.mark',
                        mx   NUMBER        PATH '$.max')) jt;
    l_check   JSON_ARRAY_T;
    l_id      report_uploads.id%TYPE;
    l_count   PLS_INTEGER := 0;
  BEGIN
    IF p_class_level IS NULL OR p_class_level NOT IN ('S1','S2','S3','S4','S5','S6','L3','L4','L5') THEN
      pkg_util.fail(pkg_util.c_validation, 'Choose a class level from S1 to S6 or L3 to L5');
    END IF;
    IF p_year IS NULL OR p_year NOT BETWEEN 2000 AND 2100 THEN
      pkg_util.fail(pkg_util.c_validation, 'Enter a valid school year');
    END IF;
    IF p_term IS NULL OR p_term NOT BETWEEN 1 AND 3 THEN
      pkg_util.fail(pkg_util.c_validation, 'Term must be 1, 2 or 3');
    END IF;
    IF p_stated_average IS NOT NULL AND p_stated_average NOT BETWEEN 0 AND 100 THEN
      pkg_util.fail(pkg_util.c_validation, 'The average on the report must be between 0 and 100');
    END IF;

    BEGIN
      l_check := JSON_ARRAY_T.parse(p_marks);
    EXCEPTION
      WHEN OTHERS THEN
        pkg_util.fail(pkg_util.c_validation, 'Marks must be a JSON array');
    END;
    IF l_check.get_size < 1 OR l_check.get_size > 30 THEN
      pkg_util.fail(pkg_util.c_validation, 'A report needs between 1 and 30 subject marks');
    END IF;

    INSERT INTO report_uploads (user_id, class_level, school_year, term, file_name, source, stated_average)
    VALUES (p_user_id, p_class_level, p_year, p_term, p_file_name,
            CASE WHEN p_source = 'pdf' THEN 'pdf' ELSE 'manual' END, p_stated_average)
    RETURNING id INTO l_id;

    FOR x IN c_rows(p_marks) LOOP
      IF x.subj IS NULL OR x.mk IS NULL THEN
        pkg_util.fail(pkg_util.c_validation, 'Every row needs a subject name and a mark');
      END IF;
      INSERT INTO report_marks (report_id, subject_name, mark_value, max_value)
      VALUES (l_id, x.subj, x.mk, x.mx);
      l_count := l_count + 1;
    END LOOP;

    IF l_count = 0 THEN
      pkg_util.fail(pkg_util.c_validation, 'No marks were found in the submitted data');
    END IF;

    check_integrity(l_id);
    p_result := report_obj(l_id).to_clob();
  END submit_report;

  ----------------------------------------------------------------------------------------
  PROCEDURE list_my_reports(p_user_id VARCHAR2, p_result OUT CLOB) IS
    CURSOR c_rep IS
      SELECT id FROM report_uploads
       WHERE user_id = p_user_id
       ORDER BY school_year DESC, term DESC, uploaded_at DESC;
    l_arr JSON_ARRAY_T := JSON_ARRAY_T();
  BEGIN
    FOR x IN c_rep LOOP
      l_arr.append(report_obj(x.id));
    END LOOP;
    p_result := l_arr.to_clob();
  END list_my_reports;

  ----------------------------------------------------------------------------------------
  PROCEDURE get_report(p_user_id VARCHAR2, p_report_id VARCHAR2, p_result OUT CLOB) IS
    l_owner report_uploads.user_id%TYPE;
  BEGIN
    BEGIN
      SELECT user_id INTO l_owner FROM report_uploads WHERE id = p_report_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Report not found');
    END;
    IF l_owner <> p_user_id AND is_staff(p_user_id) = 0 THEN
      pkg_util.fail(pkg_util.c_forbidden, 'You can only open your own reports');
    END IF;
    p_result := report_obj(p_report_id).to_clob();
  END get_report;

  ----------------------------------------------------------------------------------------
  PROCEDURE list_flagged(p_user_id VARCHAR2, p_result OUT CLOB) IS
    CURSOR c_rep IS
      SELECT id FROM report_uploads WHERE status = 'flagged' ORDER BY uploaded_at;
    l_arr JSON_ARRAY_T := JSON_ARRAY_T();
  BEGIN
    IF is_staff(p_user_id) = 0 THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Only teachers and administrators can review reports');
    END IF;
    FOR x IN c_rep LOOP
      l_arr.append(report_obj(x.id));
    END LOOP;
    p_result := l_arr.to_clob();
  END list_flagged;

  ----------------------------------------------------------------------------------------
  PROCEDURE review_report(p_user_id VARCHAR2, p_report_id VARCHAR2, p_decision VARCHAR2,
                          p_note VARCHAR2, p_result OUT CLOB) IS
    l_owner  report_uploads.user_id%TYPE;
    l_status report_uploads.status%TYPE;
    l_new    VARCHAR2(10);
  BEGIN
    IF is_staff(p_user_id) = 0 THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Only teachers and administrators can review reports');
    END IF;
    IF p_decision NOT IN ('approve', 'reject') THEN
      pkg_util.fail(pkg_util.c_validation, 'Decision must be approve or reject');
    END IF;
    IF p_decision = 'reject' AND TRIM(p_note) IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Please write a note explaining why the report is rejected');
    END IF;

    BEGIN
      SELECT user_id, status INTO l_owner, l_status FROM report_uploads WHERE id = p_report_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Report not found');
    END;
    IF l_owner = p_user_id THEN
      pkg_util.fail(pkg_util.c_forbidden, 'You cannot review your own report');
    END IF;
    IF l_status <> 'flagged' THEN
      pkg_util.fail(pkg_util.c_conflict, 'Only flagged reports need a review');
    END IF;

    IF p_decision = 'approve' THEN
      l_new := 'approved';
    ELSE
      l_new := 'rejected';
    END IF;

    UPDATE report_uploads
       SET status = l_new, reviewed_by = p_user_id, reviewed_at = SYSTIMESTAMP,
           review_note = SUBSTR(TRIM(p_note), 1, 500)
     WHERE id = p_report_id;

    p_result := report_obj(p_report_id).to_clob();
  END review_report;

  ----------------------------------------------------------------------------------------
  -- School marks over time next to the student's practice average, per subject.
  -- Only verified or approved reports count.
  ----------------------------------------------------------------------------------------
  PROCEDURE marks_vs_quiz(p_user_id VARCHAR2, p_result OUT CLOB) IS
    CURSOR c_subj IS
      SELECT LOWER(TRIM(m.subject_name)) AS subj_key, MIN(TRIM(m.subject_name)) AS shown
        FROM report_marks m
        JOIN report_uploads r ON r.id = m.report_id
       WHERE r.user_id = p_user_id AND r.status IN ('verified', 'approved')
       GROUP BY LOWER(TRIM(m.subject_name))
       ORDER BY 2;
    CURSOR c_marks(cp_key VARCHAR2) IS
      SELECT r.class_level, r.school_year, r.term,
             ROUND(m.mark_value / m.max_value * 100, 2) AS pct
        FROM report_marks m
        JOIN report_uploads r ON r.id = m.report_id
       WHERE r.user_id = p_user_id AND r.status IN ('verified', 'approved')
         AND LOWER(TRIM(m.subject_name)) = cp_key AND m.max_value > 0
       ORDER BY r.school_year, r.term;
    l_arr    JSON_ARRAY_T := JSON_ARRAY_T();
    l_hist   JSON_ARRAY_T;
    o        JSON_OBJECT_T;
    h        JSON_OBJECT_T;
    l_prac   NUMBER;
    l_last   NUMBER;
  BEGIN
    FOR s IN c_subj LOOP
      l_hist := JSON_ARRAY_T();
      l_last := NULL;
      FOR m IN c_marks(s.subj_key) LOOP
        h := JSON_OBJECT_T();
        pkg_util.put_str(h, 'classLevel', m.class_level);
        pkg_util.put_num(h, 'schoolYear', m.school_year);
        pkg_util.put_num(h, 'term', m.term);
        pkg_util.put_num(h, 'percent', m.pct);
        l_hist.append(h);
        l_last := m.pct;
      END LOOP;

      l_prac := practice_average(p_user_id, s.shown);

      o := JSON_OBJECT_T();
      pkg_util.put_str(o, 'subject', s.shown);
      o.put('schoolMarks', l_hist);
      pkg_util.put_num(o, 'latestMark', l_last);
      pkg_util.put_num(o, 'practiceAverage', l_prac);
      IF l_last IS NOT NULL AND l_prac IS NOT NULL THEN
        pkg_util.put_num(o, 'gap', ROUND(l_last - l_prac, 2));
      END IF;
      l_arr.append(o);
    END LOOP;
    p_result := l_arr.to_clob();
  END marks_vs_quiz;

  ----------------------------------------------------------------------------------------
  PROCEDURE required_subjects(p_class_level VARCHAR2, p_result OUT CLOB) IS
    CURSOR c_req IS
      SELECT subject_name FROM report_required_subjects
       WHERE class_level = p_class_level ORDER BY subject_name;
    l_arr JSON_ARRAY_T := JSON_ARRAY_T();
  BEGIN
    FOR x IN c_req LOOP
      l_arr.append(x.subject_name);
    END LOOP;
    p_result := l_arr.to_clob();
  END required_subjects;

END pkg_reports;
/
