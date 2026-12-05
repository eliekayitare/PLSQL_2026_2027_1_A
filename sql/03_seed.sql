-- Fills the starting data: roles, their permissions, one user per role plus an inactive one, alert thresholds, and the elements and items read from the staging table.

INSERT INTO roles (role_name, description) VALUES ('ADMIN', 'MINAGRI staff: manage users, records and alert thresholds');
INSERT INTO roles (role_name, description) VALUES ('ANALYST', 'RAB staff: load, clean and approve records, manage alerts and forecasts');
INSERT INTO roles (role_name, description) VALUES ('COOPERATIVE_LEADER', 'Cooperative leaders: view reports, alerts and forecasts only');

INSERT INTO role_permissions (role_id, action)
SELECT r.role_id, p.action
FROM   roles r
JOIN  (SELECT 'ADMIN' AS role_name, 'MANAGE_USERS'   AS action FROM dual UNION ALL
       SELECT 'ADMIN',              'SET_THRESHOLD'            FROM dual UNION ALL
       SELECT 'ADMIN',              'RUN_LOAD'                 FROM dual UNION ALL
       SELECT 'ADMIN',              'ADD_RECORD'               FROM dual UNION ALL
       SELECT 'ADMIN',              'UPDATE_RECORD'            FROM dual UNION ALL
       SELECT 'ADMIN',              'APPROVE_RECORD'           FROM dual UNION ALL
       SELECT 'ADMIN',              'VIEW_REPORTS'             FROM dual UNION ALL
       SELECT 'ANALYST',            'RUN_LOAD'                 FROM dual UNION ALL
       SELECT 'ANALYST',            'ADD_RECORD'               FROM dual UNION ALL
       SELECT 'ANALYST',            'UPDATE_RECORD'            FROM dual UNION ALL
       SELECT 'ANALYST',            'APPROVE_RECORD'           FROM dual UNION ALL
       SELECT 'ANALYST',            'CLOSE_ALERT'              FROM dual UNION ALL
       SELECT 'ANALYST',            'SAVE_FORECAST'            FROM dual UNION ALL
       SELECT 'ANALYST',            'VIEW_REPORTS'             FROM dual UNION ALL
       SELECT 'COOPERATIVE_LEADER', 'VIEW_REPORTS'             FROM dual) p
  ON  p.role_name = r.role_name;

INSERT INTO users (username, full_name, organisation, role_id)
SELECT 'admin', 'System Administrator', 'MINAGRI', role_id FROM roles WHERE role_name = 'ADMIN';

INSERT INTO users (username, full_name, organisation, role_id, created_by)
SELECT 'analyst', 'Data Analyst', 'RAB', r.role_id, u.user_id
FROM   roles r, users u
WHERE  r.role_name = 'ANALYST' AND u.username = 'admin';

INSERT INTO users (username, full_name, organisation, role_id, created_by)
SELECT 'leader', 'Cooperative Leader', 'NAICO', r.role_id, u.user_id
FROM   roles r, users u
WHERE  r.role_name = 'COOPERATIVE_LEADER' AND u.username = 'admin';

INSERT INTO users (username, full_name, organisation, role_id, status, created_by)
SELECT 'former_analyst', 'Former Analyst', 'RAB', r.role_id, 'INACTIVE', u.user_id
FROM   roles r, users u
WHERE  r.role_name = 'ANALYST' AND u.username = 'admin';

INSERT INTO alert_settings (drop_threshold_pct, forecast_gap_pct, updated_by)
SELECT 20, 10, user_id FROM users WHERE username = 'admin';

INSERT INTO elements (element_code, element_name, unit, standard_unit, to_standard_factor, target_column)
SELECT element_code,
       element_name,
       unit,
       CASE unit WHEN '1000 An' THEN 'An' WHEN '1000 No' THEN 'No' ELSE unit END,
       CASE WHEN unit LIKE '1000 %' THEN 1000 ELSE 1 END,
       CASE element_code
         WHEN '5312' THEN 'AREA'
         WHEN '5510' THEN 'PRODUCTION'
         WHEN '5111' THEN 'STOCKS'
         WHEN '5112' THEN 'STOCKS'
         WHEN '5114' THEN 'STOCKS'
         ELSE 'OTHER'
       END
FROM  (SELECT element_code, MAX(element_name) AS element_name, MAX(unit) AS unit
       FROM   stg_fao_raw
       GROUP BY element_code);

INSERT INTO items (item_code, item_name, item_type, is_total, main_unit)
SELECT item_code,
       item_name,
       CASE
         WHEN has_area = 1   THEN 'CROP'
         WHEN has_stocks = 1 THEN 'LIVE_ANIMAL'
         WHEN item_code IN ('24310.01', '22241.01', '22230.04', '01921.02', '0143', '2168',
                            '23913', '2162', '23540', '2351f', '22110.02', '22211') THEN 'PROCESSED'
         ELSE 'ANIMAL_PRODUCT'
       END,
       'N',
       CASE
         WHEN has_area = 1     THEN 't/ha'
         WHEN counted_no = 1   THEN 'No'
         WHEN has_stocks = 1   THEN 'An'
         ELSE 't'
       END
FROM  (SELECT item_code,
              MAX(item_name) AS item_name,
              MAX(CASE WHEN element_code = '5312' THEN 1 ELSE 0 END) AS has_area,
              MAX(CASE WHEN element_code IN ('5111', '5112', '5114') THEN 1 ELSE 0 END) AS has_stocks,
              MAX(CASE WHEN element_code = '5114' THEN 1 ELSE 0 END) AS counted_no
       FROM   stg_fao_raw
       GROUP BY item_code);

COMMIT;

SELECT item_type, COUNT(*) AS items FROM items GROUP BY item_type ORDER BY item_type;

SELECT element_code, element_name, unit, standard_unit, to_standard_factor, target_column
FROM   elements
ORDER BY element_code;
