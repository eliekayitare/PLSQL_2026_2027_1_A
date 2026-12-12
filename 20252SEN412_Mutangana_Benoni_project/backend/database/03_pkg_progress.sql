-- Study progress: sessions, goals, achievements, streaks, assessment results, insights.
-- All procedures return their payload as JSON text in p_result.

CREATE OR REPLACE PACKAGE pkg_progress AS
  PROCEDURE ensure_progress(p_user_id VARCHAR2);

  FUNCTION streaks_obj(p_user_id VARCHAR2) RETURN JSON_OBJECT_T;
  -- Full progress document, or NULL when the user has no progress row yet
  FUNCTION progress_obj(p_user_id VARCHAR2) RETURN JSON_OBJECT_T;

  PROCEDURE get_progress(p_user_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE get_stats(p_user_id VARCHAR2, p_result OUT CLOB);

  PROCEDURE add_study_session(
    p_user_id       VARCHAR2,
    p_subject       VARCHAR2,
    p_topic         VARCHAR2,
    p_duration      NUMBER,
    p_activity_type VARCHAR2,
    p_notes         VARCHAR2,
    p_mood          VARCHAR2,
    p_focus_level   NUMBER,
    p_result        OUT CLOB);

  PROCEDURE add_goal(
    p_user_id      VARCHAR2,
    p_title        VARCHAR2,
    p_description  VARCHAR2,
    p_goal_type    VARCHAR2,
    p_category     VARCHAR2,
    p_target_value NUMBER,
    p_target_unit  VARCHAR2,
    p_deadline     TIMESTAMP WITH TIME ZONE,
    p_subject      VARCHAR2,
    p_priority     VARCHAR2,
    p_result       OUT CLOB);

  PROCEDURE update_goal_progress(p_user_id VARCHAR2, p_goal_id VARCHAR2, p_progress NUMBER, p_result OUT CLOB);
  PROCEDURE get_insights(p_user_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE get_analytics(p_user_id VARCHAR2, p_result OUT CLOB);

  -- Called by pkg_quizzes.submit_attempt
  PROCEDURE record_assessment(
    p_user_id         VARCHAR2,
    p_quiz_id         VARCHAR2,
    p_subject         VARCHAR2,
    p_score           NUMBER,
    p_total_questions NUMBER,
    p_correct         NUMBER,
    p_time_spent      NUMBER,
    p_passed          NUMBER);
END pkg_progress;
/

CREATE OR REPLACE PACKAGE BODY pkg_progress AS

  ----------------------------------------------------------------------------------------
  -- JSON list builders (set-based; each returns a JSON array as text)
  ----------------------------------------------------------------------------------------
  FUNCTION sessions_json(p_user_id VARCHAR2) RETURN CLOB IS
    l_out CLOB;
  BEGIN
    SELECT NVL(JSON_ARRAYAGG(
             JSON_OBJECT(
               '_id'             VALUE s.id,
               'startTime'       VALUE pkg_util.iso(s.start_time),
               'endTime'         VALUE pkg_util.iso(s.end_time),
               'duration'        VALUE s.duration,
               'subject'         VALUE s.subject,
               'topic'           VALUE s.topic,
               'activityType'    VALUE s.activity_type,
               'notes'           VALUE s.notes,
               'mood'            VALUE s.mood,
               'focusLevel'      VALUE s.focus_level,
               'difficultyLevel' VALUE s.difficulty_level,
               'productivity'    VALUE s.productivity,
               'resources'       VALUE JSON_QUERY(s.details, '$.resources') FORMAT JSON,
               'environment'     VALUE JSON_QUERY(s.details, '$.environment') FORMAT JSON
               RETURNING CLOB) FORMAT JSON
             ORDER BY s.start_time RETURNING CLOB), TO_CLOB('[]'))
      INTO l_out
      FROM study_sessions s
     WHERE s.user_id = p_user_id;
    RETURN l_out;
  END sessions_json;

  FUNCTION assessments_json(p_user_id VARCHAR2) RETURN CLOB IS
    l_out CLOB;
  BEGIN
    SELECT NVL(JSON_ARRAYAGG(
             JSON_OBJECT(
               '_id'            VALUE a.id,
               'quiz'           VALUE a.quiz_id,
               'score'          VALUE a.score,
               'totalQuestions' VALUE a.total_questions,
               'correctAnswers' VALUE a.correct_answers,
               'timeSpent'      VALUE a.time_spent,
               'attemptNumber'  VALUE a.attempt_number,
               'passed'         VALUE CASE WHEN a.passed = 1 THEN 'true' ELSE 'false' END FORMAT JSON,
               'improvement'    VALUE a.improvement,
               'createdAt'      VALUE pkg_util.iso(a.created_at)
               RETURNING CLOB) FORMAT JSON
             ORDER BY a.created_at RETURNING CLOB), TO_CLOB('[]'))
      INTO l_out
      FROM assessment_results a
     WHERE a.user_id = p_user_id;
    RETURN l_out;
  END assessments_json;

  FUNCTION goals_json(p_user_id VARCHAR2, p_goal_id VARCHAR2 DEFAULT NULL) RETURN CLOB IS
    l_out CLOB;
  BEGIN
    SELECT NVL(JSON_ARRAYAGG(
             JSON_OBJECT(
               '_id'             VALUE g.id,
               'title'           VALUE g.title,
               'description'     VALUE g.description,
               'type'            VALUE g.goal_type,
               'category'        VALUE g.category,
               'target'          VALUE JSON_OBJECT('value' VALUE g.target_value, 'unit' VALUE g.target_unit) FORMAT JSON,
               'currentProgress' VALUE g.current_progress,
               'deadline'        VALUE pkg_util.iso(g.deadline),
               'subject'         VALUE g.subject,
               'priority'        VALUE g.priority,
               'status'          VALUE g.status,
               'completedAt'     VALUE pkg_util.iso(g.completed_at),
               'createdAt'       VALUE pkg_util.iso(g.created_at)
               RETURNING CLOB) FORMAT JSON
             ORDER BY g.created_at RETURNING CLOB), TO_CLOB('[]'))
      INTO l_out
      FROM goals g
     WHERE g.user_id = p_user_id
       AND (p_goal_id IS NULL OR g.id = p_goal_id);
    RETURN l_out;
  END goals_json;

  FUNCTION achievements_json(p_user_id VARCHAR2) RETURN CLOB IS
    l_out CLOB;
  BEGIN
    SELECT NVL(JSON_ARRAYAGG(
             JSON_OBJECT(
               '_id'         VALUE a.id,
               'title'       VALUE a.title,
               'description' VALUE a.description,
               'icon'        VALUE a.icon,
               'category'    VALUE a.category,
               'points'      VALUE a.points,
               'earnedAt'    VALUE pkg_util.iso(a.earned_at)
               RETURNING CLOB) FORMAT JSON
             ORDER BY a.earned_at RETURNING CLOB), TO_CLOB('[]'))
      INTO l_out
      FROM achievements a
     WHERE a.user_id = p_user_id;
    RETURN l_out;
  END achievements_json;

  FUNCTION subject_averages_json(p_user_id VARCHAR2) RETURN CLOB IS
    l_out CLOB;
  BEGIN
    SELECT NVL(JSON_ARRAYAGG(
             JSON_OBJECT(
               'subject'     VALUE s.subject,
               'average'     VALUE s.avg_score,
               'improvement' VALUE s.improvement,
               'lastUpdated' VALUE pkg_util.iso(s.last_updated)
               RETURNING CLOB) FORMAT JSON
             ORDER BY s.subject RETURNING CLOB), TO_CLOB('[]'))
      INTO l_out
      FROM subject_averages s
     WHERE s.user_id = p_user_id;
    RETURN l_out;
  END subject_averages_json;

  FUNCTION skill_levels_json(p_user_id VARCHAR2) RETURN CLOB IS
    l_out CLOB;
  BEGIN
    SELECT NVL(JSON_ARRAYAGG(
             JSON_OBJECT(
               'subject'        VALUE s.subject,
               'level'          VALUE s.skill_level,
               'experience'     VALUE s.experience,
               'masteredTopics' VALUE s.mastered_topics FORMAT JSON,
               'weakTopics'     VALUE s.weak_topics FORMAT JSON,
               'trend'          VALUE s.trend,
               'lastUpdated'    VALUE pkg_util.iso(s.last_updated)
               RETURNING CLOB) FORMAT JSON
             ORDER BY s.subject RETURNING CLOB), TO_CLOB('[]'))
      INTO l_out
      FROM skill_levels s
     WHERE s.user_id = p_user_id;
    RETURN l_out;
  END skill_levels_json;

  ----------------------------------------------------------------------------------------
  PROCEDURE ensure_progress(p_user_id VARCHAR2) IS
  BEGIN
    INSERT INTO progress (user_id) VALUES (p_user_id);
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      NULL;
  END ensure_progress;

  FUNCTION streaks_obj(p_user_id VARCHAR2) RETURN JSON_OBJECT_T IS
    r        progress%ROWTYPE;
    l_out    JSON_OBJECT_T := JSON_OBJECT_T();
    l_cur    JSON_OBJECT_T := JSON_OBJECT_T();
    l_long   JSON_OBJECT_T := JSON_OBJECT_T();
    l_week   JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    BEGIN
      SELECT * INTO r FROM progress WHERE user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN NULL;
    END;
    pkg_util.put_num(l_cur, 'days', r.streak_current_days);
    pkg_util.put_ts (l_cur, 'startDate', r.streak_current_start);
    pkg_util.put_ts (l_cur, 'lastStudyDate', r.streak_current_last);
    pkg_util.put_num(l_long, 'days', r.streak_longest_days);
    pkg_util.put_ts (l_long, 'startDate', r.streak_longest_start);
    pkg_util.put_ts (l_long, 'endDate', r.streak_longest_end);
    pkg_util.put_num(l_week, 'current', r.weekly_current);
    pkg_util.put_num(l_week, 'target', r.weekly_target);
    l_out.put('current', l_cur);
    l_out.put('longest', l_long);
    l_out.put('weekly', l_week);
    RETURN l_out;
  END streaks_obj;

  FUNCTION progress_obj(p_user_id VARCHAR2) RETURN JSON_OBJECT_T IS
    r            progress%ROWTYPE;
    u            users%ROWTYPE;
    o            JSON_OBJECT_T := JSON_OBJECT_T();
    l_user       JSON_OBJECT_T := JSON_OBJECT_T();
    l_avatar     JSON_OBJECT_T := JSON_OBJECT_T();
    l_week_start TIMESTAMP WITH TIME ZONE;
    l_month_start TIMESTAMP WITH TIME ZONE;
    l_weekly     NUMBER;
    l_monthly    NUMBER;
    l_xp         NUMBER;
  BEGIN
    BEGIN
      SELECT * INTO r FROM progress WHERE user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN NULL;
    END;
    SELECT * INTO u FROM users WHERE id = p_user_id;

    -- week starts on Sunday (matches the old JavaScript getDay() logic); 2000-01-02 was a Sunday
    l_week_start  := CAST(TRUNC(SYSDATE) - MOD(TRUNC(SYSDATE) - DATE '2000-01-02', 7) AS TIMESTAMP WITH TIME ZONE);
    l_month_start := CAST(TRUNC(SYSDATE, 'MM') AS TIMESTAMP WITH TIME ZONE);

    SELECT NVL(SUM(CASE WHEN start_time >= l_week_start THEN duration END), 0),
           NVL(SUM(CASE WHEN start_time >= l_month_start THEN duration END), 0)
      INTO l_weekly, l_monthly
      FROM study_sessions
     WHERE user_id = p_user_id;

    SELECT NVL(SUM(experience), 0) INTO l_xp FROM skill_levels WHERE user_id = p_user_id;

    pkg_util.put_str(o, '_id', r.user_id);

    pkg_util.put_str(l_user, '_id', u.id);
    pkg_util.put_str(l_user, 'firstName', u.first_name);
    pkg_util.put_str(l_user, 'lastName', u.last_name);
    pkg_util.put_str(l_user, 'email', u.email);
    pkg_util.put_str(l_avatar, 'url', u.avatar_url);
    pkg_util.put_str(l_avatar, 'public_id', u.avatar_public_id);
    l_user.put('avatar', l_avatar);
    o.put('user', l_user);

    o.put('studySessions',     JSON_ELEMENT_T.parse(sessions_json(p_user_id)));
    pkg_util.put_num(o, 'totalStudyTime', r.total_study_time);
    o.put('assessmentResults', JSON_ELEMENT_T.parse(assessments_json(p_user_id)));
    pkg_util.put_num(o, 'overallAverage', r.overall_average);
    o.put('subjectAverages',   JSON_ELEMENT_T.parse(subject_averages_json(p_user_id)));
    o.put('goals',             JSON_ELEMENT_T.parse(goals_json(p_user_id)));
    o.put('achievements',      JSON_ELEMENT_T.parse(achievements_json(p_user_id)));
    o.put('streaks',           streaks_obj(p_user_id));
    o.put('skillLevels',       JSON_ELEMENT_T.parse(skill_levels_json(p_user_id)));
    pkg_util.put_json(o, 'analytics', r.analytics, '{}');
    pkg_util.put_json(o, 'collaboration', r.collaboration, '{}');
    pkg_util.put_json(o, 'revisionSchedule', r.revision_schedule, '{}');
    pkg_util.put_num(o, 'weeklyStudyTime', l_weekly);
    pkg_util.put_num(o, 'monthlyStudyTime', l_monthly);
    pkg_util.put_num(o, 'currentLevel', FLOOR(l_xp / 1000) + 1);
    pkg_util.put_ts (o, 'createdAt', r.created_at);
    pkg_util.put_ts (o, 'updatedAt', r.updated_at);
    RETURN o;
  END progress_obj;

  ----------------------------------------------------------------------------------------
  PROCEDURE get_progress(p_user_id VARCHAR2, p_result OUT CLOB) IS
  BEGIN
    ensure_progress(p_user_id);
    p_result := progress_obj(p_user_id).to_clob();
  END get_progress;

  PROCEDURE get_stats(p_user_id VARCHAR2, p_result OUT CLOB) IS
    r             progress%ROWTYPE;
    o             JSON_OBJECT_T := JSON_OBJECT_T();
    l_recent      JSON_ARRAY_T  := JSON_ARRAY_T();
    l_tasks       JSON_ARRAY_T  := JSON_ARRAY_T();
    l_item        JSON_OBJECT_T;
    l_today       TIMESTAMP WITH TIME ZONE;
    l_week_start  TIMESTAMP WITH TIME ZONE;
    l_month_start TIMESTAMP WITH TIME ZONE;
    l_today_min   NUMBER := 0;
    l_week_min    NUMBER := 0;
    l_month_min   NUMBER := 0;
    l_quizzes     NUMBER := 0;
    l_achievements NUMBER := 0;
    l_groups      NUMBER := 0;
    l_has_progress BOOLEAN := TRUE;
  BEGIN
    SELECT COUNT(*) INTO l_groups
      FROM study_group_members m
      JOIN study_groups g ON g.id = m.group_id
     WHERE m.user_id = p_user_id AND m.is_active = 1 AND g.is_active = 1;

    BEGIN
      SELECT * INTO r FROM progress WHERE user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_has_progress := FALSE;
    END;

    IF l_has_progress THEN
      l_today       := CAST(TRUNC(SYSDATE) AS TIMESTAMP WITH TIME ZONE);
      l_week_start  := CAST(TRUNC(SYSDATE) - MOD(TRUNC(SYSDATE) - DATE '2000-01-02', 7) AS TIMESTAMP WITH TIME ZONE);
      l_month_start := CAST(TRUNC(SYSDATE, 'MM') AS TIMESTAMP WITH TIME ZONE);

      SELECT NVL(SUM(CASE WHEN start_time >= l_today THEN duration END), 0),
             NVL(SUM(CASE WHEN start_time >= l_week_start THEN duration END), 0),
             NVL(SUM(CASE WHEN start_time >= l_month_start THEN duration END), 0)
        INTO l_today_min, l_week_min, l_month_min
        FROM study_sessions
       WHERE user_id = p_user_id;

      SELECT COUNT(*) INTO l_quizzes FROM assessment_results WHERE user_id = p_user_id;
      SELECT COUNT(*) INTO l_achievements FROM achievements WHERE user_id = p_user_id;

      -- latest 5 quiz results, then latest 3 study sessions, capped at 5 entries in total
      FOR a IN (SELECT ar.id, NVL(q.title, 'Quiz') AS title, ar.score, ar.created_at
                  FROM assessment_results ar
                  LEFT JOIN quizzes q ON q.id = ar.quiz_id
                 WHERE ar.user_id = p_user_id
                 ORDER BY ar.created_at DESC
                 FETCH FIRST 5 ROWS ONLY) LOOP
        l_item := JSON_OBJECT_T();
        pkg_util.put_str(l_item, 'id', a.id);
        pkg_util.put_str(l_item, 'type', 'quiz');
        pkg_util.put_str(l_item, 'title', a.title);
        pkg_util.put_num(l_item, 'score', ROUND(a.score));
        pkg_util.put_ts (l_item, 'at', a.created_at);
        l_recent.append(l_item);
      END LOOP;

      FOR s IN (SELECT id, subject, duration, start_time
                  FROM study_sessions
                 WHERE user_id = p_user_id
                 ORDER BY start_time DESC
                 FETCH FIRST 3 ROWS ONLY) LOOP
        EXIT WHEN l_recent.get_size >= 5;
        l_item := JSON_OBJECT_T();
        pkg_util.put_str(l_item, 'id', s.id);
        pkg_util.put_str(l_item, 'type', 'study');
        pkg_util.put_str(l_item, 'title', s.subject || ' Study Session');
        pkg_util.put_num(l_item, 'duration', s.duration);
        pkg_util.put_ts (l_item, 'at', s.start_time);
        l_recent.append(l_item);
      END LOOP;

      FOR g IN (SELECT id, title, deadline, priority
                  FROM goals
                 WHERE user_id = p_user_id AND status = 'active'
                 ORDER BY created_at
                 FETCH FIRST 4 ROWS ONLY) LOOP
        l_item := JSON_OBJECT_T();
        pkg_util.put_str(l_item, 'id', g.id);
        pkg_util.put_str(l_item, 'title', g.title);
        pkg_util.put_ts (l_item, 'deadline', g.deadline);
        pkg_util.put_str(l_item, 'priority', g.priority);
        l_tasks.append(l_item);
      END LOOP;
    END IF;

    pkg_util.put_num(o, 'todayStudyTime', l_today_min);
    pkg_util.put_num(o, 'weeklyStudyTime', l_week_min);
    pkg_util.put_num(o, 'monthlyStudyTime', l_month_min);
    IF l_has_progress THEN
      pkg_util.put_num(o, 'totalStudyTime', r.total_study_time);
      pkg_util.put_num(o, 'currentStreak', r.streak_current_days);
      pkg_util.put_num(o, 'longestStreak', r.streak_longest_days);
      pkg_util.put_num(o, 'averageScore', ROUND(r.overall_average));
    ELSE
      pkg_util.put_num(o, 'totalStudyTime', 0);
      pkg_util.put_num(o, 'currentStreak', 0);
      pkg_util.put_num(o, 'longestStreak', 0);
      pkg_util.put_num(o, 'averageScore', 0);
    END IF;
    pkg_util.put_num(o, 'completedQuizzes', l_quizzes);
    pkg_util.put_num(o, 'studyGroups', l_groups);
    pkg_util.put_num(o, 'achievements', l_achievements);
    o.put('recentActivity', l_recent);
    o.put('upcomingTasks', l_tasks);
    p_result := o.to_clob();
  END get_stats;

  ----------------------------------------------------------------------------------------
  PROCEDURE add_study_session(
    p_user_id       VARCHAR2,
    p_subject       VARCHAR2,
    p_topic         VARCHAR2,
    p_duration      NUMBER,
    p_activity_type VARCHAR2,
    p_notes         VARCHAR2,
    p_mood          VARCHAR2,
    p_focus_level   NUMBER,
    p_result        OUT CLOB)
  IS
    r          progress%ROWTYPE;
    l_now      TIMESTAMP WITH TIME ZONE := SYSTIMESTAMP;
    l_today    DATE := TRUNC(SYSDATE);
    l_last     DATE;
    l_days     NUMBER;
    l_start    TIMESTAMP WITH TIME ZONE;
    l_duration NUMBER := NVL(p_duration, 0);
  BEGIN
    IF p_subject IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Subject is required');
    END IF;
    IF l_duration < 0 THEN
      pkg_util.fail(pkg_util.c_validation, 'Duration cannot be negative');
    END IF;

    ensure_progress(p_user_id);

    INSERT INTO study_sessions (user_id, start_time, end_time, duration, subject, topic,
                                activity_type, notes, mood, focus_level)
    VALUES (p_user_id, l_now, l_now + NUMTODSINTERVAL(l_duration, 'MINUTE'), l_duration, p_subject, p_topic,
            NVL(p_activity_type, 'study'), p_notes, p_mood, NVL(p_focus_level, 5));

    SELECT * INTO r FROM progress WHERE user_id = p_user_id FOR UPDATE;

    -- Streak: same day keeps it, the next day extends it, any gap restarts at 1
    IF r.streak_current_last IS NULL THEN
      l_days  := 1;
      l_start := l_now;
    ELSE
      l_last := TRUNC(CAST(r.streak_current_last AS DATE));
      IF l_last = l_today THEN
        l_days  := GREATEST(r.streak_current_days, 1);
        l_start := NVL(r.streak_current_start, l_now);
      ELSIF l_last = l_today - 1 THEN
        l_days  := r.streak_current_days + 1;
        l_start := NVL(r.streak_current_start, l_now);
      ELSE
        l_days  := 1;
        l_start := l_now;
      END IF;
    END IF;

    UPDATE progress
       SET total_study_time     = (SELECT NVL(SUM(duration), 0) FROM study_sessions WHERE user_id = p_user_id),
           streak_current_days  = l_days,
           streak_current_start = l_start,
           streak_current_last  = l_now,
           streak_longest_days  = CASE WHEN l_days > streak_longest_days THEN l_days ELSE streak_longest_days END,
           streak_longest_start = CASE WHEN l_days > streak_longest_days THEN l_start ELSE streak_longest_start END,
           streak_longest_end   = CASE WHEN l_days > streak_longest_days THEN l_now ELSE streak_longest_end END,
           updated_at           = l_now
     WHERE user_id = p_user_id;

    UPDATE users
       SET stat_total_study_time = stat_total_study_time + l_duration,
           stat_last_study_date  = l_now,
           stat_streak_current   = l_days,
           stat_streak_longest   = GREATEST(stat_streak_longest, l_days),
           updated_at            = l_now
     WHERE id = p_user_id;

    p_result := progress_obj(p_user_id).to_clob();
  END add_study_session;

  PROCEDURE add_goal(
    p_user_id      VARCHAR2,
    p_title        VARCHAR2,
    p_description  VARCHAR2,
    p_goal_type    VARCHAR2,
    p_category     VARCHAR2,
    p_target_value NUMBER,
    p_target_unit  VARCHAR2,
    p_deadline     TIMESTAMP WITH TIME ZONE,
    p_subject      VARCHAR2,
    p_priority     VARCHAR2,
    p_result       OUT CLOB)
  IS
    l_id   VARCHAR2(32);
    l_list JSON_ARRAY_T;
    l_goal JSON_ELEMENT_T;
  BEGIN
    IF p_title IS NULL OR p_goal_type IS NULL OR p_category IS NULL
       OR p_target_value IS NULL OR p_target_unit IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'title, type, category and target (value and unit) are required');
    END IF;

    ensure_progress(p_user_id);

    INSERT INTO goals (user_id, title, description, goal_type, category, target_value, target_unit,
                       deadline, subject, priority, status)
    VALUES (p_user_id, p_title, p_description, p_goal_type, p_category, p_target_value, p_target_unit,
            p_deadline, p_subject, NVL(p_priority, 'medium'), 'active')
    RETURNING id INTO l_id;

    l_list   := JSON_ARRAY_T(goals_json(p_user_id, l_id));
    l_goal   := l_list.get(0);
    p_result := l_goal.to_clob();
  END add_goal;

  PROCEDURE update_goal_progress(p_user_id VARCHAR2, p_goal_id VARCHAR2, p_progress NUMBER, p_result OUT CLOB) IS
    g            goals%ROWTYPE;
    l_priority_m NUMBER;
    l_type_m     NUMBER;
  BEGIN
    IF p_progress IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'progress is required');
    END IF;

    BEGIN
      SELECT * INTO g FROM goals WHERE id = p_goal_id AND user_id = p_user_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Goal not found');
    END;

    UPDATE goals SET current_progress = p_progress WHERE id = g.id;

    IF p_progress >= g.target_value AND g.status <> 'completed' THEN
      UPDATE goals SET status = 'completed', completed_at = SYSTIMESTAMP WHERE id = g.id;

      l_priority_m := CASE g.priority WHEN 'low' THEN 1 WHEN 'medium' THEN 1.5 WHEN 'high' THEN 2 WHEN 'urgent' THEN 3 ELSE 1 END;
      l_type_m     := CASE g.goal_type WHEN 'daily' THEN 1 WHEN 'weekly' THEN 2 WHEN 'monthly' THEN 4 WHEN 'custom' THEN 2 ELSE 1 END;

      INSERT INTO achievements (user_id, title, description, category, points)
      VALUES (p_user_id, 'Goal Achieved: ' || g.title, 'Successfully completed ' || g.title, g.category,
              ROUND(10 * l_priority_m * l_type_m));
    END IF;

    UPDATE progress SET updated_at = SYSTIMESTAMP WHERE user_id = p_user_id;
    p_result := progress_obj(p_user_id).to_clob();
  END update_goal_progress;

  ----------------------------------------------------------------------------------------
  PROCEDURE get_insights(p_user_id VARCHAR2, p_result OUT CLOB) IS
    l_insights  JSON_ARRAY_T := JSON_ARRAY_T();
    l_out       JSON_OBJECT_T := JSON_OBJECT_T();
    l_sessions  NUMBER;
    l_avg       NUMBER;
    l_last      TIMESTAMP WITH TIME ZONE;
    l_results   NUMBER;
    l_first     NUMBER;
    l_latest    NUMBER;

    PROCEDURE add_insight(p_type VARCHAR2, p_message VARCHAR2, p_confidence NUMBER, p_actionable NUMBER) IS
      l_item JSON_OBJECT_T := JSON_OBJECT_T();
    BEGIN
      pkg_util.put_str (l_item, 'type', p_type);
      pkg_util.put_str (l_item, 'message', p_message);
      pkg_util.put_num (l_item, 'confidence', p_confidence);
      pkg_util.put_bool(l_item, 'actionable', p_actionable);
      pkg_util.put_ts  (l_item, 'generatedAt', SYSTIMESTAMP);
      l_insights.append(l_item);
    END add_insight;
  BEGIN
    SELECT COUNT(*) INTO l_sessions FROM study_sessions WHERE user_id = p_user_id;

    IF l_sessions >= 5 THEN
      SELECT AVG(duration) INTO l_avg
        FROM (SELECT duration FROM study_sessions
               WHERE user_id = p_user_id
               ORDER BY start_time DESC
               FETCH FIRST 10 ROWS ONLY);
      IF l_avg < 25 THEN
        add_insight('opportunity', 'Consider longer study sessions for better focus and retention', 0.7, 1);
      END IF;

      SELECT streak_current_last INTO l_last FROM progress WHERE user_id = p_user_id;
      IF l_last IS NOT NULL AND TRUNC(SYSDATE) - TRUNC(CAST(l_last AS DATE)) > 2 THEN
        add_insight('risk', 'Your study streak is at risk. Consider a short study session today', 0.9, 1);
      END IF;
    END IF;

    SELECT COUNT(*) INTO l_results FROM assessment_results WHERE user_id = p_user_id;
    IF l_results >= 3 THEN
      SELECT MIN(score) KEEP (DENSE_RANK FIRST ORDER BY created_at),
             MAX(score) KEEP (DENSE_RANK LAST ORDER BY created_at)
        INTO l_first, l_latest
        FROM (SELECT score, created_at FROM assessment_results
               WHERE user_id = p_user_id
               ORDER BY created_at DESC
               FETCH FIRST 5 ROWS ONLY);
      IF l_latest > l_first THEN
        add_insight('strength', 'Your quiz scores are showing consistent improvement', 0.8, 0);
      END IF;
    END IF;

    l_out.put('insights', l_insights);
    p_result := l_out.to_clob();
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      -- user has no progress row yet: nothing to analyse
      l_out.put('insights', JSON_ARRAY_T());
      p_result := l_out.to_clob();
  END get_insights;

  PROCEDURE get_analytics(p_user_id VARCHAR2, p_result OUT CLOB) IS
    r      progress%ROWTYPE;
    l_an   JSON_OBJECT_T;
    l_out  JSON_OBJECT_T := JSON_OBJECT_T();
    PROCEDURE copy_key(p_key VARCHAR2) IS
    BEGIN
      IF l_an.has(p_key) THEN
        l_out.put(p_key, l_an.get(p_key));
      ELSE
        l_out.put(p_key, JSON_OBJECT_T());
      END IF;
    END copy_key;
  BEGIN
    BEGIN
      SELECT * INTO r FROM progress WHERE user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_out.put('studyPatterns', JSON_OBJECT_T());
        l_out.put('performancePatterns', JSON_OBJECT_T());
        l_out.put('skillLevels', JSON_ARRAY_T());
        p_result := l_out.to_clob();
        RETURN;
    END;
    l_an := JSON_OBJECT_T(r.analytics);
    copy_key('studyPatterns');
    copy_key('performancePatterns');
    l_out.put('skillLevels', JSON_ELEMENT_T.parse(skill_levels_json(p_user_id)));
    copy_key('effectiveness');
    p_result := l_out.to_clob();
  END get_analytics;

  ----------------------------------------------------------------------------------------
  PROCEDURE record_assessment(
    p_user_id         VARCHAR2,
    p_quiz_id         VARCHAR2,
    p_subject         VARCHAR2,
    p_score           NUMBER,
    p_total_questions NUMBER,
    p_correct         NUMBER,
    p_time_spent      NUMBER,
    p_passed          NUMBER)
  IS
    l_attempt   NUMBER;
    l_prev      NUMBER;
    l_improve   NUMBER := 0;
    l_overall   NUMBER;
    l_subject_avg NUMBER;
    l_count     NUMBER;
  BEGIN
    ensure_progress(p_user_id);

    SELECT COUNT(*) INTO l_attempt FROM assessment_results WHERE user_id = p_user_id AND quiz_id = p_quiz_id;
    IF l_attempt > 0 THEN
      SELECT MAX(score) KEEP (DENSE_RANK LAST ORDER BY created_at)
        INTO l_prev
        FROM assessment_results
       WHERE user_id = p_user_id AND quiz_id = p_quiz_id;
      l_improve := ROUND(p_score - NVL(l_prev, p_score), 2);
    END IF;

    INSERT INTO assessment_results (user_id, quiz_id, score, total_questions, correct_answers,
                                    time_spent, attempt_number, passed, improvement)
    VALUES (p_user_id, p_quiz_id, p_score, p_total_questions, p_correct,
            p_time_spent, l_attempt + 1, p_passed, l_improve);

    SELECT AVG(score), COUNT(*) INTO l_overall, l_count FROM assessment_results WHERE user_id = p_user_id;
    UPDATE progress SET overall_average = ROUND(l_overall, 2), updated_at = SYSTIMESTAMP WHERE user_id = p_user_id;

    UPDATE users
       SET stat_completed_quizzes  = l_count,
           stat_average_quiz_score = ROUND(l_overall, 2),
           updated_at              = SYSTIMESTAMP
     WHERE id = p_user_id;

    IF p_subject IS NOT NULL THEN
      SELECT AVG(ar.score) INTO l_subject_avg
        FROM assessment_results ar
        JOIN quizzes q ON q.id = ar.quiz_id
       WHERE ar.user_id = p_user_id AND q.subject = p_subject;

      MERGE INTO subject_averages s
      USING (SELECT p_user_id AS user_id, p_subject AS subject, ROUND(l_subject_avg, 2) AS avg_score FROM dual) d
         ON (s.user_id = d.user_id AND s.subject = d.subject)
       WHEN MATCHED THEN UPDATE SET
            s.improvement  = CASE WHEN s.avg_score > 0 THEN ROUND((d.avg_score - s.avg_score) / s.avg_score * 100, 2) ELSE 0 END,
            s.avg_score    = d.avg_score,
            s.last_updated = SYSTIMESTAMP
       WHEN NOT MATCHED THEN INSERT (user_id, subject, avg_score, improvement)
            VALUES (d.user_id, d.subject, d.avg_score, 0);
    END IF;
  END record_assessment;

END pkg_progress;
/
