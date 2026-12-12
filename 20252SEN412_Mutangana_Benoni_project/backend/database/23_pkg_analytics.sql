-- Progress analytics: one call returns everything the student's charts need.
CREATE OR REPLACE PACKAGE pkg_analytics AS
  PROCEDURE student_dashboard(p_user_id VARCHAR2, p_result OUT CLOB);
END pkg_analytics;
/
CREATE OR REPLACE PACKAGE BODY pkg_analytics AS

  PROCEDURE student_dashboard(p_user_id VARCHAR2, p_result OUT CLOB) IS
    l_out      JSON_OBJECT_T := JSON_OBJECT_T();
    l_sum      JSON_OBJECT_T := JSON_OBJECT_T();
    l_arr      JSON_ARRAY_T;
    l_row      JSON_OBJECT_T;
    l_attempts NUMBER;
    l_avg      NUMBER;
    l_lessons  NUMBER;
    l_mastered NUMBER;
    l_improv   NUMBER;
    l_needs    NUMBER;
    l_quizzes  NUMBER;
    l_qavg     NUMBER;
    l_active   NUMBER;
  BEGIN
    -- headline numbers
    SELECT COUNT(*), NVL(ROUND(AVG(score), 1), 0) INTO l_attempts, l_avg
      FROM practice_attempts WHERE user_id = p_user_id;

    SELECT COUNT(*) INTO l_lessons FROM lesson_progress WHERE user_id = p_user_id;

    SELECT NVL(SUM(CASE WHEN status = 'mastered' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN status = 'improving' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN status = 'needs_teaching' THEN 1 ELSE 0 END), 0)
      INTO l_mastered, l_improv, l_needs
      FROM topic_mastery WHERE user_id = p_user_id;

    SELECT COUNT(*), NVL(ROUND(AVG(score), 1), 0) INTO l_quizzes, l_qavg
      FROM assessment_results WHERE user_id = p_user_id;

    SELECT COUNT(DISTINCT TRUNC(taken_at)) INTO l_active
      FROM practice_attempts
     WHERE user_id = p_user_id AND taken_at >= SYSTIMESTAMP - INTERVAL '30' DAY;

    pkg_util.put_num(l_sum, 'practiceAttempts', l_attempts);
    pkg_util.put_num(l_sum, 'practiceAverage', l_avg);
    pkg_util.put_num(l_sum, 'lessonsCompleted', l_lessons);
    pkg_util.put_num(l_sum, 'topicsMastered', l_mastered);
    pkg_util.put_num(l_sum, 'topicsImproving', l_improv);
    pkg_util.put_num(l_sum, 'topicsNeedingTeaching', l_needs);
    pkg_util.put_num(l_sum, 'quizzesTaken', l_quizzes);
    pkg_util.put_num(l_sum, 'quizAverage', l_qavg);
    pkg_util.put_num(l_sum, 'activeDaysLast30', l_active);
    l_out.put('summary', l_sum);

    -- practice score per day, last 30 days
    l_arr := JSON_ARRAY_T();
    FOR r IN (SELECT TO_CHAR(TRUNC(taken_at), 'YYYY-MM-DD') AS day_txt,
                     ROUND(AVG(score), 1)                   AS avg_score,
                     COUNT(*)                               AS tries
                FROM practice_attempts
               WHERE user_id = p_user_id
                 AND taken_at >= SYSTIMESTAMP - INTERVAL '30' DAY
               GROUP BY TRUNC(taken_at)
               ORDER BY TRUNC(taken_at)) LOOP
      l_row := JSON_OBJECT_T();
      pkg_util.put_str(l_row, 'date', r.day_txt);
      pkg_util.put_num(l_row, 'score', r.avg_score);
      pkg_util.put_num(l_row, 'attempts', r.tries);
      l_arr.append(l_row);
    END LOOP;
    l_out.put('practiceTimeline', l_arr);

    -- mastery per topic
    l_arr := JSON_ARRAY_T();
    FOR r IN (SELECT s.name AS subject_name, t.name AS topic_name, m.mastery_score, m.status
                FROM topic_mastery m
                JOIN topics   t ON t.id = m.topic_id
                JOIN subjects s ON s.id = t.subject_id
               WHERE m.user_id = p_user_id
               ORDER BY m.mastery_score, s.name, t.name) LOOP
      l_row := JSON_OBJECT_T();
      pkg_util.put_str(l_row, 'subject', r.subject_name);
      pkg_util.put_str(l_row, 'topic', r.topic_name);
      pkg_util.put_num(l_row, 'mastery', r.mastery_score);
      pkg_util.put_str(l_row, 'status', r.status);
      l_arr.append(l_row);
    END LOOP;
    l_out.put('topics', l_arr);

    -- last 10 quiz results, newest first
    l_arr := JSON_ARRAY_T();
    FOR r IN (SELECT title, score, day_txt
                FROM (SELECT q.title AS title, a.score AS score,
                             TO_CHAR(a.created_at, 'YYYY-MM-DD') AS day_txt
                        FROM assessment_results a
                        JOIN quizzes q ON q.id = a.quiz_id
                       WHERE a.user_id = p_user_id
                       ORDER BY a.created_at DESC)
               WHERE ROWNUM <= 10) LOOP
      l_row := JSON_OBJECT_T();
      pkg_util.put_str(l_row, 'title', r.title);
      pkg_util.put_num(l_row, 'score', r.score);
      pkg_util.put_str(l_row, 'date', r.day_txt);
      l_arr.append(l_row);
    END LOOP;
    l_out.put('quizScores', l_arr);

    -- school report averages over time (rejected reports are left out)
    l_arr := JSON_ARRAY_T();
    FOR r IN (SELECT class_level, school_year, term, computed_average, status
                FROM report_uploads
               WHERE user_id = p_user_id AND status <> 'rejected' AND computed_average IS NOT NULL
               ORDER BY school_year, term, uploaded_at) LOOP
      l_row := JSON_OBJECT_T();
      pkg_util.put_str(l_row, 'classLevel', r.class_level);
      pkg_util.put_num(l_row, 'schoolYear', r.school_year);
      pkg_util.put_num(l_row, 'term', r.term);
      pkg_util.put_num(l_row, 'average', r.computed_average);
      pkg_util.put_str(l_row, 'status', r.status);
      l_arr.append(l_row);
    END LOOP;
    l_out.put('reports', l_arr);

    p_result := l_out.to_clob();
  END student_dashboard;

END pkg_analytics;
/
