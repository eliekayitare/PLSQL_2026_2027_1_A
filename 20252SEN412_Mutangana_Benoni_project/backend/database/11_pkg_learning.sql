-- Learning module: lessons, practice, topic mastery, weak-topic detection and level progression.
-- Every public procedure returns its payload as JSON text in p_result (same style as the other packages).
-- Business rules live here, in the database:
--   * topic mastery   = fn_mastery_score (weighted last three attempts)
--   * topic status    = topic_status      (not_started / needs_teaching / improving / mastered)
--   * level unlock    = is_ready_for_next_level (average mastery >= level requirement, every topic
--                       practised, no topic below c_min_topic_score)
--   * advance_level   = moves the student forward only when the rule above is met

CREATE OR REPLACE PACKAGE pkg_learning AS
  c_min_topic_score   CONSTANT NUMBER      := 50;   -- no topic of the level may be below this
  c_default_questions CONSTANT PLS_INTEGER := 5;

  FUNCTION topic_status(p_mastery NUMBER, p_attempts NUMBER, p_required NUMBER) RETURN VARCHAR2;
  FUNCTION level_mastery(p_user_id VARCHAR2, p_level_id VARCHAR2) RETURN NUMBER;
  -- 1 when the student may move on from the current level of the subject, else 0
  FUNCTION is_ready_for_next_level(p_user_id VARCHAR2, p_subject_id VARCHAR2) RETURN NUMBER;

  PROCEDURE list_subjects(p_user_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE get_subject(p_user_id VARCHAR2, p_subject_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE get_lesson(p_user_id VARCHAR2, p_lesson_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE complete_lesson(p_user_id VARCHAR2, p_lesson_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE get_practice(p_user_id VARCHAR2, p_topic_id VARCHAR2, p_count NUMBER, p_result OUT CLOB);
  -- p_answers: JSON array [{"id": "<questionId>", "answer": <choice index>}]
  PROCEDURE submit_practice(p_user_id VARCHAR2, p_topic_id VARCHAR2, p_answers CLOB, p_result OUT CLOB);
  PROCEDURE weak_topics(p_user_id VARCHAR2, p_subject_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE advance_level(p_user_id VARCHAR2, p_subject_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE get_overview(p_user_id VARCHAR2, p_result OUT CLOB);

  -- Content management (teachers, managers, administrators)
  PROCEDURE create_subject(p_user_id VARCHAR2, p_code VARCHAR2, p_name VARCHAR2, p_description VARCHAR2, p_result OUT CLOB);
  PROCEDURE create_level(p_user_id VARCHAR2, p_subject_id VARCHAR2, p_level_no NUMBER, p_name VARCHAR2,
                         p_required NUMBER, p_result OUT CLOB);
  PROCEDURE create_topic(p_user_id VARCHAR2, p_level_id VARCHAR2, p_name VARCHAR2, p_sort_order NUMBER,
                         p_result OUT CLOB);
  PROCEDURE create_lesson(p_user_id VARCHAR2, p_topic_id VARCHAR2, p_title VARCHAR2, p_summary VARCHAR2,
                          p_content CLOB, p_example CLOB, p_result OUT CLOB);
  PROCEDURE create_question(p_user_id VARCHAR2, p_topic_id VARCHAR2, p_question VARCHAR2, p_choices CLOB,
                            p_correct_index NUMBER, p_hint VARCHAR2, p_explanation VARCHAR2,
                            p_difficulty VARCHAR2, p_result OUT CLOB);
END pkg_learning;
/

CREATE OR REPLACE PACKAGE BODY pkg_learning AS

  TYPE t_topic IS RECORD (
    id          topics.id%TYPE,
    name        topics.name%TYPE,
    subject_id  topics.subject_id%TYPE,
    level_id    topics.level_id%TYPE,
    level_no    learning_levels.level_no%TYPE,
    required    learning_levels.required_mastery%TYPE
  );

  ----------------------------------------------------------------------------------------
  -- Private helpers
  ----------------------------------------------------------------------------------------
  PROCEDURE assert_staff(p_user_id VARCHAR2) IS
    l_role users.user_role%TYPE;
  BEGIN
    BEGIN
      SELECT user_role INTO l_role FROM users WHERE id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_unauthorized, 'User not found');
    END;
    IF l_role NOT IN ('teacher', 'manager', 'admin') THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Only teachers and administrators can manage learning content');
    END IF;
  END assert_staff;

  FUNCTION load_topic(p_topic_id VARCHAR2) RETURN t_topic IS
    r t_topic;
  BEGIN
    SELECT t.id, t.name, t.subject_id, t.level_id, l.level_no, l.required_mastery
      INTO r.id, r.name, r.subject_id, r.level_id, r.level_no, r.required
      FROM topics t
      JOIN learning_levels l ON l.id = t.level_id
     WHERE t.id = p_topic_id;
    RETURN r;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      pkg_util.fail(pkg_util.c_not_found, 'Topic not found');
      RETURN r;
  END load_topic;

  -- Level the student has reached in the subject; the first level is assigned on first contact
  FUNCTION ensure_level(p_user_id VARCHAR2, p_subject_id VARCHAR2) RETURN NUMBER IS
    l_no student_levels.current_level_no%TYPE;
  BEGIN
    SELECT current_level_no INTO l_no
      FROM student_levels
     WHERE user_id = p_user_id AND subject_id = p_subject_id;
    RETURN l_no;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      SELECT NVL(MIN(level_no), 1) INTO l_no FROM learning_levels WHERE subject_id = p_subject_id;
      BEGIN
        INSERT INTO student_levels (user_id, subject_id, current_level_no)
        VALUES (p_user_id, p_subject_id, l_no);
      EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
          NULL;
      END;
      RETURN l_no;
  END ensure_level;

  PROCEDURE assert_unlocked(p_user_id VARCHAR2, p_topic t_topic) IS
    l_current NUMBER;
  BEGIN
    l_current := ensure_level(p_user_id, p_topic.subject_id);
    IF p_topic.level_no > l_current THEN
      pkg_util.fail(pkg_util.c_forbidden,
        'This level is locked. Reach the required mastery in the previous level first.');
    END IF;
  END assert_unlocked;

  -- Recalculate and store the student's mastery of one topic after a new attempt
  PROCEDURE recalc_mastery(p_user_id VARCHAR2, p_topic_id VARCHAR2, p_required NUMBER,
                           p_mastery OUT NUMBER, p_status OUT VARCHAR2) IS
    l_attempts NUMBER;
    l_best     NUMBER;
  BEGIN
    p_mastery := fn_mastery_score(p_user_id, p_topic_id);
    SELECT COUNT(*), NVL(MAX(score), 0)
      INTO l_attempts, l_best
      FROM practice_attempts
     WHERE user_id = p_user_id AND topic_id = p_topic_id;
    p_status := topic_status(p_mastery, l_attempts, p_required);

    MERGE INTO topic_mastery tm
    USING (SELECT p_user_id AS user_id, p_topic_id AS topic_id FROM dual) s
       ON (tm.user_id = s.user_id AND tm.topic_id = s.topic_id)
     WHEN MATCHED THEN
       UPDATE SET tm.attempts = l_attempts, tm.best_score = l_best, tm.mastery_score = p_mastery,
                  tm.status = p_status, tm.updated_at = SYSTIMESTAMP
     WHEN NOT MATCHED THEN
       INSERT (user_id, topic_id, attempts, best_score, mastery_score, status)
       VALUES (s.user_id, s.topic_id, l_attempts, l_best, p_mastery, p_status);
  END recalc_mastery;

  ----------------------------------------------------------------------------------------
  -- Business-rule functions
  ----------------------------------------------------------------------------------------
  FUNCTION topic_status(p_mastery NUMBER, p_attempts NUMBER, p_required NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF NVL(p_attempts, 0) = 0 THEN
      RETURN 'not_started';
    ELSIF p_mastery >= p_required THEN
      RETURN 'mastered';
    ELSIF p_mastery < c_min_topic_score THEN
      RETURN 'needs_teaching';
    END IF;
    RETURN 'improving';
  END topic_status;

  FUNCTION level_mastery(p_user_id VARCHAR2, p_level_id VARCHAR2) RETURN NUMBER IS
    CURSOR c_topics IS
      SELECT NVL(m.mastery_score, 0) AS mastery
        FROM topics t
        LEFT JOIN topic_mastery m ON m.topic_id = t.id AND m.user_id = p_user_id
       WHERE t.level_id = p_level_id;
    l_n   PLS_INTEGER := 0;
    l_sum NUMBER := 0;
  BEGIN
    FOR r IN c_topics LOOP
      l_n   := l_n + 1;
      l_sum := l_sum + r.mastery;
    END LOOP;
    IF l_n = 0 THEN
      RETURN 0;
    END IF;
    RETURN ROUND(l_sum / l_n, 2);
  END level_mastery;

  FUNCTION is_ready_for_next_level(p_user_id VARCHAR2, p_subject_id VARCHAR2) RETURN NUMBER IS
    l_level_no  NUMBER;
    l_level_id  learning_levels.id%TYPE;
    l_required  learning_levels.required_mastery%TYPE;
    l_n         PLS_INTEGER := 0;
    l_sum       NUMBER := 0;
    l_blocked   BOOLEAN := FALSE;
    CURSOR c_topics(cp_level VARCHAR2) IS
      SELECT NVL(m.mastery_score, 0) AS mastery, NVL(m.attempts, 0) AS attempts
        FROM topics t
        LEFT JOIN topic_mastery m ON m.topic_id = t.id AND m.user_id = p_user_id
       WHERE t.level_id = cp_level
         AND EXISTS (SELECT 1 FROM topic_questions q WHERE q.topic_id = t.id);
  BEGIN
    l_level_no := ensure_level(p_user_id, p_subject_id);
    BEGIN
      SELECT id, required_mastery INTO l_level_id, l_required
        FROM learning_levels
       WHERE subject_id = p_subject_id AND level_no = l_level_no;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 0;
    END;

    FOR r IN c_topics(l_level_id) LOOP
      l_n   := l_n + 1;
      l_sum := l_sum + r.mastery;
      IF r.attempts = 0 OR r.mastery < c_min_topic_score THEN
        l_blocked := TRUE;
      END IF;
    END LOOP;

    IF l_n = 0 OR l_blocked OR (l_sum / l_n) < l_required THEN
      RETURN 0;
    END IF;
    RETURN 1;
  END is_ready_for_next_level;

  ----------------------------------------------------------------------------------------
  -- Student procedures
  ----------------------------------------------------------------------------------------
  PROCEDURE list_subjects(p_user_id VARCHAR2, p_result OUT CLOB) IS
    CURSOR c_sub IS
      SELECT s.id, s.code, s.name, s.description,
             (SELECT COUNT(*) FROM learning_levels l WHERE l.subject_id = s.id) AS total_levels
        FROM subjects s
       WHERE s.is_active = 1
       ORDER BY s.name;
    l_arr   JSON_ARRAY_T := JSON_ARRAY_T();
    o       JSON_OBJECT_T;
    l_cur   NUMBER;
    l_ready NUMBER;
    l_avg   NUMBER;
  BEGIN
    FOR r IN c_sub LOOP
      l_cur   := ensure_level(p_user_id, r.id);
      l_ready := is_ready_for_next_level(p_user_id, r.id);
      SELECT NVL(ROUND(AVG(NVL(m.mastery_score, 0)), 2), 0)
        INTO l_avg
        FROM topics t
        LEFT JOIN topic_mastery m ON m.topic_id = t.id AND m.user_id = p_user_id
       WHERE t.subject_id = r.id;

      o := JSON_OBJECT_T();
      pkg_util.put_str(o, '_id', r.id);
      pkg_util.put_str(o, 'code', r.code);
      pkg_util.put_str(o, 'name', r.name);
      pkg_util.put_str(o, 'description', r.description);
      pkg_util.put_num(o, 'totalLevels', r.total_levels);
      pkg_util.put_num(o, 'currentLevel', l_cur);
      pkg_util.put_num(o, 'overallMastery', l_avg);
      pkg_util.put_bool(o, 'readyForNextLevel', l_ready);
      l_arr.append(o);
    END LOOP;
    p_result := l_arr.to_clob();
  END list_subjects;

  ----------------------------------------------------------------------------------------
  PROCEDURE get_subject(p_user_id VARCHAR2, p_subject_id VARCHAR2, p_result OUT CLOB) IS
    CURSOR c_lvl IS
      SELECT id, level_no, name, required_mastery
        FROM learning_levels
       WHERE subject_id = p_subject_id
       ORDER BY level_no;
    CURSOR c_top(cp_level VARCHAR2) IS
      SELECT t.id, t.name,
             NVL(m.attempts, 0)       AS attempts,
             NVL(m.mastery_score, 0)  AS mastery,
             NVL(m.status, 'not_started') AS status,
             (SELECT COUNT(*) FROM lessons ls WHERE ls.topic_id = t.id) AS lesson_count,
             (SELECT COUNT(*) FROM lesson_progress lp
                JOIN lessons ls2 ON ls2.id = lp.lesson_id
               WHERE ls2.topic_id = t.id AND lp.user_id = p_user_id) AS lessons_done,
             (SELECT COUNT(*) FROM topic_questions q WHERE q.topic_id = t.id) AS question_count,
             (SELECT MIN(ls3.id) KEEP (DENSE_RANK FIRST ORDER BY ls3.sort_order, ls3.created_at)
                FROM lessons ls3 WHERE ls3.topic_id = t.id) AS first_lesson_id
        FROM topics t
        LEFT JOIN topic_mastery m ON m.topic_id = t.id AND m.user_id = p_user_id
       WHERE t.level_id = cp_level
       ORDER BY t.sort_order, t.name;

    l_code    subjects.code%TYPE;
    l_name    subjects.name%TYPE;
    l_desc    subjects.description%TYPE;
    l_current NUMBER;
    l_ready   NUMBER;
    l_obj     JSON_OBJECT_T := JSON_OBJECT_T();
    l_levels  JSON_ARRAY_T  := JSON_ARRAY_T();
    l_topics  JSON_ARRAY_T;
    lv        JSON_OBJECT_T;
    tp        JSON_OBJECT_T;
    l_unlocked NUMBER;
  BEGIN
    BEGIN
      SELECT code, name, description INTO l_code, l_name, l_desc
        FROM subjects WHERE id = p_subject_id AND is_active = 1;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Subject not found');
    END;

    l_current := ensure_level(p_user_id, p_subject_id);
    l_ready   := is_ready_for_next_level(p_user_id, p_subject_id);

    FOR r IN c_lvl LOOP
      l_topics := JSON_ARRAY_T();
      FOR t IN c_top(r.id) LOOP
        tp := JSON_OBJECT_T();
        pkg_util.put_str(tp, '_id', t.id);
        pkg_util.put_str(tp, 'name', t.name);
        pkg_util.put_num(tp, 'attempts', t.attempts);
        pkg_util.put_num(tp, 'masteryScore', t.mastery);
        pkg_util.put_str(tp, 'status', t.status);
        pkg_util.put_num(tp, 'lessonCount', t.lesson_count);
        pkg_util.put_num(tp, 'lessonsCompleted', t.lessons_done);
        pkg_util.put_num(tp, 'questionCount', t.question_count);
        pkg_util.put_str(tp, 'firstLessonId', t.first_lesson_id);
        l_topics.append(tp);
      END LOOP;

      IF r.level_no <= l_current THEN
        l_unlocked := 1;
      ELSE
        l_unlocked := 0;
      END IF;

      lv := JSON_OBJECT_T();
      pkg_util.put_str(lv, '_id', r.id);
      pkg_util.put_num(lv, 'levelNo', r.level_no);
      pkg_util.put_str(lv, 'name', r.name);
      pkg_util.put_num(lv, 'requiredMastery', r.required_mastery);
      pkg_util.put_num(lv, 'mastery', level_mastery(p_user_id, r.id));
      pkg_util.put_bool(lv, 'unlocked', l_unlocked);
      lv.put('topics', l_topics);
      l_levels.append(lv);
    END LOOP;

    pkg_util.put_str(l_obj, '_id', p_subject_id);
    pkg_util.put_str(l_obj, 'code', l_code);
    pkg_util.put_str(l_obj, 'name', l_name);
    pkg_util.put_str(l_obj, 'description', l_desc);
    pkg_util.put_num(l_obj, 'currentLevel', l_current);
    pkg_util.put_bool(l_obj, 'readyForNextLevel', l_ready);
    l_obj.put('levels', l_levels);
    p_result := l_obj.to_clob();
  END get_subject;

  ----------------------------------------------------------------------------------------
  PROCEDURE get_lesson(p_user_id VARCHAR2, p_lesson_id VARCHAR2, p_result OUT CLOB) IS
    l_topic_id lessons.topic_id%TYPE;
    l_title    lessons.title%TYPE;
    l_summary  lessons.summary%TYPE;
    l_content_c CLOB;
    l_example_c CLOB;
    l_content  VARCHAR2(32000);
    l_example  VARCHAR2(32000);
    l_topic    t_topic;
    l_done     NUMBER;
    l_obj      JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    BEGIN
      SELECT topic_id, title, summary, content, example_text
        INTO l_topic_id, l_title, l_summary, l_content_c, l_example_c
        FROM lessons
       WHERE id = p_lesson_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Lesson not found');
    END;

    l_topic := load_topic(l_topic_id);
    assert_unlocked(p_user_id, l_topic);

    -- convert in PL/SQL (SQL would cap the text at 4000 bytes)
    IF l_content_c IS NOT NULL THEN
      l_content := DBMS_LOB.SUBSTR(l_content_c, 32000, 1);
    END IF;
    IF l_example_c IS NOT NULL THEN
      l_example := DBMS_LOB.SUBSTR(l_example_c, 32000, 1);
    END IF;

    SELECT COUNT(*) INTO l_done
      FROM lesson_progress WHERE user_id = p_user_id AND lesson_id = p_lesson_id;

    pkg_util.put_str(l_obj, '_id', p_lesson_id);
    pkg_util.put_str(l_obj, 'title', l_title);
    pkg_util.put_str(l_obj, 'summary', l_summary);
    pkg_util.put_str(l_obj, 'content', l_content);
    pkg_util.put_str(l_obj, 'example', l_example);
    pkg_util.put_str(l_obj, 'topicId', l_topic.id);
    pkg_util.put_str(l_obj, 'topicName', l_topic.name);
    pkg_util.put_str(l_obj, 'subjectId', l_topic.subject_id);
    pkg_util.put_num(l_obj, 'levelNo', l_topic.level_no);
    pkg_util.put_bool(l_obj, 'completed', CASE WHEN l_done > 0 THEN 1 ELSE 0 END);
    p_result := l_obj.to_clob();
  END get_lesson;

  ----------------------------------------------------------------------------------------
  PROCEDURE complete_lesson(p_user_id VARCHAR2, p_lesson_id VARCHAR2, p_result OUT CLOB) IS
    l_topic_id lessons.topic_id%TYPE;
    l_topic    t_topic;
    l_obj      JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    BEGIN
      SELECT topic_id INTO l_topic_id FROM lessons WHERE id = p_lesson_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Lesson not found');
    END;

    l_topic := load_topic(l_topic_id);
    assert_unlocked(p_user_id, l_topic);

    BEGIN
      INSERT INTO lesson_progress (user_id, lesson_id) VALUES (p_user_id, p_lesson_id);
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        NULL; -- already completed
    END;

    pkg_util.put_bool(l_obj, 'completed', 1);
    pkg_util.put_str(l_obj, 'topicId', l_topic_id);
    p_result := l_obj.to_clob();
  END complete_lesson;

  ----------------------------------------------------------------------------------------
  PROCEDURE get_practice(p_user_id VARCHAR2, p_topic_id VARCHAR2, p_count NUMBER, p_result OUT CLOB) IS
    l_topic t_topic;
    l_n     NUMBER;
    CURSOR c_q(cp_topic VARCHAR2, cp_n NUMBER) IS
      SELECT id, question, choices, hint, difficulty
        FROM topic_questions
       WHERE topic_id = cp_topic
       ORDER BY DBMS_RANDOM.VALUE
       FETCH FIRST cp_n ROWS ONLY;
    l_arr JSON_ARRAY_T := JSON_ARRAY_T();
    l_obj JSON_OBJECT_T := JSON_OBJECT_T();
    q     JSON_OBJECT_T;
    tp    JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    l_topic := load_topic(p_topic_id);
    assert_unlocked(p_user_id, l_topic);
    l_n := pkg_util.clamp(p_count, 1, 20, c_default_questions);

    FOR r IN c_q(p_topic_id, l_n) LOOP
      q := JSON_OBJECT_T();
      pkg_util.put_str(q, '_id', r.id);
      pkg_util.put_str(q, 'question', r.question);
      pkg_util.put_json(q, 'choices', r.choices, '[]');
      pkg_util.put_str(q, 'hint', r.hint);
      pkg_util.put_str(q, 'difficulty', r.difficulty);
      l_arr.append(q);
    END LOOP;

    IF l_arr.get_size = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'No practice questions are available for this topic yet');
    END IF;

    pkg_util.put_str(tp, '_id', l_topic.id);
    pkg_util.put_str(tp, 'name', l_topic.name);
    l_obj.put('topic', tp);
    l_obj.put('questions', l_arr);
    p_result := l_obj.to_clob();
  END get_practice;

  ----------------------------------------------------------------------------------------
  PROCEDURE submit_practice(p_user_id VARCHAR2, p_topic_id VARCHAR2, p_answers CLOB, p_result OUT CLOB) IS
    -- One row per distinct question the student answered (duplicates collapse to a single answer)
    CURSOR c_ans(cp_topic VARCHAR2, cp_answers CLOB) IS
      SELECT q.id AS qid, q.correct_index, q.explanation, a.answer
        FROM (SELECT jt.qid, MAX(jt.answer) AS answer
                FROM JSON_TABLE(cp_answers, '$[*]'
                       COLUMNS (qid    VARCHAR2(32) PATH '$.id',
                                answer NUMBER       PATH '$.answer')) jt
               GROUP BY jt.qid) a
        JOIN topic_questions q ON q.id = a.qid AND q.topic_id = cp_topic
       ORDER BY q.id;

    l_topic      t_topic;
    l_check      JSON_ARRAY_T;
    l_det        JSON_ARRAY_T := JSON_ARRAY_T();
    d            JSON_OBJECT_T;
    l_total      PLS_INTEGER := 0;
    l_correct    PLS_INTEGER := 0;
    l_ok         NUMBER;
    l_score      NUMBER;
    l_mastery    NUMBER;
    l_status     VARCHAR2(15);
    l_ready      NUMBER;
    l_attempt_id practice_attempts.id%TYPE;
    l_det_clob   CLOB;
    l_message    VARCHAR2(200);
    l_obj        JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    l_topic := load_topic(p_topic_id);
    assert_unlocked(p_user_id, l_topic);

    BEGIN
      l_check := JSON_ARRAY_T.parse(p_answers);
    EXCEPTION
      WHEN OTHERS THEN
        pkg_util.fail(pkg_util.c_validation, 'Answers must be a JSON array');
    END;

    FOR r IN c_ans(p_topic_id, p_answers) LOOP
      l_total := l_total + 1;
      IF r.answer IS NOT NULL AND r.answer = r.correct_index THEN
        l_correct := l_correct + 1;
        l_ok := 1;
      ELSE
        l_ok := 0;
      END IF;

      d := JSON_OBJECT_T();
      pkg_util.put_str(d, 'questionId', r.qid);
      pkg_util.put_num(d, 'chosen', r.answer);
      pkg_util.put_num(d, 'correctIndex', r.correct_index);
      pkg_util.put_bool(d, 'correct', l_ok);
      pkg_util.put_str(d, 'explanation', r.explanation);
      l_det.append(d);
    END LOOP;

    IF l_total = 0 THEN
      pkg_util.fail(pkg_util.c_validation, 'No valid answers were submitted');
    END IF;

    l_score    := ROUND(l_correct / l_total * 100, 2);
    l_det_clob := l_det.to_clob();

    INSERT INTO practice_attempts (user_id, topic_id, total_questions, correct_answers, score, details)
    VALUES (p_user_id, p_topic_id, l_total, l_correct, l_score, l_det_clob)
    RETURNING id INTO l_attempt_id;

    recalc_mastery(p_user_id, p_topic_id, l_topic.required, l_mastery, l_status);
    l_ready := is_ready_for_next_level(p_user_id, l_topic.subject_id);

    IF l_status = 'mastered' THEN
      l_message := 'Well done! You have mastered this topic.';
    ELSIF l_status = 'needs_teaching' THEN
      l_message := 'This topic needs more teaching. Read the lesson again, then practise once more.';
    ELSE
      l_message := 'You are improving. Keep practising to reach the required mastery.';
    END IF;

    pkg_util.put_str(l_obj, 'attemptId', l_attempt_id);
    pkg_util.put_num(l_obj, 'score', l_score);
    pkg_util.put_num(l_obj, 'correct', l_correct);
    pkg_util.put_num(l_obj, 'total', l_total);
    pkg_util.put_num(l_obj, 'masteryScore', l_mastery);
    pkg_util.put_num(l_obj, 'requiredMastery', l_topic.required);
    pkg_util.put_str(l_obj, 'status', l_status);
    pkg_util.put_bool(l_obj, 'readyForNextLevel', l_ready);
    pkg_util.put_str(l_obj, 'message', l_message);
    l_obj.put('review', l_det);
    p_result := l_obj.to_clob();
  END submit_practice;

  ----------------------------------------------------------------------------------------
  PROCEDURE weak_topics(p_user_id VARCHAR2, p_subject_id VARCHAR2, p_result OUT CLOB) IS
    CURSOR c_weak(cp_user VARCHAR2, cp_subject VARCHAR2) IS
      SELECT t.id AS topic_id, t.name AS topic_name, s.name AS subject_name, l.level_no,
             l.required_mastery, m.attempts, m.mastery_score, m.status,
             (SELECT MIN(ls.id) KEEP (DENSE_RANK FIRST ORDER BY ls.sort_order, ls.created_at)
                FROM lessons ls WHERE ls.topic_id = t.id) AS first_lesson_id
        FROM topic_mastery m
        JOIN topics t ON t.id = m.topic_id
        JOIN learning_levels l ON l.id = t.level_id
        JOIN subjects s ON s.id = t.subject_id
       WHERE m.user_id = cp_user
         AND m.status IN ('needs_teaching', 'improving')
         AND (cp_subject IS NULL OR t.subject_id = cp_subject)
       ORDER BY m.mastery_score, t.name;
    l_arr   JSON_ARRAY_T := JSON_ARRAY_T();
    l_obj   JSON_OBJECT_T := JSON_OBJECT_T();
    o       JSON_OBJECT_T;
    l_action VARCHAR2(200);
  BEGIN
    FOR r IN c_weak(p_user_id, p_subject_id) LOOP
      IF r.status = 'needs_teaching' THEN
        l_action := 'Re-read the lesson, then practise again.';
      ELSE
        l_action := 'Practise a few more times to reach ' || r.required_mastery || '%.';
      END IF;

      o := JSON_OBJECT_T();
      pkg_util.put_str(o, 'topicId', r.topic_id);
      pkg_util.put_str(o, 'topic', r.topic_name);
      pkg_util.put_str(o, 'subject', r.subject_name);
      pkg_util.put_num(o, 'levelNo', r.level_no);
      pkg_util.put_num(o, 'attempts', r.attempts);
      pkg_util.put_num(o, 'masteryScore', r.mastery_score);
      pkg_util.put_num(o, 'requiredMastery', r.required_mastery);
      pkg_util.put_str(o, 'status', r.status);
      pkg_util.put_str(o, 'firstLessonId', r.first_lesson_id);
      pkg_util.put_str(o, 'action', l_action);
      l_arr.append(o);
    END LOOP;

    l_obj.put('count', l_arr.get_size);
    l_obj.put('topics', l_arr);
    p_result := l_obj.to_clob();
  END weak_topics;

  ----------------------------------------------------------------------------------------
  PROCEDURE advance_level(p_user_id VARCHAR2, p_subject_id VARCHAR2, p_result OUT CLOB) IS
    l_current  NUMBER;
    l_next     NUMBER;
    l_required learning_levels.required_mastery%TYPE;
    l_obj      JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    l_current := ensure_level(p_user_id, p_subject_id);

    SELECT MIN(level_no) INTO l_next
      FROM learning_levels
     WHERE subject_id = p_subject_id AND level_no > l_current;
    IF l_next IS NULL THEN
      pkg_util.fail(pkg_util.c_conflict, 'You are already at the highest level of this subject');
    END IF;

    IF is_ready_for_next_level(p_user_id, p_subject_id) = 0 THEN
      SELECT required_mastery INTO l_required
        FROM learning_levels
       WHERE subject_id = p_subject_id AND level_no = l_current;
      pkg_util.fail(pkg_util.c_conflict,
        'Not ready yet. Practise every topic of this level, reach an average mastery of '
        || l_required || '% and keep every topic above ' || c_min_topic_score || '%.');
    END IF;

    UPDATE student_levels
       SET current_level_no = l_next
     WHERE user_id = p_user_id AND subject_id = p_subject_id;

    pkg_util.put_num(l_obj, 'previousLevel', l_current);
    pkg_util.put_num(l_obj, 'currentLevel', l_next);
    p_result := l_obj.to_clob();
  END advance_level;

  ----------------------------------------------------------------------------------------
  PROCEDURE get_overview(p_user_id VARCHAR2, p_result OUT CLOB) IS
    l_mastered NUMBER;
    l_needs    NUMBER;
    l_improv   NUMBER;
    l_attempts NUMBER;
    l_avg      NUMBER;
    l_lessons  NUMBER;
    l_obj      JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    SELECT NVL(SUM(CASE WHEN status = 'mastered' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN status = 'needs_teaching' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN status = 'improving' THEN 1 ELSE 0 END), 0)
      INTO l_mastered, l_needs, l_improv
      FROM topic_mastery WHERE user_id = p_user_id;

    SELECT COUNT(*), NVL(ROUND(AVG(score), 2), 0)
      INTO l_attempts, l_avg
      FROM practice_attempts WHERE user_id = p_user_id;

    SELECT COUNT(*) INTO l_lessons FROM lesson_progress WHERE user_id = p_user_id;

    pkg_util.put_num(l_obj, 'topicsMastered', l_mastered);
    pkg_util.put_num(l_obj, 'topicsNeedingTeaching', l_needs);
    pkg_util.put_num(l_obj, 'topicsImproving', l_improv);
    pkg_util.put_num(l_obj, 'practiceAttempts', l_attempts);
    pkg_util.put_num(l_obj, 'averageScore', l_avg);
    pkg_util.put_num(l_obj, 'lessonsCompleted', l_lessons);
    p_result := l_obj.to_clob();
  END get_overview;

  ----------------------------------------------------------------------------------------
  -- Content management
  ----------------------------------------------------------------------------------------
  PROCEDURE create_subject(p_user_id VARCHAR2, p_code VARCHAR2, p_name VARCHAR2, p_description VARCHAR2,
                           p_result OUT CLOB) IS
    l_id  subjects.id%TYPE;
    l_obj JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    assert_staff(p_user_id);
    IF p_code IS NULL OR p_name IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Subject code and name are required');
    END IF;
    BEGIN
      INSERT INTO subjects (code, name, description)
      VALUES (UPPER(TRIM(p_code)), TRIM(p_name), p_description)
      RETURNING id INTO l_id;
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        pkg_util.fail(pkg_util.c_conflict, 'A subject with this code already exists');
    END;
    pkg_util.put_str(l_obj, '_id', l_id);
    p_result := l_obj.to_clob();
  END create_subject;

  PROCEDURE create_level(p_user_id VARCHAR2, p_subject_id VARCHAR2, p_level_no NUMBER, p_name VARCHAR2,
                         p_required NUMBER, p_result OUT CLOB) IS
    l_exists NUMBER;
    l_id     learning_levels.id%TYPE;
    l_obj    JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    assert_staff(p_user_id);
    SELECT COUNT(*) INTO l_exists FROM subjects WHERE id = p_subject_id;
    IF l_exists = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'Subject not found');
    END IF;
    IF p_level_no IS NULL OR p_level_no < 1 OR p_name IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Level number (1 or more) and name are required');
    END IF;
    BEGIN
      INSERT INTO learning_levels (subject_id, level_no, name, required_mastery)
      VALUES (p_subject_id, p_level_no, TRIM(p_name), pkg_util.clamp(p_required, 1, 100, 70))
      RETURNING id INTO l_id;
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        pkg_util.fail(pkg_util.c_conflict, 'This subject already has that level number');
    END;
    pkg_util.put_str(l_obj, '_id', l_id);
    p_result := l_obj.to_clob();
  END create_level;

  PROCEDURE create_topic(p_user_id VARCHAR2, p_level_id VARCHAR2, p_name VARCHAR2, p_sort_order NUMBER,
                         p_result OUT CLOB) IS
    l_subject learning_levels.subject_id%TYPE;
    l_id      topics.id%TYPE;
    l_obj     JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    assert_staff(p_user_id);
    IF p_name IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Topic name is required');
    END IF;
    BEGIN
      SELECT subject_id INTO l_subject FROM learning_levels WHERE id = p_level_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Level not found');
    END;
    BEGIN
      INSERT INTO topics (subject_id, level_id, name, sort_order)
      VALUES (l_subject, p_level_id, TRIM(p_name), NVL(p_sort_order, 0))
      RETURNING id INTO l_id;
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        pkg_util.fail(pkg_util.c_conflict, 'This level already has a topic with that name');
    END;
    pkg_util.put_str(l_obj, '_id', l_id);
    p_result := l_obj.to_clob();
  END create_topic;

  PROCEDURE create_lesson(p_user_id VARCHAR2, p_topic_id VARCHAR2, p_title VARCHAR2, p_summary VARCHAR2,
                          p_content CLOB, p_example CLOB, p_result OUT CLOB) IS
    l_topic t_topic;
    l_id    lessons.id%TYPE;
    l_obj   JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    assert_staff(p_user_id);
    IF p_title IS NULL OR p_content IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Lesson title and content are required');
    END IF;
    l_topic := load_topic(p_topic_id);
    INSERT INTO lessons (topic_id, title, summary, content, example_text, created_by)
    VALUES (l_topic.id, TRIM(p_title), p_summary, p_content, p_example, p_user_id)
    RETURNING id INTO l_id;
    pkg_util.put_str(l_obj, '_id', l_id);
    p_result := l_obj.to_clob();
  END create_lesson;

  PROCEDURE create_question(p_user_id VARCHAR2, p_topic_id VARCHAR2, p_question VARCHAR2, p_choices CLOB,
                            p_correct_index NUMBER, p_hint VARCHAR2, p_explanation VARCHAR2,
                            p_difficulty VARCHAR2, p_result OUT CLOB) IS
    l_topic t_topic;
    l_id    topic_questions.id%TYPE;
    l_obj   JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    assert_staff(p_user_id);
    IF p_question IS NULL OR p_choices IS NULL OR p_correct_index IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Question, choices and the correct choice are required');
    END IF;
    l_topic := load_topic(p_topic_id);
    -- the trigger trg_topic_questions_validate checks the choices array and the correct index
    INSERT INTO topic_questions (topic_id, question, choices, correct_index, hint, explanation, difficulty, created_by)
    VALUES (l_topic.id, p_question, p_choices, p_correct_index, p_hint, p_explanation,
            NVL(p_difficulty, 'medium'), p_user_id)
    RETURNING id INTO l_id;
    pkg_util.put_str(l_obj, '_id', l_id);
    p_result := l_obj.to_clob();
  END create_question;

END pkg_learning;
/
