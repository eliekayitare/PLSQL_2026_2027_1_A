-- Users, authentication state and social connections.
-- Password hashing (bcrypt) and token generation stay in Node; this package stores hashes only.

CREATE OR REPLACE PACKAGE pkg_users AS
  PROCEDURE register_user(
    p_first_name       VARCHAR2,
    p_last_name        VARCHAR2,
    p_email            VARCHAR2,
    p_password_hash    VARCHAR2,
    p_role             VARCHAR2,
    p_academic_level   VARCHAR2,
    p_institution_name VARCHAR2,
    p_institution_type VARCHAR2,
    p_verify_token     VARCHAR2,
    p_verify_expire    TIMESTAMP WITH TIME ZONE,
    p_result           OUT CLOB);

  -- User document plus passwordHash; p_result is NULL when no user has that email
  PROCEDURE get_auth_by_email(p_email VARCHAR2, p_result OUT CLOB);
  -- User document for the auth middleware / sockets; p_result is NULL when the id is unknown
  PROCEDURE get_session_user(p_id VARCHAR2, p_result OUT CLOB);

  PROCEDURE record_login_failure(p_id VARCHAR2);
  PROCEDURE record_login_success(p_id VARCHAR2);

  PROCEDURE get_me(p_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE verify_email(p_token_hash VARCHAR2);
  PROCEDURE set_verification_token(p_id VARCHAR2, p_token_hash VARCHAR2, p_expire TIMESTAMP WITH TIME ZONE);
  PROCEDURE set_reset_token(p_id VARCHAR2, p_token_hash VARCHAR2, p_expire TIMESTAMP WITH TIME ZONE);
  PROCEDURE reset_password(p_token_hash VARCHAR2, p_password_hash VARCHAR2);
  PROCEDURE change_password(p_id VARCHAR2, p_password_hash VARCHAR2);

  PROCEDURE list_users(
    p_search     VARCHAR2,
    p_role       VARCHAR2,
    p_is_active  NUMBER,
    p_sort_by    VARCHAR2,
    p_sort_order VARCHAR2,
    p_page       NUMBER,
    p_limit      NUMBER,
    p_result     OUT CLOB);

  PROCEDURE get_profile(p_id VARCHAR2, p_result OUT CLOB);

  -- Only the listed columns can change. p_profile_patch is a JSON object limited to the keys
  -- location, dateOfBirth, subjects, learningStyle, preferredStudyTime, studyEnvironment,
  -- aiProfile, notifications (JSON merge-patch semantics); other keys are ignored.
  PROCEDURE update_profile(
    p_id               VARCHAR2,
    p_first_name       VARCHAR2,
    p_last_name        VARCHAR2,
    p_phone            VARCHAR2,
    p_bio              VARCHAR2,
    p_avatar_url       VARCHAR2,
    p_avatar_public_id VARCHAR2,
    p_academic_level   VARCHAR2,
    p_institution_name VARCHAR2,
    p_institution_type VARCHAR2,
    p_institution_dept VARCHAR2,
    p_profile_patch    CLOB,
    p_result           OUT CLOB);

  PROCEDURE update_profile_json(p_id VARCHAR2, p_profile_patch CLOB, p_result OUT CLOB);
  PROCEDURE get_statistics(p_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE set_role(p_id VARCHAR2, p_role VARCHAR2, p_permissions CLOB, p_result OUT CLOB);
  PROCEDURE set_status(p_id VARCHAR2, p_is_active NUMBER, p_result OUT CLOB);
  PROCEDURE search_users(p_query VARCHAR2, p_role VARCHAR2, p_limit NUMBER, p_result OUT CLOB);
  PROCEDURE add_friend(p_user_id VARCHAR2, p_friend_id VARCHAR2);
END pkg_users;
/

CREATE OR REPLACE PACKAGE BODY pkg_users AS

  TYPE t_keys IS TABLE OF VARCHAR2(30);
  c_profile_keys CONSTANT t_keys := t_keys(
    'location', 'dateOfBirth', 'subjects', 'learningStyle',
    'preferredStudyTime', 'studyEnvironment', 'aiProfile', 'notifications');

  ----------------------------------------------------------------------------------------
  FUNCTION default_permissions(p_role VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_role
      WHEN 'student' THEN '["create_study_groups"]'
      WHEN 'teacher' THEN '["create_study_groups","moderate_discussions","create_assessments"]'
      WHEN 'manager' THEN '["create_study_groups","manage_users","access_analytics","moderate_discussions","create_assessments","view_all_progress"]'
      WHEN 'admin'   THEN '["system_admin","manage_users","access_analytics","manage_content","moderate_discussions","create_assessments","view_all_progress"]'
      ELSE '["create_study_groups"]'
    END;
  END default_permissions;

  FUNCTION fetch_user(p_id VARCHAR2) RETURN users%ROWTYPE IS
    r users%ROWTYPE;
  BEGIN
    SELECT * INTO r FROM users WHERE id = p_id;
    RETURN r;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      pkg_util.fail(pkg_util.c_not_found, 'User not found');
      RETURN r;
  END fetch_user;

  -- Study groups of a user: ids only, or small objects when p_detailed
  FUNCTION groups_arr(p_user_id VARCHAR2, p_detailed BOOLEAN) RETURN JSON_ARRAY_T IS
    l_arr JSON_ARRAY_T := JSON_ARRAY_T();
    l_obj JSON_OBJECT_T;
  BEGIN
    FOR g IN (SELECT sg.id, sg.name, sg.subject, sg.group_level,
                     (SELECT COUNT(*) FROM study_group_members x
                       WHERE x.group_id = sg.id AND x.is_active = 1) AS member_count
                FROM study_group_members m
                JOIN study_groups sg ON sg.id = m.group_id
               WHERE m.user_id = p_user_id AND m.is_active = 1 AND sg.is_active = 1
               ORDER BY sg.created_at) LOOP
      IF p_detailed THEN
        l_obj := JSON_OBJECT_T();
        pkg_util.put_str(l_obj, '_id', g.id);
        pkg_util.put_str(l_obj, 'name', g.name);
        pkg_util.put_str(l_obj, 'subject', g.subject);
        pkg_util.put_str(l_obj, 'level', g.group_level);
        pkg_util.put_num(l_obj, 'memberCount', g.member_count);
        l_arr.append(l_obj);
      ELSE
        l_arr.append(g.id);
      END IF;
    END LOOP;
    RETURN l_arr;
  END groups_arr;

  FUNCTION friends_arr(p_user_id VARCHAR2) RETURN JSON_ARRAY_T IS
    l_arr JSON_ARRAY_T := JSON_ARRAY_T();
    l_obj JSON_OBJECT_T;
  BEGIN
    FOR f IN (SELECT friend_id, status, added_at FROM friendships WHERE user_id = p_user_id ORDER BY added_at) LOOP
      l_obj := JSON_OBJECT_T();
      pkg_util.put_str(l_obj, 'user', f.friend_id);
      pkg_util.put_str(l_obj, 'status', f.status);
      pkg_util.put_ts (l_obj, 'addedAt', f.added_at);
      l_arr.append(l_obj);
    END LOOP;
    RETURN l_arr;
  END friends_arr;

  FUNCTION stats_obj(r users%ROWTYPE) RETURN JSON_OBJECT_T IS
    l_stats  JSON_OBJECT_T := JSON_OBJECT_T();
    l_streak JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    pkg_util.put_num(l_stats, 'totalStudyTime', r.stat_total_study_time);
    pkg_util.put_num(l_streak, 'current', r.stat_streak_current);
    pkg_util.put_num(l_streak, 'longest', r.stat_streak_longest);
    l_stats.put('studyStreak', l_streak);
    pkg_util.put_ts (l_stats, 'lastStudyDate', r.stat_last_study_date);
    pkg_util.put_num(l_stats, 'completedQuizzes', r.stat_completed_quizzes);
    pkg_util.put_num(l_stats, 'averageQuizScore', r.stat_average_quiz_score);
    RETURN l_stats;
  END stats_obj;

  -- The user document returned by the API (never contains the password hash)
  FUNCTION user_obj(r users%ROWTYPE, p_detailed BOOLEAN DEFAULT FALSE) RETURN JSON_OBJECT_T IS
    o         JSON_OBJECT_T := JSON_OBJECT_T();
    l_avatar  JSON_OBJECT_T := JSON_OBJECT_T();
    l_inst    JSON_OBJECT_T := JSON_OBJECT_T();
    l_profile JSON_OBJECT_T;
  BEGIN
    pkg_util.put_str(o, '_id', r.id);
    pkg_util.put_str(o, 'id', r.id);
    pkg_util.put_str(o, 'firstName', r.first_name);
    pkg_util.put_str(o, 'lastName', r.last_name);
    pkg_util.put_str(o, 'fullName', r.first_name || ' ' || r.last_name);
    pkg_util.put_str(o, 'email', r.email);
    pkg_util.put_str(o, 'role', r.user_role);
    pkg_util.put_json(o, 'permissions', r.permissions, '[]');

    pkg_util.put_str(l_avatar, 'url', r.avatar_url);
    pkg_util.put_str(l_avatar, 'public_id', r.avatar_public_id);
    o.put('avatar', l_avatar);

    pkg_util.put_str(o, 'phone', r.phone);
    pkg_util.put_str(o, 'bio', r.bio);
    pkg_util.put_str(o, 'academicLevel', r.academic_level);
    pkg_util.put_str(l_inst, 'name', r.institution_name);
    pkg_util.put_str(l_inst, 'type', r.institution_type);
    pkg_util.put_str(l_inst, 'department', r.institution_department);
    o.put('institution', l_inst);

    -- location, subjects, learningStyle, ... live in the profile JSON column
    l_profile := JSON_OBJECT_T(r.profile);
    FOR i IN 1 .. c_profile_keys.COUNT LOOP
      IF l_profile.has(c_profile_keys(i)) THEN
        o.put(c_profile_keys(i), l_profile.get(c_profile_keys(i)));
      END IF;
    END LOOP;

    o.put('statistics', stats_obj(r));
    o.put('studyGroups', groups_arr(r.id, p_detailed));
    o.put('friends', friends_arr(r.id));

    pkg_util.put_bool(o, 'isVerified', r.is_verified);
    pkg_util.put_bool(o, 'isActive', r.is_active);
    pkg_util.put_bool(o, 'isLocked', pkg_util.is_locked(r.lock_until));
    pkg_util.put_ts  (o, 'lockUntil', r.lock_until);
    pkg_util.put_ts  (o, 'lastLogin', r.last_login);
    pkg_util.put_num (o, 'loginAttempts', r.login_attempts);
    pkg_util.put_ts  (o, 'createdAt', r.created_at);
    pkg_util.put_ts  (o, 'updatedAt', r.updated_at);
    RETURN o;
  END user_obj;

  PROCEDURE apply_profile_patch(p_id VARCHAR2, p_patch CLOB) IS
    l_src      JSON_OBJECT_T;
    l_filtered JSON_OBJECT_T := JSON_OBJECT_T();
    l_text     CLOB;
  BEGIN
    IF p_patch IS NULL OR DBMS_LOB.GETLENGTH(p_patch) = 0 THEN
      RETURN;
    END IF;
    l_src := JSON_OBJECT_T(p_patch);
    FOR i IN 1 .. c_profile_keys.COUNT LOOP
      IF l_src.has(c_profile_keys(i)) THEN
        l_filtered.put(c_profile_keys(i), l_src.get(c_profile_keys(i)));
      END IF;
    END LOOP;
    IF l_filtered.get_size = 0 THEN
      RETURN;
    END IF;
    l_text := l_filtered.to_clob();
    UPDATE users
       SET profile    = JSON_MERGEPATCH(profile, l_text RETURNING CLOB),
           updated_at = SYSTIMESTAMP
     WHERE id = p_id;
  END apply_profile_patch;

  ----------------------------------------------------------------------------------------
  -- Registration and authentication
  ----------------------------------------------------------------------------------------
  PROCEDURE register_user(
    p_first_name       VARCHAR2,
    p_last_name        VARCHAR2,
    p_email            VARCHAR2,
    p_password_hash    VARCHAR2,
    p_role             VARCHAR2,
    p_academic_level   VARCHAR2,
    p_institution_name VARCHAR2,
    p_institution_type VARCHAR2,
    p_verify_token     VARCHAR2,
    p_verify_expire    TIMESTAMP WITH TIME ZONE,
    p_result           OUT CLOB)
  IS
    l_id    VARCHAR2(32);
    l_email VARCHAR2(255) := LOWER(TRIM(p_email));
    l_role  VARCHAR2(20)  := NVL(p_role, 'student');
    l_perms VARCHAR2(500);
    r       users%ROWTYPE;
  BEGIN
    IF l_role NOT IN ('student', 'teacher') THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Only student and teacher accounts can be created through registration');
    END IF;

    l_perms := default_permissions(l_role);

    INSERT INTO users (first_name, last_name, email, password_hash, user_role, permissions,
                       academic_level, institution_name, institution_type, verify_token, verify_expire)
    VALUES (p_first_name, p_last_name, l_email, p_password_hash, l_role, l_perms,
            p_academic_level, p_institution_name, p_institution_type, p_verify_token, p_verify_expire)
    RETURNING id INTO l_id;

    INSERT INTO progress (user_id) VALUES (l_id);
    INSERT INTO goals (user_id, title, description, goal_type, category, target_value, target_unit, priority)
    VALUES (l_id, 'Complete Profile', 'Fill out your learning preferences and academic information',
            'custom', 'completion', 1, 'count', 'medium');

    r := fetch_user(l_id);
    p_result := user_obj(r).to_clob();
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      pkg_util.fail(pkg_util.c_conflict, 'User with this email already exists');
  END register_user;

  PROCEDURE get_auth_by_email(p_email VARCHAR2, p_result OUT CLOB) IS
    r users%ROWTYPE;
    o JSON_OBJECT_T;
  BEGIN
    BEGIN
      SELECT * INTO r FROM users WHERE email = LOWER(TRIM(p_email));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_result := NULL;
        RETURN;
    END;
    o := user_obj(r);
    pkg_util.put_str(o, 'passwordHash', r.password_hash);
    p_result := o.to_clob();
  END get_auth_by_email;

  PROCEDURE get_session_user(p_id VARCHAR2, p_result OUT CLOB) IS
    r users%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO r FROM users WHERE id = p_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_result := NULL;
        RETURN;
    END;

    -- Touch last_login at most every 5 minutes instead of on every request
    UPDATE users
       SET last_login = SYSTIMESTAMP
     WHERE id = p_id
       AND is_active = 1
       AND (lock_until IS NULL OR lock_until <= SYSTIMESTAMP)
       AND (last_login IS NULL OR last_login < SYSTIMESTAMP - INTERVAL '5' MINUTE);

    p_result := user_obj(r).to_clob();
  END get_session_user;

  PROCEDURE record_login_failure(p_id VARCHAR2) IS
  BEGIN
    -- An expired lock restarts the counter at 1; the 5th failure locks the account for 2 hours
    UPDATE users
       SET login_attempts = CASE WHEN lock_until IS NOT NULL AND lock_until < SYSTIMESTAMP
                                 THEN 1 ELSE login_attempts + 1 END,
           lock_until     = CASE WHEN lock_until IS NOT NULL AND lock_until < SYSTIMESTAMP THEN NULL
                                 WHEN lock_until IS NULL AND login_attempts + 1 >= 5
                                      THEN SYSTIMESTAMP + INTERVAL '2' HOUR
                                 ELSE lock_until END,
           updated_at     = SYSTIMESTAMP
     WHERE id = p_id;
  END record_login_failure;

  PROCEDURE record_login_success(p_id VARCHAR2) IS
  BEGIN
    UPDATE users
       SET login_attempts = 0,
           lock_until     = NULL,
           last_login     = SYSTIMESTAMP,
           updated_at     = SYSTIMESTAMP
     WHERE id = p_id;
  END record_login_success;

  PROCEDURE get_me(p_id VARCHAR2, p_result OUT CLOB) IS
    r users%ROWTYPE;
  BEGIN
    r := fetch_user(p_id);
    p_result := user_obj(r, TRUE).to_clob();
  END get_me;

  PROCEDURE verify_email(p_token_hash VARCHAR2) IS
  BEGIN
    UPDATE users
       SET is_verified = 1, verify_token = NULL, verify_expire = NULL, updated_at = SYSTIMESTAMP
     WHERE verify_token = p_token_hash
       AND verify_expire > SYSTIMESTAMP;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_util.fail(pkg_util.c_validation, 'Invalid or expired verification token');
    END IF;
  END verify_email;

  PROCEDURE set_verification_token(p_id VARCHAR2, p_token_hash VARCHAR2, p_expire TIMESTAMP WITH TIME ZONE) IS
  BEGIN
    UPDATE users SET verify_token = p_token_hash, verify_expire = p_expire, updated_at = SYSTIMESTAMP WHERE id = p_id;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'User not found');
    END IF;
  END set_verification_token;

  PROCEDURE set_reset_token(p_id VARCHAR2, p_token_hash VARCHAR2, p_expire TIMESTAMP WITH TIME ZONE) IS
  BEGIN
    UPDATE users SET reset_token = p_token_hash, reset_expire = p_expire, updated_at = SYSTIMESTAMP WHERE id = p_id;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'User not found');
    END IF;
  END set_reset_token;

  PROCEDURE reset_password(p_token_hash VARCHAR2, p_password_hash VARCHAR2) IS
  BEGIN
    UPDATE users
       SET password_hash  = p_password_hash,
           reset_token    = NULL,
           reset_expire   = NULL,
           login_attempts = 0,
           lock_until     = NULL,
           updated_at     = SYSTIMESTAMP
     WHERE reset_token = p_token_hash
       AND reset_expire > SYSTIMESTAMP;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_util.fail(pkg_util.c_validation, 'Invalid or expired reset token');
    END IF;
  END reset_password;

  PROCEDURE change_password(p_id VARCHAR2, p_password_hash VARCHAR2) IS
  BEGIN
    UPDATE users SET password_hash = p_password_hash, updated_at = SYSTIMESTAMP WHERE id = p_id;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'User not found');
    END IF;
  END change_password;

  ----------------------------------------------------------------------------------------
  -- Directory
  ----------------------------------------------------------------------------------------
  PROCEDURE list_users(
    p_search     VARCHAR2,
    p_role       VARCHAR2,
    p_is_active  NUMBER,
    p_sort_by    VARCHAR2,
    p_sort_order VARCHAR2,
    p_page       NUMBER,
    p_limit      NUMBER,
    p_result     OUT CLOB)
  IS
    l_page  NUMBER := GREATEST(NVL(TRUNC(p_page), 1), 1);
    l_limit NUMBER := TRUNC(pkg_util.clamp(p_limit, 1, 100, 10));
    l_pat   VARCHAR2(600) := pkg_util.like_pattern(p_search);
    l_col   VARCHAR2(30);
    l_dir   VARCHAR2(4);
    l_where CONSTANT VARCHAR2(1000) :=
      ' WHERE (:s0 IS NULL OR LOWER(first_name) LIKE :s1 ESCAPE ''\'' OR LOWER(last_name) LIKE :s2 ESCAPE ''\'' OR LOWER(email) LIKE :s3 ESCAPE ''\'')' ||
      ' AND (:r0 IS NULL OR user_role = :r1) AND (:a0 IS NULL OR is_active = :a1)';
    l_total NUMBER;
    l_cur   SYS_REFCURSOR;
    l_id    VARCHAR2(32);
    l_docs  JSON_ARRAY_T := JSON_ARRAY_T();
    r       users%ROWTYPE;
  BEGIN
    l_col := CASE p_sort_by
               WHEN 'firstName' THEN 'first_name'
               WHEN 'lastName'  THEN 'last_name'
               WHEN 'email'     THEN 'email'
               WHEN 'role'      THEN 'user_role'
               WHEN 'lastLogin' THEN 'last_login'
               ELSE 'created_at'
             END;
    l_dir := CASE WHEN LOWER(NVL(p_sort_order, 'desc')) = 'asc' THEN 'ASC' ELSE 'DESC' END;

    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM users' || l_where
      INTO l_total
      USING l_pat, l_pat, l_pat, l_pat, p_role, p_role, p_is_active, p_is_active;

    OPEN l_cur FOR
      'SELECT id FROM (SELECT id, ROW_NUMBER() OVER (ORDER BY ' || l_col || ' ' || l_dir || ', id) AS rn FROM users' ||
      l_where || ') WHERE rn > :lo AND rn <= :hi ORDER BY rn'
      USING l_pat, l_pat, l_pat, l_pat, p_role, p_role, p_is_active, p_is_active,
            (l_page - 1) * l_limit, l_page * l_limit;
    LOOP
      FETCH l_cur INTO l_id;
      EXIT WHEN l_cur%NOTFOUND;
      r := fetch_user(l_id);
      l_docs.append(user_obj(r, TRUE));
    END LOOP;
    CLOSE l_cur;

    p_result := pkg_util.page_obj(l_docs, l_total, l_page, l_limit).to_clob();
  END list_users;

  PROCEDURE get_profile(p_id VARCHAR2, p_result OUT CLOB) IS
    r      users%ROWTYPE;
    o      JSON_OBJECT_T;
    l_prog JSON_OBJECT_T;
  BEGIN
    r := fetch_user(p_id);
    o := user_obj(r, TRUE);
    l_prog := pkg_progress.progress_obj(p_id);
    IF l_prog IS NULL THEN
      o.put_null('progress');
    ELSE
      o.put('progress', l_prog);
    END IF;
    p_result := o.to_clob();
  END get_profile;

  PROCEDURE update_profile(
    p_id               VARCHAR2,
    p_first_name       VARCHAR2,
    p_last_name        VARCHAR2,
    p_phone            VARCHAR2,
    p_bio              VARCHAR2,
    p_avatar_url       VARCHAR2,
    p_avatar_public_id VARCHAR2,
    p_academic_level   VARCHAR2,
    p_institution_name VARCHAR2,
    p_institution_type VARCHAR2,
    p_institution_dept VARCHAR2,
    p_profile_patch    CLOB,
    p_result           OUT CLOB)
  IS
    r users%ROWTYPE;
  BEGIN
    UPDATE users
       SET first_name             = NVL(p_first_name, first_name),
           last_name              = NVL(p_last_name, last_name),
           phone                  = NVL(p_phone, phone),
           bio                    = NVL(p_bio, bio),
           avatar_url             = NVL(p_avatar_url, avatar_url),
           avatar_public_id       = NVL(p_avatar_public_id, avatar_public_id),
           academic_level         = NVL(p_academic_level, academic_level),
           institution_name       = NVL(p_institution_name, institution_name),
           institution_type       = NVL(p_institution_type, institution_type),
           institution_department = NVL(p_institution_dept, institution_department),
           updated_at             = SYSTIMESTAMP
     WHERE id = p_id;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'User not found');
    END IF;

    apply_profile_patch(p_id, p_profile_patch);

    r := fetch_user(p_id);
    p_result := user_obj(r).to_clob();
  END update_profile;

  PROCEDURE update_profile_json(p_id VARCHAR2, p_profile_patch CLOB, p_result OUT CLOB) IS
    r users%ROWTYPE;
  BEGIN
    r := fetch_user(p_id);
    apply_profile_patch(p_id, p_profile_patch);
    r := fetch_user(p_id);
    p_result := user_obj(r).to_clob();
  END update_profile_json;

  PROCEDURE get_statistics(p_id VARCHAR2, p_result OUT CLOB) IS
    r           users%ROWTYPE;
    o           JSON_OBJECT_T := JSON_OBJECT_T();
    l_prog      JSON_OBJECT_T := JSON_OBJECT_T();
    l_streaks   JSON_OBJECT_T;
    l_has_prog  NUMBER;
    l_total     NUMBER;
    l_ach       NUMBER;
    l_completed NUMBER;
    l_active    NUMBER;
  BEGIN
    r := fetch_user(p_id);
    o.put('user', stats_obj(r));

    SELECT COUNT(*), NVL(MAX(total_study_time), 0) INTO l_has_prog, l_total FROM progress WHERE user_id = p_id;
    IF l_has_prog = 0 THEN
      o.put_null('progress');
    ELSE
      SELECT COUNT(*) INTO l_ach FROM achievements WHERE user_id = p_id;
      SELECT COUNT(CASE WHEN status = 'completed' THEN 1 END),
             COUNT(CASE WHEN status = 'active' THEN 1 END)
        INTO l_completed, l_active
        FROM goals WHERE user_id = p_id;
      l_streaks := pkg_progress.streaks_obj(p_id);
      pkg_util.put_num(l_prog, 'totalStudyTime', l_total);
      l_prog.put('streaks', l_streaks);
      pkg_util.put_num(l_prog, 'achievements', l_ach);
      pkg_util.put_num(l_prog, 'completedGoals', l_completed);
      pkg_util.put_num(l_prog, 'activeGoals', l_active);
      o.put('progress', l_prog);
    END IF;
    p_result := o.to_clob();
  END get_statistics;

  PROCEDURE set_role(p_id VARCHAR2, p_role VARCHAR2, p_permissions CLOB, p_result OUT CLOB) IS
    r       users%ROWTYPE;
    l_perms CLOB;
  BEGIN
    IF p_role IS NULL OR p_role NOT IN ('student', 'teacher', 'manager', 'admin') THEN
      pkg_util.fail(pkg_util.c_validation, 'Invalid role');
    END IF;
    IF p_permissions IS NULL OR DBMS_LOB.GETLENGTH(p_permissions) = 0 THEN
      l_perms := TO_CLOB(default_permissions(p_role));
    ELSE
      l_perms := p_permissions;
    END IF;
    UPDATE users
       SET user_role   = p_role,
           permissions = l_perms,
           updated_at  = SYSTIMESTAMP
     WHERE id = p_id;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'User not found');
    END IF;
    r := fetch_user(p_id);
    p_result := user_obj(r).to_clob();
  END set_role;

  PROCEDURE set_status(p_id VARCHAR2, p_is_active NUMBER, p_result OUT CLOB) IS
    r users%ROWTYPE;
  BEGIN
    IF p_is_active IS NULL OR p_is_active NOT IN (0, 1) THEN
      pkg_util.fail(pkg_util.c_validation, 'isActive must be true or false');
    END IF;
    UPDATE users SET is_active = p_is_active, updated_at = SYSTIMESTAMP WHERE id = p_id;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'User not found');
    END IF;
    r := fetch_user(p_id);
    p_result := user_obj(r).to_clob();
  END set_status;

  PROCEDURE search_users(p_query VARCHAR2, p_role VARCHAR2, p_limit NUMBER, p_result OUT CLOB) IS
    l_pat   VARCHAR2(600) := pkg_util.like_pattern(p_query);
    l_limit NUMBER := TRUNC(pkg_util.clamp(p_limit, 1, 50, 10));
    l_arr   JSON_ARRAY_T := JSON_ARRAY_T();
    l_obj   JSON_OBJECT_T;
    l_avatar JSON_OBJECT_T;
  BEGIN
    FOR u IN (SELECT id, first_name, last_name, email, avatar_url, avatar_public_id, user_role, academic_level
                FROM users
               WHERE is_active = 1
                 AND (LOWER(first_name) LIKE l_pat ESCAPE '\'
                      OR LOWER(last_name) LIKE l_pat ESCAPE '\'
                      OR LOWER(email) LIKE l_pat ESCAPE '\')
                 AND (p_role IS NULL OR user_role = p_role)
               ORDER BY first_name, last_name
               FETCH FIRST l_limit ROWS ONLY) LOOP
      l_obj    := JSON_OBJECT_T();
      l_avatar := JSON_OBJECT_T();
      pkg_util.put_str(l_obj, '_id', u.id);
      pkg_util.put_str(l_obj, 'firstName', u.first_name);
      pkg_util.put_str(l_obj, 'lastName', u.last_name);
      pkg_util.put_str(l_obj, 'email', u.email);
      pkg_util.put_str(l_avatar, 'url', u.avatar_url);
      pkg_util.put_str(l_avatar, 'public_id', u.avatar_public_id);
      l_obj.put('avatar', l_avatar);
      pkg_util.put_str(l_obj, 'role', u.user_role);
      pkg_util.put_str(l_obj, 'academicLevel', u.academic_level);
      l_arr.append(l_obj);
    END LOOP;
    p_result := l_arr.to_clob();
  END search_users;

  PROCEDURE add_friend(p_user_id VARCHAR2, p_friend_id VARCHAR2) IS
    l_count  NUMBER;
    l_status VARCHAR2(10);
  BEGIN
    IF p_user_id = p_friend_id THEN
      pkg_util.fail(pkg_util.c_validation, 'Cannot add yourself as a friend');
    END IF;

    SELECT COUNT(*) INTO l_count FROM users WHERE id = p_friend_id;
    IF l_count = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'User not found');
    END IF;

    BEGIN
      SELECT status INTO l_status FROM friendships WHERE user_id = p_user_id AND friend_id = p_friend_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_status := NULL;
    END;

    IF l_status = 'accepted' THEN
      pkg_util.fail(pkg_util.c_conflict, 'Already friends');
    ELSIF l_status = 'pending' THEN
      pkg_util.fail(pkg_util.c_conflict, 'Friend request already sent');
    ELSIF l_status = 'blocked' THEN
      pkg_util.fail(pkg_util.c_forbidden, 'This connection is blocked');
    END IF;

    INSERT INTO friendships (user_id, friend_id, status) VALUES (p_user_id, p_friend_id, 'pending');
  END add_friend;

END pkg_users;
/
