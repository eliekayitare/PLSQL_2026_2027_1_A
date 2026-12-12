-- =====================================================================
-- MindCheck Rwanda - 03_chatbot_pkg.sql
-- All screening rules live here (never in the website code).
-- Needs 01_create_tables.sql and 02_seed.sql first.
-- Error codes:
--   -20001 inactive user          -20006 user not found
--   -20002 wrong role             -20007 (spare)
--   -20003 invalid answer value   -20008 question out of order
--   -20004 screening closed       -20009 screening not found / not chatbot
--   -20005 screening incomplete   -20010 no severity band for score
-- =====================================================================

CREATE OR REPLACE PACKAGE chatbot_pkg AS
  -- Custom exceptions (mapped to the codes above)
  e_inactive_user     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_inactive_user,    -20001);
  e_wrong_role        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_wrong_role,       -20002);
  e_invalid_answer    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_invalid_answer,   -20003);
  e_session_closed    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_session_closed,   -20004);
  e_incomplete        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_incomplete,       -20005);
  e_user_not_found    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_user_not_found,   -20006);
  e_out_of_order      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_out_of_order,     -20008);
  e_no_screening      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_no_screening,     -20009);
  e_no_band           EXCEPTION;  PRAGMA EXCEPTION_INIT(e_no_band,          -20010);

  FUNCTION calc_score (p_screening_id IN NUMBER, p_subscale IN CHAR) RETURN NUMBER;
  FUNCTION get_band_id (p_subscale IN CHAR, p_score IN NUMBER) RETURN NUMBER;

  PROCEDURE start_screening (
    p_user_id       IN  NUMBER,
    p_screening_id  OUT NUMBER,
    p_country       IN  VARCHAR2 DEFAULT NULL,
    p_age           IN  NUMBER   DEFAULT NULL,
    p_gender        IN  VARCHAR2 DEFAULT NULL,
    p_education     IN  VARCHAR2 DEFAULT NULL);

  PROCEDURE get_next_question (
    p_screening_id   IN  NUMBER,
    p_question_no    OUT NUMBER,     -- NULL when all 42 are answered
    p_question_text  OUT VARCHAR2,
    p_progress       OUT VARCHAR2);

  PROCEDURE submit_answer (
    p_screening_id  IN NUMBER,
    p_question_no   IN NUMBER,
    p_value         IN NUMBER);       -- 0..3

  PROCEDURE finish_screening (p_screening_id IN NUMBER);

  PROCEDURE get_recommendations (
    p_screening_id  IN  NUMBER,
    p_cursor        OUT SYS_REFCURSOR);
END chatbot_pkg;
/

