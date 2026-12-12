-- 14_ask_grants.sql

GRANT SELECT ON v_top_commodities TO ask_reader;
GRANT SELECT ON v_border_totals TO ask_reader;
GRANT SELECT ON v_formal_informal TO ask_reader;
GRANT SELECT ON v_yearly_totals TO ask_reader;
GRANT SELECT ON v_seasonality TO ask_reader;
GRANT EXECUTE ON ask_pkg TO ask_reader;