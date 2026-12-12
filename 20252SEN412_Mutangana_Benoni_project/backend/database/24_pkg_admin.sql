-- Administration: platform overview, user management, entry-criteria editing and the activity log.
-- Every procedure first checks that the caller is an administrator.
CREATE OR REPLACE PACKAGE pkg_admin AS
  PROCEDURE overview(p_user_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE list_users(p_user_id VARCHAR2, p_search VARCHAR2, p_role VARCHAR2, p_result OUT CLOB);
  PROCEDURE set_role(p_user_id VARCHAR2, p_target_id VARCHAR2, p_role VARCHAR2, p_result OUT CLOB);
  PROCEDURE set_active(p_user_id VARCHAR2, p_target_id VARCHAR2, p_active NUMBER, p_result OUT CLOB);
  PROCEDURE list_audit(p_user_id VARCHAR2, p_table VARCHAR2, p_result OUT CLOB);
  PROCEDURE list_criteria(p_user_id VARCHAR2, p_kind VARCHAR2, p_result OUT CLOB);
  PROCEDURE save_requirement(p_user_id VARCHAR2, p_kind VARCHAR2, p_target_id VARCHAR2, p_subject VARCHAR2,
                             p_min_mark NUMBER, p_weight NUMBER, p_result OUT CLOB);
  PROCEDURE delete_requirement(p_user_id VARCHAR2, p_kind VARCHAR2, p_target_id VARCHAR2, p_subject VARCHAR2,
                               p_result OUT CLOB);
  PROCEDURE update_target(p_user_id VARCHAR2, p_kind VARCHAR2, p_target_id VARCHAR2, p_min_average NUMBER,
                          p_source_note VARCHAR2, p_result OUT CLOB);
END pkg_admin;
/

CREATE OR REPLACE PACKAGE BODY pkg_admin AS

  PROCEDURE assert_admin(p_user_id VARCHAR2) IS
    l_role users.user_role%TYPE;
  BEGIN
    BEGIN
      SELECT user_role INTO l_role FROM users WHERE id = p_user_id AND is_active = 1;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_unauthorized, 'User not found');
    END;
    IF l_role <> 'admin' THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Only administrators can do this');
    END IF;
  END assert_admin;

  PROCEDURE check_kind(p_kind VARCHAR2) IS
  BEGIN
    IF p_kind IS NULL OR p_kind NOT IN ('pathway', 'programme') THEN
      pkg_util.fail(pkg_util.c_validation, 'kind must be pathway or programme');
    END IF;
  END check_kind;

  FUNCTION target_exists(p_kind VARCHAR2, p_target_id VARCHAR2) RETURN NUMBER IS
    l_n NUMBER;
  BEGIN
    IF p_kind = 'pathway' THEN
      SELECT COUNT(*) INTO l_n FROM pathways WHERE id = p_target_id;
    ELSE
      SELECT COUNT(*) INTO l_n FROM programmes WHERE id = p_target_id;
    END IF;
    RETURN l_n;
  END target_exists;

  ----------------------------------------------------------------------------------------
  PROCEDURE overview(p_user_id VARCHAR2, p_result OUT CLOB) IS
    l_out   JSON_OBJECT_T := JSON_OBJECT_T();
    l_roles JSON_OBJECT_T := JSON_OBJECT_T();
    l_n     NUMBER;
  BEGIN
    assert_admin(p_user_id);

    FOR r IN (SELECT user_role, COUNT(*) AS n FROM users WHERE is_active = 1 GROUP BY user_role) LOOP
      pkg_util.put_num(l_roles, r.user_role, r.n);
    END LOOP;
    l_out.put('activeUsersByRole', l_roles);

    SELECT COUNT(*) INTO l_n FROM users WHERE is_active = 0;
    pkg_util.put_num(l_out, 'deactivatedUsers', l_n);
    SELECT COUNT(*) INTO l_n FROM users WHERE created_at >= SYSTIMESTAMP - INTERVAL '7' DAY;
    pkg_util.put_num(l_out, 'newUsersLast7Days', l_n);
    SELECT COUNT(*) INTO l_n FROM report_uploads WHERE status IN ('flagged', 'pending');
    pkg_util.put_num(l_out, 'reportsAwaitingReview', l_n);
    SELECT COUNT(*) INTO l_n FROM report_uploads;
    pkg_util.put_num(l_out, 'reportsTotal', l_n);
    SELECT COUNT(*) INTO l_n FROM practice_attempts WHERE taken_at >= SYSTIMESTAMP - INTERVAL '7' DAY;
    pkg_util.put_num(l_out, 'practiceAttemptsLast7Days', l_n);
    SELECT COUNT(*) INTO l_n FROM quizzes;
    pkg_util.put_num(l_out, 'quizzes', l_n);
    SELECT COUNT(*) INTO l_n FROM resources;
    pkg_util.put_num(l_out, 'resources', l_n);
    SELECT COUNT(*) INTO l_n FROM topics;
    pkg_util.put_num(l_out, 'topics', l_n);
    SELECT COUNT(*) INTO l_n FROM topic_questions;
    pkg_util.put_num(l_out, 'topicQuestions', l_n);
    SELECT COUNT(*) INTO l_n FROM pathways;
    pkg_util.put_num(l_out, 'pathways', l_n);
    SELECT COUNT(*) INTO l_n FROM programmes;
    pkg_util.put_num(l_out, 'programmes', l_n);

    p_result := l_out.to_clob();
  END overview;

  ----------------------------------------------------------------------------------------
  PROCEDURE list_users(p_user_id VARCHAR2, p_search VARCHAR2, p_role VARCHAR2, p_result OUT CLOB) IS
    l_arr JSON_ARRAY_T := JSON_ARRAY_T();
    l_row JSON_OBJECT_T;
  BEGIN
    assert_admin(p_user_id);
    FOR r IN (SELECT * FROM (
                SELECT id, first_name, last_name, email, user_role, is_active, is_verified, created_at, last_login
                  FROM users
                 WHERE (p_role IS NULL OR user_role = p_role)
                   AND (p_search IS NULL
                        OR UPPER(first_name || ' ' || last_name || ' ' || email) LIKE '%' || UPPER(p_search) || '%')
                 ORDER BY created_at DESC)
               WHERE ROWNUM <= 200) LOOP
      l_row := JSON_OBJECT_T();
      pkg_util.put_str(l_row, '_id', r.id);
      pkg_util.put_str(l_row, 'fullName', r.first_name || ' ' || r.last_name);
      pkg_util.put_str(l_row, 'email', r.email);
      pkg_util.put_str(l_row, 'role', r.user_role);
      pkg_util.put_bool(l_row, 'isActive', r.is_active);
      pkg_util.put_bool(l_row, 'isVerified', r.is_verified);
      pkg_util.put_ts(l_row, 'createdAt', r.created_at);
      pkg_util.put_ts(l_row, 'lastLogin', r.last_login);
      l_arr.append(l_row);
    END LOOP;
    p_result := l_arr.to_clob();
  END list_users;

  ----------------------------------------------------------------------------------------
  PROCEDURE set_role(p_user_id VARCHAR2, p_target_id VARCHAR2, p_role VARCHAR2, p_result OUT CLOB) IS
    l_old    users.user_role%TYPE;
    l_admins NUMBER;
    l_obj    JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    assert_admin(p_user_id);
    IF p_role IS NULL OR p_role NOT IN ('student', 'teacher', 'manager', 'admin') THEN
      pkg_util.fail(pkg_util.c_validation, 'Role must be student, teacher, manager or admin');
    END IF;
    BEGIN
      SELECT user_role INTO l_old FROM users WHERE id = p_target_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'User not found');
    END;
    IF l_old = 'admin' AND p_role <> 'admin' THEN
      SELECT COUNT(*) INTO l_admins FROM users WHERE user_role = 'admin' AND is_active = 1;
      IF l_admins <= 1 THEN
        pkg_util.fail(pkg_util.c_conflict, 'There must always be at least one active administrator');
      END IF;
      IF p_target_id = p_user_id THEN
        pkg_util.fail(pkg_util.c_conflict, 'You cannot remove your own administrator role');
      END IF;
    END IF;
    UPDATE users SET user_role = p_role WHERE id = p_target_id;
    pkg_util.put_str(l_obj, '_id', p_target_id);
    pkg_util.put_str(l_obj, 'role', p_role);
    p_result := l_obj.to_clob();
  END set_role;

  ----------------------------------------------------------------------------------------
  PROCEDURE set_active(p_user_id VARCHAR2, p_target_id VARCHAR2, p_active NUMBER, p_result OUT CLOB) IS
    l_role   users.user_role%TYPE;
    l_admins NUMBER;
    l_flag   NUMBER := CASE WHEN p_active = 1 THEN 1 ELSE 0 END;
    l_obj    JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    assert_admin(p_user_id);
    BEGIN
      SELECT user_role INTO l_role FROM users WHERE id = p_target_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'User not found');
    END;
    IF l_flag = 0 THEN
      IF p_target_id = p_user_id THEN
        pkg_util.fail(pkg_util.c_conflict, 'You cannot deactivate your own account');
      END IF;
      IF l_role = 'admin' THEN
        SELECT COUNT(*) INTO l_admins FROM users WHERE user_role = 'admin' AND is_active = 1;
        IF l_admins <= 1 THEN
          pkg_util.fail(pkg_util.c_conflict, 'There must always be at least one active administrator');
        END IF;
      END IF;
    END IF;
    UPDATE users SET is_active = l_flag WHERE id = p_target_id;
    pkg_util.put_str(l_obj, '_id', p_target_id);
    pkg_util.put_bool(l_obj, 'isActive', l_flag);
    p_result := l_obj.to_clob();
  END set_active;

  ----------------------------------------------------------------------------------------
  PROCEDURE list_audit(p_user_id VARCHAR2, p_table VARCHAR2, p_result OUT CLOB) IS
    l_arr JSON_ARRAY_T := JSON_ARRAY_T();
    l_row JSON_OBJECT_T;
  BEGIN
    assert_admin(p_user_id);
    FOR r IN (SELECT * FROM (
                SELECT table_name, action, record_key, old_value, new_value, changed_at
                  FROM audit_log
                 WHERE p_table IS NULL OR table_name = UPPER(p_table)
                 ORDER BY changed_at DESC)
               WHERE ROWNUM <= 200) LOOP
      l_row := JSON_OBJECT_T();
      pkg_util.put_str(l_row, 'table', r.table_name);
      pkg_util.put_str(l_row, 'action', r.action);
      pkg_util.put_str(l_row, 'recordKey', r.record_key);
      pkg_util.put_str(l_row, 'oldValue', r.old_value);
      pkg_util.put_str(l_row, 'newValue', r.new_value);
      pkg_util.put_ts(l_row, 'changedAt', r.changed_at);
      l_arr.append(l_row);
    END LOOP;
    p_result := l_arr.to_clob();
  END list_audit;

  ----------------------------------------------------------------------------------------
  PROCEDURE list_criteria(p_user_id VARCHAR2, p_kind VARCHAR2, p_result OUT CLOB) IS
    l_arr  JSON_ARRAY_T := JSON_ARRAY_T();
    l_row  JSON_OBJECT_T;
    l_reqs JSON_ARRAY_T;
    l_req  JSON_OBJECT_T;
  BEGIN
    assert_admin(p_user_id);
    check_kind(p_kind);

    IF p_kind = 'pathway' THEN
      FOR t IN (SELECT id, code, name, source_note FROM pathways ORDER BY code) LOOP
        l_row := JSON_OBJECT_T();
        l_reqs := JSON_ARRAY_T();
        pkg_util.put_str(l_row, '_id', t.id);
        pkg_util.put_str(l_row, 'name', t.code || ': ' || t.name);
        pkg_util.put_str(l_row, 'sourceNote', t.source_note);
        FOR q IN (SELECT subject_name, min_mark, weight FROM pathway_requirements
                   WHERE pathway_id = t.id ORDER BY subject_name) LOOP
          l_req := JSON_OBJECT_T();
          pkg_util.put_str(l_req, 'subject', q.subject_name);
          pkg_util.put_num(l_req, 'minMark', q.min_mark);
          pkg_util.put_num(l_req, 'weight', q.weight);
          l_reqs.append(l_req);
        END LOOP;
        l_row.put('requirements', l_reqs);
        l_arr.append(l_row);
      END LOOP;
    ELSE
      FOR t IN (SELECT id, institution, name, entry_level, min_average, source_note
                  FROM programmes ORDER BY entry_level, institution, name) LOOP
        l_row := JSON_OBJECT_T();
        l_reqs := JSON_ARRAY_T();
        pkg_util.put_str(l_row, '_id', t.id);
        pkg_util.put_str(l_row, 'name', t.name);
        pkg_util.put_str(l_row, 'institution', t.institution);
        pkg_util.put_str(l_row, 'entryLevel', t.entry_level);
        pkg_util.put_num(l_row, 'minAverage', t.min_average);
        pkg_util.put_str(l_row, 'sourceNote', t.source_note);
        FOR q IN (SELECT subject_name, min_mark, weight FROM programme_requirements
                   WHERE programme_id = t.id ORDER BY subject_name) LOOP
          l_req := JSON_OBJECT_T();
          pkg_util.put_str(l_req, 'subject', q.subject_name);
          pkg_util.put_num(l_req, 'minMark', q.min_mark);
          pkg_util.put_num(l_req, 'weight', q.weight);
          l_reqs.append(l_req);
        END LOOP;
        l_row.put('requirements', l_reqs);
        l_arr.append(l_row);
      END LOOP;
    END IF;
    p_result := l_arr.to_clob();
  END list_criteria;

  ----------------------------------------------------------------------------------------
  PROCEDURE save_requirement(p_user_id VARCHAR2, p_kind VARCHAR2, p_target_id VARCHAR2, p_subject VARCHAR2,
                             p_min_mark NUMBER, p_weight NUMBER, p_result OUT CLOB) IS
    l_subject VARCHAR2(100) := TRIM(p_subject);
    l_weight  NUMBER := NVL(p_weight, 1);
    l_obj     JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    assert_admin(p_user_id);
    check_kind(p_kind);
    IF l_subject IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Subject is required');
    END IF;
    IF p_min_mark IS NULL OR p_min_mark < 0 OR p_min_mark > 100 THEN
      pkg_util.fail(pkg_util.c_validation, 'Minimum mark must be between 0 and 100');
    END IF;
    IF l_weight <= 0 OR l_weight > 9.9 THEN
      pkg_util.fail(pkg_util.c_validation, 'Weight must be above 0 and at most 9.9');
    END IF;
    IF target_exists(p_kind, p_target_id) = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'Pathway or programme not found');
    END IF;

    IF p_kind = 'pathway' THEN
      MERGE INTO pathway_requirements d
      USING (SELECT p_target_id AS pid, l_subject AS sname FROM dual) s
         ON (d.pathway_id = s.pid AND LOWER(d.subject_name) = LOWER(s.sname))
       WHEN MATCHED THEN UPDATE SET d.min_mark = p_min_mark, d.weight = l_weight
       WHEN NOT MATCHED THEN INSERT (pathway_id, subject_name, min_mark, weight)
            VALUES (s.pid, s.sname, p_min_mark, l_weight);
    ELSE
      MERGE INTO programme_requirements d
      USING (SELECT p_target_id AS pid, l_subject AS sname FROM dual) s
         ON (d.programme_id = s.pid AND LOWER(d.subject_name) = LOWER(s.sname))
       WHEN MATCHED THEN UPDATE SET d.min_mark = p_min_mark, d.weight = l_weight
       WHEN NOT MATCHED THEN INSERT (programme_id, subject_name, min_mark, weight)
            VALUES (s.pid, s.sname, p_min_mark, l_weight);
    END IF;
    pkg_util.put_str(l_obj, 'subject', l_subject);
    p_result := l_obj.to_clob();
  END save_requirement;

  ----------------------------------------------------------------------------------------
  PROCEDURE delete_requirement(p_user_id VARCHAR2, p_kind VARCHAR2, p_target_id VARCHAR2, p_subject VARCHAR2,
                               p_result OUT CLOB) IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    assert_admin(p_user_id);
    check_kind(p_kind);
    IF p_kind = 'pathway' THEN
      DELETE FROM pathway_requirements
       WHERE pathway_id = p_target_id AND LOWER(subject_name) = LOWER(TRIM(p_subject));
    ELSE
      DELETE FROM programme_requirements
       WHERE programme_id = p_target_id AND LOWER(subject_name) = LOWER(TRIM(p_subject));
    END IF;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'Requirement not found');
    END IF;
    pkg_util.put_str(l_obj, 'deleted', TRIM(p_subject));
    p_result := l_obj.to_clob();
  END delete_requirement;

  ----------------------------------------------------------------------------------------
  PROCEDURE update_target(p_user_id VARCHAR2, p_kind VARCHAR2, p_target_id VARCHAR2, p_min_average NUMBER,
                          p_source_note VARCHAR2, p_result OUT CLOB) IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    assert_admin(p_user_id);
    check_kind(p_kind);
    IF target_exists(p_kind, p_target_id) = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'Pathway or programme not found');
    END IF;
    IF p_kind = 'programme' THEN
      IF p_min_average IS NOT NULL AND (p_min_average < 0 OR p_min_average > 100) THEN
        pkg_util.fail(pkg_util.c_validation, 'Minimum average must be between 0 and 100');
      END IF;
      UPDATE programmes
         SET min_average = NVL(p_min_average, min_average),
             source_note = NVL(SUBSTR(p_source_note, 1, 300), source_note)
       WHERE id = p_target_id;
    ELSE
      UPDATE pathways
         SET source_note = NVL(SUBSTR(p_source_note, 1, 300), source_note)
       WHERE id = p_target_id;
    END IF;
    pkg_util.put_str(l_obj, '_id', p_target_id);
    p_result := l_obj.to_clob();
  END update_target;

END pkg_admin;
/
