-- =====================================================================
-- MindCheck Rwanda - 04_test_chatbot.sql
-- Runs one complete fake screening, then rolls back (leaves no data).
-- Run in SQL Developer as a script (F5) with DBMS Output open.
-- =====================================================================
SET SERVEROUTPUT ON

DECLARE
  v_user   NUMBER;
  v_scr    NUMBER;
  v_q      NUMBER;
  v_text   VARCHAR2(300);
  v_prog   VARCHAR2(60);
  c        SYS_REFCURSOR;
  v_sub    CHAR(1);
  v_band   VARCHAR2(20);
  v_score  NUMBER;
  v_adv    VARCHAR2(1000);
  v_help   CHAR(1);
BEGIN
  -- 1. a test citizen
  INSERT INTO users (full_name, email, role_id)
  VALUES ('Test Citizen', 'test.citizen@example.com',
          (SELECT role_id FROM roles WHERE role_name = 'CITIZEN'))
  RETURNING user_id INTO v_user;

  -- 2. start, answer all 42 questions, finish
  chatbot_pkg.start_screening(v_user, v_scr, 'Rwanda', 22, 'Male', 'University');

  LOOP
    chatbot_pkg.get_next_question(v_scr, v_q, v_text, v_prog);
    EXIT WHEN v_q IS NULL;
    chatbot_pkg.submit_answer(v_scr, v_q, MOD(v_q, 4));   -- fake answers 0..3
  END LOOP;

  chatbot_pkg.finish_screening(v_scr);

  -- 3. show the recommendations
  chatbot_pkg.get_recommendations(v_scr, c);
  LOOP
    FETCH c INTO v_sub, v_band, v_score, v_adv, v_help;
    EXIT WHEN c%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE(v_sub || ' | ' || v_band || ' | score ' || v_score ||
                         ' | seek help: ' || v_help);
    DBMS_OUTPUT.PUT_LINE('   ' || v_adv);
  END LOOP;
  CLOSE c;

  -- 4. error-message tests (each should print a clear message)
  BEGIN
    chatbot_pkg.submit_answer(v_scr, 1, 2);
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Closed screening -> ' || SQLERRM);
  END;

  UPDATE users SET is_active = 'N' WHERE user_id = v_user;
  BEGIN
    chatbot_pkg.start_screening(v_user, v_scr);
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Inactive user  -> ' || SQLERRM);
  END;

  ROLLBACK;   -- leave the database clean
END;
/
