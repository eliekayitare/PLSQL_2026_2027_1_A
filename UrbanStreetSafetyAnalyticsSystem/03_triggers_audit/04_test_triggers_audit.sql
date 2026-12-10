exec pkg_safety_admin.update_district_alert(1, 'HIGH ALERT');
exec pkg_safety_admin.update_crime_severity(1, 5);

select audit_id, table_name, operation_type, record_id, old_value, new_value, changed_by
from audit_log
order by audit_id;