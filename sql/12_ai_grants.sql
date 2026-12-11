grant select on v_season_rainfall to agrirain_ai;
grant select on v_monthly_rain to agrirain_ai;
grant select on v_yearly_rainfall to agrirain_ai;
grant select on v_rainfall_trend to agrirain_ai;
grant select on v_alerts_per_year to agrirain_ai;
grant select on v_dry_spell_risk to agrirain_ai;
grant select on v_crop_recommendations to agrirain_ai;
grant select on v_best_planting_month to agrirain_ai;
grant select on v_next_month_forecast to agrirain_ai;
grant select on v_prediction_tests to agrirain_ai;

select table_name, privilege
from user_tab_privs_made
where grantee = 'AGRIRAIN_AI'
order by table_name;
