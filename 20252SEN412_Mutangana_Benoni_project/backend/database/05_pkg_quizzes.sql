-- Quizzes: listing, creation, access-controlled fetch and server-side scoring.
-- Scoring (all question types) happens inside submit_attempt, in PL/SQL.

CREATE OR REPLACE PACKAGE pkg_quizzes AS
  PROCEDURE list_quizzes(p_user_id VARCHAR2, p_result OUT CLOB);

  -- p_questions is an optional JSON array of
  --   { type, question, explanation, points, difficulty, options, correctAnswers, keywords, pairs, blanks, tags }
  PROCEDURE create_quiz(
    p_user_id     VARCHAR2,
    p_title       VARCHAR2,
    p_subject     VARCHAR2,
    p_level       VARCHAR2,
    p_description VARCHAR2,
    p_questions   CLOB,
    p_result      OUT CLOB);

  -- Answer keys (isCorrect, explanations) are only included when p_include_review = 1 AND the caller is
  -- the quiz creator, an admin/manager, or has already attempted the quiz.
  PROCEDURE get_quiz(
    p_id             VARCHAR2,
    p_user_id        VARCHAR2,
    p_user_role      VARCHAR2,
    p_include_review NUMBER,
    p_result         OUT CLOB);

  -- p_answers is a JSON array of { "k": <question id or 0-based index>, "a": <answer text>, "j": 1|0 }
  -- where j = 1 means "a" holds JSON text (matching / fill-in-the-blank answers).
  PROCEDURE submit_attempt(
    p_quiz_id    VARCHAR2,
    p_user_id    VARCHAR2,
    p_user_role  VARCHAR2,
    p_answers    CLOB,
    p_time_spent NUMBER,
    p_result     OUT CLOB);
END pkg_quizzes;
/