CREATE OR REPLACE PACKAGE BODY chatbot_pkg AS

  c_total_questions CONSTANT NUMBER := 42;

  -- ---------- private helpers ----------
  PROCEDURE log_msg (p_screening_id NUMBER, p_sender VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    INSERT INTO chat_messages (screening_id, sender, message_text)
    VALUES (p_screening_id, p_sender, SUBSTR(p_text, 1, 1000));
  END log_msg;

  -- Screening must exist, belong to a chatbot user, user must be active,
  -- and the screening must still be IN_PROGRESS.
  PROCEDURE assert_open (p_screening_id NUMBER) IS
    v_status  screenings.status%TYPE;
    v_active  users.is_active%TYPE;
  BEGIN
    SELECT s.status, u.is_active
      INTO v_status, v_active
      FROM screenings s
      JOIN respondents rs ON rs.respondent_id = s.respondent_id
      JOIN users u        ON u.user_id = rs.user_id
     WHERE s.screening_id = p_screening_id;

    IF v_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. No action is allowed.');
    END IF;
    IF v_status <> 'IN_PROGRESS' THEN
      RAISE_APPLICATION_ERROR(-20004,
        'This screening is already ' || LOWER(v_status) || ' and cannot be changed.');
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009,
        'Screening ' || p_screening_id || ' was not found.');
  END assert_open;

  FUNCTION next_question_no (p_screening_id NUMBER) RETURN NUMBER IS
    v_no NUMBER;
  BEGIN
    SELECT MIN(q.question_no) INTO v_no
      FROM questions q
     WHERE NOT EXISTS (SELECT 1 FROM answers a
                        WHERE a.screening_id = p_screening_id
                          AND a.question_no  = q.question_no);
    RETURN v_no;   -- NULL when everything is answered
  END next_question_no;

  -- ---------- public functions ----------
  FUNCTION calc_score (p_screening_id IN NUMBER, p_subscale IN CHAR) RETURN NUMBER IS
    v_score NUMBER;
  BEGIN
    SELECT NVL(SUM(a.answer_value), 0) INTO v_score
      FROM answers a
      JOIN questions q ON q.question_no = a.question_no
     WHERE a.screening_id = p_screening_id
       AND q.subscale = p_subscale;
    RETURN v_score;
  END calc_score;

  FUNCTION get_band_id (p_subscale IN CHAR, p_score IN NUMBER) RETURN NUMBER IS
    v_band NUMBER;
  BEGIN
    SELECT band_id INTO v_band
      FROM severity_bands
     WHERE subscale = p_subscale
       AND p_score BETWEEN min_score AND max_score;
    RETURN v_band;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20010,
        'No severity band is defined for subscale ' || p_subscale ||
        ' and score ' || p_score || '.');
  END get_band_id;

  -- ---------- public procedures ----------
  PROCEDURE start_screening (
    p_user_id       IN  NUMBER,
    p_screening_id  OUT NUMBER,
    p_country       IN  VARCHAR2 DEFAULT NULL,
    p_age           IN  NUMBER   DEFAULT NULL,
    p_gender        IN  VARCHAR2 DEFAULT NULL,
    p_education     IN  VARCHAR2 DEFAULT NULL) IS
    v_active  users.is_active%TYPE;
    v_role    roles.role_name%TYPE;
    v_resp    respondents.respondent_id%TYPE;
  BEGIN
    BEGIN
      SELECT u.is_active, r.role_name INTO v_active, v_role
        FROM users u JOIN roles r ON r.role_id = u.role_id
       WHERE u.user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20006, 'User ' || p_user_id || ' does not exist.');
    END;

    IF v_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. No action is allowed.');
    END IF;
    IF v_role <> 'CITIZEN' THEN
      RAISE_APPLICATION_ERROR(-20002, 'Only citizens can take a screening.');
    END IF;

    -- find or create the respondent for this user
    BEGIN
      SELECT respondent_id INTO v_resp
        FROM respondents WHERE user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO respondents (source, user_id, country, age, gender, education)
        VALUES ('CHATBOT', p_user_id, p_country, p_age, p_gender, p_education)
        RETURNING respondent_id INTO v_resp;
    END;

    -- abandon any unfinished screening, then open a new one
    UPDATE screenings SET status = 'ABANDONED'
     WHERE respondent_id = v_resp AND status = 'IN_PROGRESS';

    INSERT INTO screenings (respondent_id)
    VALUES (v_resp)
    RETURNING screening_id INTO p_screening_id;

    log_msg(p_screening_id, 'BOT',
      'Hello. I will ask you 42 short questions. This is a screening, not a diagnosis.');
  END start_screening;

  PROCEDURE get_next_question (
    p_screening_id   IN  NUMBER,
    p_question_no    OUT NUMBER,
    p_question_text  OUT VARCHAR2,
    p_progress       OUT VARCHAR2) IS
    v_answered NUMBER;
  BEGIN
    assert_open(p_screening_id);
    p_question_no := next_question_no(p_screening_id);

    SELECT COUNT(*) INTO v_answered
      FROM answers WHERE screening_id = p_screening_id;

    IF p_question_no IS NULL THEN
      p_question_text := NULL;
      p_progress := 'All ' || c_total_questions || ' questions answered';
    ELSE
      SELECT question_text INTO p_question_text
        FROM questions WHERE question_no = p_question_no;
      p_progress := 'Question ' || p_question_no || ' of ' || c_total_questions;
      log_msg(p_screening_id, 'BOT', p_question_text);
    END IF;
  END get_next_question;

  PROCEDURE submit_answer (
    p_screening_id  IN NUMBER,
    p_question_no   IN NUMBER,
    p_value         IN NUMBER) IS
    v_expected NUMBER;
  BEGIN
    assert_open(p_screening_id);

    IF p_value IS NULL OR p_value NOT IN (0, 1, 2, 3) THEN
      RAISE_APPLICATION_ERROR(-20003, 'Invalid answer. Please choose 0, 1, 2 or 3.');
    END IF;

    v_expected := next_question_no(p_screening_id);
    IF v_expected IS NULL THEN
      RAISE_APPLICATION_ERROR(-20008,
        'All questions are already answered. Please finish the screening.');
    ELSIF p_question_no <> v_expected THEN
      RAISE_APPLICATION_ERROR(-20008,
        'Questions must be answered in order. Expected question ' || v_expected || '.');
    END IF;

    INSERT INTO answers (screening_id, question_no, answer_value)
    VALUES (p_screening_id, p_question_no, p_value);

    log_msg(p_screening_id, 'USER', TO_CHAR(p_value));
  END submit_answer;

  PROCEDURE finish_screening (p_screening_id IN NUMBER) IS
    v_count  NUMBER;
    v_dep    NUMBER;
    v_anx    NUMBER;
    v_str    NUMBER;
  BEGIN
    assert_open(p_screening_id);

    SELECT COUNT(*) INTO v_count
      FROM answers WHERE screening_id = p_screening_id;
    IF v_count <> c_total_questions THEN
      RAISE_APPLICATION_ERROR(-20005,
        'Screening incomplete: ' || v_count || ' of ' || c_total_questions ||
        ' questions answered.');
    END IF;

    v_dep := calc_score(p_screening_id, 'D');
    v_anx := calc_score(p_screening_id, 'A');
    v_str := calc_score(p_screening_id, 'S');

    INSERT INTO results (screening_id, dep_score, anx_score, str_score,
                         dep_band_id, anx_band_id, str_band_id)
    VALUES (p_screening_id, v_dep, v_anx, v_str,
            get_band_id('D', v_dep), get_band_id('A', v_anx), get_band_id('S', v_str));

    UPDATE screenings
       SET status = 'COMPLETED',
           completed_at = SYSTIMESTAMP,
           completion_seconds =
             ROUND((CAST(SYSTIMESTAMP AS DATE) - CAST(started_at AS DATE)) * 86400)
     WHERE screening_id = p_screening_id;

    log_msg(p_screening_id, 'BOT', 'Thank you. Your results are ready.');
  END finish_screening;

  PROCEDURE get_recommendations (
    p_screening_id  IN  NUMBER,
    p_cursor        OUT SYS_REFCURSOR) IS
    v_exists NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_exists
      FROM results WHERE screening_id = p_screening_id;
    IF v_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20005,
        'No results yet. Please complete the screening first.');
    END IF;

    OPEN p_cursor FOR
      SELECT b.subscale,
             b.band_name,
             CASE b.subscale
               WHEN 'D' THEN res.dep_score
               WHEN 'A' THEN res.anx_score
               ELSE res.str_score END AS score,
             r.advice_text,
             r.seek_help
        FROM results res
        JOIN severity_bands b
          ON b.band_id IN (res.dep_band_id, res.anx_band_id, res.str_band_id)
        JOIN recommendations r ON r.band_id = b.band_id
       WHERE res.screening_id = p_screening_id
       ORDER BY b.subscale;
  END get_recommendations;

END chatbot_pkg;
/

SHOW ERRORS PACKAGE chatbot_pkg
SHOW ERRORS PACKAGE BODY chatbot_pkg
