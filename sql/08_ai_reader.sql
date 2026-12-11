-- 08: the AI connects as AI_READER: SELECT on v_ai_* views only, so it can never change data.
GRANT SELECT ON v_ai_stock                TO ai_reader;
GRANT SELECT ON v_ai_eligible_donors      TO ai_reader;
GRANT SELECT ON v_ai_demand               TO ai_reader;
GRANT SELECT ON v_ai_expired_last_quarter TO ai_reader;
GRANT SELECT ON v_ai_fulfillment_time     TO ai_reader;
GRANT SELECT ON v_ai_monthly_donations    TO ai_reader;
GRANT SELECT ON v_ai_yearly_donations     TO ai_reader;
GRANT SELECT ON v_ai_weekday_donations    TO ai_reader;
GRANT SELECT ON v_ai_group_share          TO ai_reader;
GRANT SELECT ON v_ai_alerts               TO ai_reader;
GRANT SELECT ON v_ai_forecast             TO ai_reader;