CREATE OR REPLACE PACKAGE BODY pkg_quizzes AS

  ----------------------------------------------------------------------------------------
  -- Visibility: public, own, or shared with a study group the user belongs to
  ----------------------------------------------------------------------------------------
  FUNCTION can_view(p_quiz_id VARCHAR2, p_user_id VARCHAR2, p_user_role VARCHAR2) RETURN BOOLEAN IS
    l_count NUMBER;
  BEGIN
    IF p_user_role IN ('admin', 'manager') THEN
      RETURN TRUE;
    END IF;
    SELECT COUNT(*) INTO l_count
      FROM quizzes q
     WHERE q.id = p_quiz_id
       AND (q.is_public = 1
            OR q.created_by = p_user_id
            OR EXISTS (SELECT 1 FROM study_group_members m
                        WHERE m.group_id = q.study_group_id
                          AND m.user_id = p_user_id AND m.is_active = 1));
    RETURN l_count > 0;
  END can_view;

  PROCEDURE recalc_totals(p_quiz_id VARCHAR2) IS
  BEGIN
    UPDATE quizzes q
       SET total_questions = (SELECT COUNT(*) FROM quiz_questions WHERE quiz_id = q.id),
           total_points    = (SELECT NVL(SUM(points), 0) FROM quiz_questions WHERE quiz_id = q.id),
           updated_at      = SYSTIMESTAMP
     WHERE q.id = p_quiz_id;
  END recalc_totals;

  ----------------------------------------------------------------------------------------
  PROCEDURE list_quizzes(p_user_id VARCHAR2, p_result OUT CLOB) IS
    l_docs CLOB;
    l_out  JSON_OBJECT_T := JSON_OBJECT_T();
    l_cnt  NUMBER;
  BEGIN
    SELECT NVL(JSON_ARRAYAGG(
             JSON_OBJECT(
               '_id'            VALUE q.id,
               'title'          VALUE q.title,
               'subject'        VALUE q.subject,
               'level'          VALUE q.quiz_level,
               'totalQuestions' VALUE q.total_questions
               RETURNING CLOB) FORMAT JSON
             ORDER BY q.created_at DESC RETURNING CLOB), TO_CLOB('[]')),
           COUNT(*)
      INTO l_docs, l_cnt
      FROM quizzes q
     WHERE q.is_active = 1
       AND (q.is_public = 1
            OR q.created_by = p_user_id
            OR EXISTS (SELECT 1 FROM study_group_members m
                        WHERE m.group_id = q.study_group_id
                          AND m.user_id = p_user_id AND m.is_active = 1));

    l_out.put('docs', JSON_ELEMENT_T.parse(l_docs));
    l_out.put('totalDocs', l_cnt);
    p_result := l_out.to_clob();
  END list_quizzes;

  ----------------------------------------------------------------------------------------
  PROCEDURE create_quiz(
    p_user_id     VARCHAR2,
    p_title       VARCHAR2,
    p_subject     VARCHAR2,
    p_level       VARCHAR2,
    p_description VARCHAR2,
    p_questions   CLOB,
    p_result      OUT CLOB)
  IS
    l_id     VARCHAR2(32);
    l_arr    JSON_ARRAY_T;
    l_q      JSON_OBJECT_T;
    l_body   JSON_OBJECT_T;
    l_type   VARCHAR2(20);
    l_text   VARCHAR2(4000);
    l_out    JSON_OBJECT_T := JSON_OBJECT_T();
    l_total  NUMBER;
    l_body_text CLOB;
    l_expl   VARCHAR2(4000);
    l_points NUMBER;
    l_diff   VARCHAR2(10);
    l_body_keys CONSTANT SYS.ODCIVARCHAR2LIST :=
      SYS.ODCIVARCHAR2LIST('options', 'correctAnswers', 'keywords', 'pairs', 'blanks', 'attachments', 'tags');
  BEGIN
    IF p_title IS NULL OR TRIM(p_title) IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Quiz title is required');
    END IF;
    IF p_subject IS NULL OR TRIM(p_subject) IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Subject is required');
    END IF;

    INSERT INTO quizzes (title, description, subject, quiz_level, created_by, is_public)
    VALUES (TRIM(p_title), p_description, TRIM(p_subject), NVL(p_level, 'intermediate'), p_user_id, 0)
    RETURNING id INTO l_id;

    IF p_questions IS NOT NULL AND DBMS_LOB.GETLENGTH(p_questions) > 0 THEN
      l_arr := JSON_ARRAY_T(p_questions);
      FOR i IN 0 .. l_arr.get_size - 1 LOOP
        l_q    := TREAT(l_arr.get(i) AS JSON_OBJECT_T);
        l_type := l_q.get_string('type');
        l_text := l_q.get_string('question');
        IF l_type IS NULL OR l_text IS NULL THEN
          pkg_util.fail(pkg_util.c_validation, 'Question ' || (i + 1) || ' needs a type and a question text');
        END IF;

        l_body := JSON_OBJECT_T();
        FOR k IN 1 .. l_body_keys.COUNT LOOP
          IF l_q.has(l_body_keys(k)) THEN
            l_body.put(l_body_keys(k), l_q.get(l_body_keys(k)));
          END IF;
        END LOOP;
        l_body_text := l_body.to_clob();
        l_expl   := l_q.get_string('explanation');
        l_points := NVL(l_q.get_number('points'), 1);
        l_diff   := NVL(l_q.get_string('difficulty'), 'medium');

        INSERT INTO quiz_questions (quiz_id, sort_order, q_type, question, explanation, points, difficulty, body)
        VALUES (l_id, i, l_type, l_text, l_expl, l_points, l_diff, l_body_text);
      END LOOP;
      recalc_totals(l_id);
    END IF;

    SELECT total_questions INTO l_total FROM quizzes WHERE id = l_id;
    pkg_util.put_str(l_out, '_id', l_id);
    pkg_util.put_str(l_out, 'title', TRIM(p_title));
    pkg_util.put_str(l_out, 'subject', TRIM(p_subject));
    pkg_util.put_str(l_out, 'level', NVL(p_level, 'intermediate'));
    pkg_util.put_num(l_out, 'totalQuestions', l_total);
    p_result := l_out.to_clob();
  END create_quiz;

  ----------------------------------------------------------------------------------------
  PROCEDURE get_quiz(
    p_id             VARCHAR2,
    p_user_id        VARCHAR2,
    p_user_role      VARCHAR2,
    p_include_review NUMBER,
    p_result         OUT CLOB)
  IS
    q          quizzes%ROWTYPE;
    o          JSON_OBJECT_T := JSON_OBJECT_T();
    l_questions JSON_ARRAY_T := JSON_ARRAY_T();
    l_qo       JSON_OBJECT_T;
    l_body     JSON_OBJECT_T;
    l_opts_in  JSON_ARRAY_T;
    l_opts_out JSON_ARRAY_T;
    l_opt      JSON_OBJECT_T;
    l_opt_out  JSON_OBJECT_T;
    l_review   BOOLEAN := FALSE;
    l_attempts NUMBER;
  BEGIN
    BEGIN
      SELECT * INTO q FROM quizzes WHERE id = p_id AND is_active = 1;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Quiz not found');
    END;
    IF NOT can_view(p_id, p_user_id, p_user_role) THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Not authorized to view this quiz');
    END IF;

    IF p_include_review = 1 THEN
      SELECT COUNT(*) INTO l_attempts FROM assessment_results WHERE user_id = p_user_id AND quiz_id = p_id;
      l_review := q.created_by = p_user_id OR p_user_role IN ('admin', 'manager') OR l_attempts > 0;
    END IF;

    pkg_util.put_str(o, '_id', q.id);
    pkg_util.put_str(o, 'title', q.title);
    pkg_util.put_str(o, 'subject', q.subject);
    pkg_util.put_str(o, 'level', q.quiz_level);
    pkg_util.put_json(o, 'settings', q.settings, '{}');
    pkg_util.put_num(o, 'totalQuestions', q.total_questions);

    FOR qq IN (SELECT id, q_type, question, explanation, points, body
                 FROM quiz_questions WHERE quiz_id = p_id ORDER BY sort_order) LOOP
      l_qo := JSON_OBJECT_T();
      pkg_util.put_str(l_qo, '_id', qq.id);
      pkg_util.put_str(l_qo, 'type', qq.q_type);
      pkg_util.put_str(l_qo, 'question', qq.question);
      pkg_util.put_num(l_qo, 'points', qq.points);
      IF l_review AND qq.explanation IS NOT NULL THEN
        pkg_util.put_str(l_qo, 'explanation', qq.explanation);
      END IF;

      l_body := JSON_OBJECT_T(qq.body);
      IF l_body.has('options') THEN
        l_opts_in  := l_body.get_array('options');
        l_opts_out := JSON_ARRAY_T();
        FOR j IN 0 .. l_opts_in.get_size - 1 LOOP
          l_opt     := TREAT(l_opts_in.get(j) AS JSON_OBJECT_T);
          l_opt_out := JSON_OBJECT_T();
          pkg_util.put_str(l_opt_out, 'text', l_opt.get_string('text'));
          IF l_review THEN
            IF l_opt.get_boolean('isCorrect') THEN
              l_opt_out.put('isCorrect', TRUE);
            ELSE
              l_opt_out.put('isCorrect', FALSE);
            END IF;
          END IF;
          l_opts_out.append(l_opt_out);
        END LOOP;
        l_qo.put('options', l_opts_out);
      END IF;
      l_questions.append(l_qo);
    END LOOP;

    o.put('questions', l_questions);
    p_result := o.to_clob();
  END get_quiz;

  ----------------------------------------------------------------------------------------
  -- Scoring helpers
  ----------------------------------------------------------------------------------------
  FUNCTION norm(p_text VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN LOWER(TRIM(p_text));
  END norm;

  -- multiple_choice / true_false: the answer must equal the text of the correct option
  FUNCTION score_choice(p_body JSON_OBJECT_T, p_answer VARCHAR2) RETURN BOOLEAN IS
    l_opts JSON_ARRAY_T;
    l_opt  JSON_OBJECT_T;
  BEGIN
    IF p_answer IS NULL OR NOT p_body.has('options') THEN
      RETURN FALSE;
    END IF;
    l_opts := p_body.get_array('options');
    FOR i IN 0 .. l_opts.get_size - 1 LOOP
      l_opt := TREAT(l_opts.get(i) AS JSON_OBJECT_T);
      IF l_opt.get_boolean('isCorrect') THEN
        RETURN p_answer = l_opt.get_string('text');
      END IF;
    END LOOP;
    RETURN FALSE;
  END score_choice;

  -- short_answer: case-insensitive, trimmed match against any accepted answer
  FUNCTION score_short(p_body JSON_OBJECT_T, p_answer VARCHAR2) RETURN BOOLEAN IS
    l_list JSON_ARRAY_T;
  BEGIN
    IF p_answer IS NULL OR NOT p_body.has('correctAnswers') THEN
      RETURN FALSE;
    END IF;
    l_list := p_body.get_array('correctAnswers');
    FOR i IN 0 .. l_list.get_size - 1 LOOP
      IF norm(l_list.get_string(i)) = norm(p_answer) THEN
        RETURN TRUE;
      END IF;
    END LOOP;
    RETURN FALSE;
  END score_short;

  -- fill_blank: answer is {"<position>": "text", ...}; every blank must match one accepted answer
  FUNCTION score_blanks(p_body JSON_OBJECT_T, p_answer VARCHAR2) RETURN BOOLEAN IS
    l_blanks  JSON_ARRAY_T;
    l_blank   JSON_OBJECT_T;
    l_accept  JSON_ARRAY_T;
    l_ans     JSON_OBJECT_T;
    l_given   VARCHAR2(4000);
    l_match   BOOLEAN;
    l_case    BOOLEAN;
  BEGIN
    IF p_answer IS NULL OR NOT p_body.has('blanks') THEN
      RETURN FALSE;
    END IF;
    l_blanks := p_body.get_array('blanks');
    IF l_blanks.get_size = 0 THEN
      RETURN FALSE;
    END IF;
    l_ans := JSON_OBJECT_T(p_answer);
    FOR i IN 0 .. l_blanks.get_size - 1 LOOP
      l_blank  := TREAT(l_blanks.get(i) AS JSON_OBJECT_T);
      l_given  := l_ans.get_string(TO_CHAR(l_blank.get_number('position')));
      IF l_given IS NULL THEN
        RETURN FALSE;
      END IF;
      l_case   := l_blank.get_boolean('caseSensitive');
      IF l_case IS NULL THEN
        l_case := FALSE;
      END IF;
      l_accept := l_blank.get_array('correctAnswers');
      l_match  := FALSE;
      FOR j IN 0 .. l_accept.get_size - 1 LOOP
        IF (l_case AND l_accept.get_string(j) = l_given)
           OR (NOT l_case AND norm(l_accept.get_string(j)) = LOWER(l_given)) THEN
          l_match := TRUE;
          EXIT;
        END IF;
      END LOOP;
      IF NOT l_match THEN
        RETURN FALSE;
      END IF;
    END LOOP;
    RETURN TRUE;
  END score_blanks;

  -- matching: answer is {"<left>": "<right>", ...}; every pair must be matched correctly
  FUNCTION score_matching(p_body JSON_OBJECT_T, p_answer VARCHAR2) RETURN BOOLEAN IS
    l_pairs JSON_ARRAY_T;
    l_pair  JSON_OBJECT_T;
    l_ans   JSON_OBJECT_T;
  BEGIN
    IF p_answer IS NULL OR NOT p_body.has('pairs') THEN
      RETURN FALSE;
    END IF;
    l_pairs := p_body.get_array('pairs');
    IF l_pairs.get_size = 0 THEN
      RETURN FALSE;
    END IF;
    l_ans := JSON_OBJECT_T(p_answer);
    FOR i IN 0 .. l_pairs.get_size - 1 LOOP
      l_pair := TREAT(l_pairs.get(i) AS JSON_OBJECT_T);
      IF NVL(l_ans.get_string(l_pair.get_string('left')), CHR(0)) <> l_pair.get_string('right') THEN
        RETURN FALSE;
      END IF;
    END LOOP;
    RETURN TRUE;
  END score_matching;

  ----------------------------------------------------------------------------------------
  PROCEDURE submit_attempt(
    p_quiz_id    VARCHAR2,
    p_user_id    VARCHAR2,
    p_user_role  VARCHAR2,
    p_answers    CLOB,
    p_time_spent NUMBER,
    p_result     OUT CLOB)
  IS
    TYPE t_text_map IS TABLE OF VARCHAR2(32767) INDEX BY VARCHAR2(64);
    TYPE t_flag_map IS TABLE OF NUMBER INDEX BY VARCHAR2(64);

    q            quizzes%ROWTYPE;
    l_vals       t_text_map;
    l_json_flag  t_flag_map;
    l_list       JSON_ARRAY_T;
    l_item       JSON_OBJECT_T;
    l_key        VARCHAR2(64);
    l_ans        VARCHAR2(32767);
    l_ans_found  BOOLEAN;
    l_body       JSON_OBJECT_T;
    l_correct    BOOLEAN;
    l_earned     NUMBER;
    l_total_score NUMBER := 0;
    l_correct_cnt NUMBER := 0;
    l_q_count    NUMBER := 0;
    l_max_points NUMBER := 0;
    l_pass_mark  NUMBER;
    l_settings   JSON_OBJECT_T;
    l_percentage NUMBER;
    l_passed     BOOLEAN;
    l_passed_n   NUMBER;
    l_correct_n  NUMBER;
    l_results    JSON_ARRAY_T := JSON_ARRAY_T();
    l_row        JSON_OBJECT_T;
    l_out        JSON_OBJECT_T := JSON_OBJECT_T();
    l_seconds    NUMBER := NVL(p_time_spent, 0);
  BEGIN
    BEGIN
      SELECT * INTO q FROM quizzes WHERE id = p_quiz_id AND is_active = 1 FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Quiz not found');
    END;
    IF NOT can_view(p_quiz_id, p_user_id, p_user_role) THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Not authorized to attempt this quiz');
    END IF;

    -- Index the submitted answers by key
    IF p_answers IS NOT NULL AND DBMS_LOB.GETLENGTH(p_answers) > 0 THEN
      l_list := JSON_ARRAY_T(p_answers);
      FOR i IN 0 .. l_list.get_size - 1 LOOP
        l_item := TREAT(l_list.get(i) AS JSON_OBJECT_T);
        l_key  := l_item.get_string('k');
        IF l_key IS NOT NULL THEN
          l_vals(l_key)      := l_item.get_string('a');
          l_json_flag(l_key) := NVL(l_item.get_number('j'), 0);
        END IF;
      END LOOP;
    END IF;

    l_settings  := JSON_OBJECT_T(q.settings);
    l_pass_mark := NVL(l_settings.get_number('passingScore'), 70);

    FOR qq IN (SELECT id, sort_order, q_type, points, body
                 FROM quiz_questions WHERE quiz_id = p_quiz_id ORDER BY sort_order) LOOP
      l_q_count    := l_q_count + 1;
      l_max_points := l_max_points + qq.points;
      l_body       := JSON_OBJECT_T(qq.body);

      -- answers may be keyed by question id or by 0-based position
      l_key := qq.id;
      IF NOT l_vals.EXISTS(l_key) THEN
        l_key := TO_CHAR(qq.sort_order);
      END IF;
      l_ans_found := l_vals.EXISTS(l_key);
      IF l_ans_found THEN
        l_ans := l_vals(l_key);
      ELSE
        l_ans := NULL;
      END IF;

      BEGIN
        l_correct := CASE qq.q_type
                       WHEN 'multiple_choice' THEN score_choice(l_body, l_ans)
                       WHEN 'true_false'      THEN score_choice(l_body, l_ans)
                       WHEN 'short_answer'    THEN score_short(l_body, l_ans)
                       WHEN 'fill_blank'      THEN score_blanks(l_body, l_ans)
                       WHEN 'matching'        THEN score_matching(l_body, l_ans)
                       ELSE FALSE  -- essay questions need manual grading
                     END;
      EXCEPTION
        WHEN OTHERS THEN
          l_correct := FALSE;  -- malformed answer payload counts as incorrect
      END;

      IF l_correct THEN
        l_earned      := qq.points;
        l_correct_n   := 1;
        l_correct_cnt := l_correct_cnt + 1;
      ELSE
        l_earned    := 0;
        l_correct_n := 0;
      END IF;
      l_total_score := l_total_score + l_earned;

      l_row := JSON_OBJECT_T();
      pkg_util.put_str(l_row, 'questionId', qq.id);
      IF NOT l_ans_found THEN
        l_row.put_null('userAnswer');
      ELSIF l_json_flag(l_key) = 1 THEN
        BEGIN
          l_row.put('userAnswer', JSON_ELEMENT_T.parse(l_ans));
        EXCEPTION
          WHEN OTHERS THEN
            pkg_util.put_str(l_row, 'userAnswer', l_ans);
        END;
      ELSE
        pkg_util.put_str(l_row, 'userAnswer', l_ans);
      END IF;
      pkg_util.put_bool(l_row, 'isCorrect', l_correct_n);
      pkg_util.put_num (l_row, 'earnedPoints', l_earned);
      pkg_util.put_num (l_row, 'maxPoints', qq.points);
      l_results.append(l_row);

      MERGE INTO quiz_question_stats s
      USING (SELECT p_quiz_id AS quiz_id, qq.id AS question_id FROM dual) d
         ON (s.quiz_id = d.quiz_id AND s.question_id = d.question_id)
       WHEN MATCHED THEN UPDATE SET
            s.total_attempts   = s.total_attempts + 1,
            s.correct_attempts = s.correct_attempts + l_correct_n
       WHEN NOT MATCHED THEN INSERT (quiz_id, question_id, correct_attempts, total_attempts)
            VALUES (d.quiz_id, d.question_id, l_correct_n, 1);
    END LOOP;

    IF l_max_points > 0 THEN
      l_percentage := ROUND(l_total_score / l_max_points * 100, 2);
    ELSE
      l_percentage := 0;
    END IF;
    l_passed := l_percentage >= l_pass_mark;
    IF l_passed THEN
      l_passed_n := 1;
    ELSE
      l_passed_n := 0;
    END IF;

    -- Quiz-level statistics (running average over all attempts)
    UPDATE quizzes
       SET stat_average_score  = ROUND((stat_average_score * stat_total_attempts + l_percentage) / (stat_total_attempts + 1), 2),
           stat_total_attempts = stat_total_attempts + 1,
           stat_pass_count     = stat_pass_count + l_passed_n,
           updated_at          = SYSTIMESTAMP
     WHERE id = p_quiz_id;

    -- Learner progress: result row, averages and user statistics
    pkg_progress.record_assessment(
      p_user_id         => p_user_id,
      p_quiz_id         => p_quiz_id,
      p_subject         => q.subject,
      p_score           => l_percentage,
      p_total_questions => l_q_count,
      p_correct         => l_correct_cnt,
      p_time_spent      => CEIL(l_seconds / 60),
      p_passed          => l_passed_n);

    pkg_util.put_num (l_out, 'totalScore', l_total_score);
    pkg_util.put_num (l_out, 'maxScore', l_max_points);
    pkg_util.put_num (l_out, 'percentage', l_percentage);
    pkg_util.put_num (l_out, 'correctAnswers', l_correct_cnt);
    pkg_util.put_num (l_out, 'totalQuestions', l_q_count);
    pkg_util.put_bool(l_out, 'passed', l_passed_n);
    l_out.put('results', l_results);
    p_result := l_out.to_clob();
  END submit_attempt;

END pkg_quizzes;
/
