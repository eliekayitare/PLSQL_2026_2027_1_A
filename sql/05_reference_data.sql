-- =============================================================================
-- 03_reference_data.sql   (run as CCRS)
-- Roles, US states, settings, known category renames and the first admin.
-- Products, issues, companies, responses and channels come from the real data.
-- =============================================================================

insert into roles values (1, 'CONSUMER', 'Files complaints and follows their own complaints');
insert into roles values (2, 'OFFICER',  'Handles assigned complaints: response, status, closing');
insert into roles values (3, 'ADMIN',    'Manages accounts, assignment, products/issues, reports and alerts');

insert into states
select substr(column_value, 1, 2), substr(column_value, 4)
from table(sys.odcivarchar2list(
 'AL Alabama','AK Alaska','AZ Arizona','AR Arkansas','CA California','CO Colorado',
 'CT Connecticut','DE Delaware','DC District of Columbia','FL Florida','GA Georgia',
 'HI Hawaii','ID Idaho','IL Illinois','IN Indiana','IA Iowa','KS Kansas','KY Kentucky',
 'LA Louisiana','ME Maine','MD Maryland','MA Massachusetts','MI Michigan','MN Minnesota',
 'MS Mississippi','MO Missouri','MT Montana','NE Nebraska','NV Nevada','NH New Hampshire',
 'NJ New Jersey','NM New Mexico','NY New York','NC North Carolina','ND North Dakota',
 'OH Ohio','OK Oklahoma','OR Oregon','PA Pennsylvania','RI Rhode Island','SC South Carolina',
 'SD South Dakota','TN Tennessee','TX Texas','UT Utah','VT Vermont','VA Virginia',
 'WA Washington','WV West Virginia','WI Wisconsin','WY Wyoming',
 'PR Puerto Rico','GU Guam','VI U.S. Virgin Islands','AS American Samoa',
 'MP Northern Mariana Islands','FM Micronesia','MH Marshall Islands','PW Palau',
 'UM U.S. Minor Outlying Islands','AA Armed Forces Americas','AE Armed Forces Europe',
 'AP Armed Forces Pacific'));

insert into settings values ('MAX_OPEN_PER_OFFICER', 20, 'Rule 5: most open complaints one officer may hold');
insert into settings values ('RESPONSE_DAYS',        15, 'Rule 7: days before an unanswered complaint is overdue');
insert into settings values ('REOPEN_DAYS',          30, 'Rule 6: days after closing during which a complaint may be reopened');
insert into settings values ('OFFICER_MONTHLY_CAPACITY', 40, 'Complaints one officer can resolve in a month (forecast warning)');
insert into settings values ('CAPACITY_WARN_PCT',    90, 'Alert when an officer reaches this % of MAX_OPEN_PER_OFFICER');
insert into settings values ('FORECAST_MA_WINDOW',    3, 'Months in the moving average');
insert into settings values ('FORECAST_TREND_MONTHS',24, 'Months used to fit the linear trend');
insert into settings values ('FORECAST_BACKTEST',     6, 'Past months used to compare the two methods');
insert into settings values ('SAMPLE_BUCKET',        38, 'Load keeps rows where ORA_HASH(complaint id, n) = 0 (about 1 in 39)');

-- In April 2017 the CFPB renamed its products and issues. The same kind of
-- complaint appears under two names, so new names are mapped to the old ones.
insert into category_map values ('PRODUCT','Credit reporting, credit repair services, or other personal consumer reports','Credit reporting','2017 CFPB rename');
insert into category_map values ('PRODUCT','Checking or savings account','Bank account or service','2017 CFPB rename');
insert into category_map values ('PRODUCT','Credit card or prepaid card','Credit card','2017 CFPB rename (merged)');
insert into category_map values ('PRODUCT','Money transfer, virtual currency, or money service','Money transfers','2017 CFPB rename');
insert into category_map values ('PRODUCT','Virtual currency','Money transfers','Tiny category merged');
insert into category_map values ('PRODUCT','Payday loan, title loan, or personal loan','Payday loan','2017 CFPB rename');
insert into category_map values ('PRODUCT','Vehicle loan or lease','Consumer Loan','2017 CFPB rename');
insert into category_map values ('ISSUE','Incorrect information on your report','Incorrect information on credit report','2017 CFPB rename');
insert into category_map values ('ISSUE','Improper use of your report','Improper use of my credit report','2017 CFPB rename');
insert into category_map values ('ISSUE','Problem with a credit reporting company''s investigation into an existing problem','Credit reporting company''s investigation','2017 CFPB rename');
insert into category_map values ('ISSUE','Attempts to collect debt not owed','Cont''d attempts collect debt not owed','2017 CFPB rename');

-- bootstrap admin (every other account is created through ccrs_admin_api)
insert into app_users (username, full_name, email, role_id)
values ('admin', 'System Administrator', 'admin@ccrs.local', 3);

commit;
