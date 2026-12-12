-- MindCheck Rwanda - 13_prediction.sql
-- Stores the trained prediction model and uses it inside the system:
-- when a new screening is saved, if anxiety + stress predict a much higher
-- depression score than the person reported, counsellors get an alert.
-- Run after 10_views.sql, then run notebooks/prediction.ipynb to train.
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE model_coeffs PURGE';
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE != -942 THEN RAISE; END IF;
END;
/
CREATE TABLE model_coeffs (
  model_name  VARCHAR2(20) NOT NULL,
  intercept   NUMBER NOT NULL,
  b_anx       NUMBER NOT NULL,
  b_str       NUMBER NOT NULL,
  r2          NUMBER,
  mae         NUMBER,
  trained_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_model PRIMARY KEY (model_name)
);

CREATE OR REPLACE FUNCTION predict_dep_score (p_anx IN NUMBER, p_str IN NUMBER) RETURN NUMBER IS
  c model_coeffs%ROWTYPE;
BEGIN
  SELECT * INTO c FROM model_coeffs WHERE model_name = 'LINEAR';
  RETURN LEAST(42, GREATEST(0, ROUND(c.intercept + c.b_anx * p_anx + c.b_str * p_str, 1)));
EXCEPTION WHEN NO_DATA_FOUND THEN
  RAISE_APPLICATION_ERROR(-20020, 'The prediction model has not been trained yet.');
END;
/

CREATE OR REPLACE TRIGGER trg_results_prediction
AFTER INSERT ON results FOR EACH ROW
DECLARE
  v_pred NUMBER;
BEGIN
  v_pred := predict_dep_score(:NEW.anx_score, :NEW.str_score);
  IF v_pred - :NEW.dep_score >= 7 THEN
    INSERT INTO alerts (screening_id, alert_type, alert_message)
    VALUES (:NEW.screening_id, 'PREDICTION_GAP',
            'Anxiety and stress scores suggest a higher depression level (about ' || v_pred ||
            ') than reported (' || :NEW.dep_score || '). A check-in is recommended.');
  END IF;
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE = -20020 THEN NULL; ELSE RAISE; END IF;   -- no model yet: do nothing
END;
/

-- Chatbot screenings where the prediction is far above the reported score
CREATE OR REPLACE VIEW v_risk_watch AS
SELECT screening_id, dep_score, predict_dep_score(anx_score, str_score) AS predicted_dep,
       ROUND(predict_dep_score(anx_score, str_score) - dep_score, 1) AS gap
  FROM v_scores_base
 WHERE source = 'CHATBOT'
   AND predict_dep_score(anx_score, str_score) - dep_score >= 7
WITH READ ONLY;
SHOW ERRORS
