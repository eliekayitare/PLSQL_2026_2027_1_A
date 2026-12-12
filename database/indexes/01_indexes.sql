-- Rule 5 backstop: only ONE non-exception distribution per beneficiary/category/programme/period.
-- Exception rows (is_exception='Y') produce all-NULL keys and are therefore not indexed.
CREATE UNIQUE INDEX uq_dist_no_duplicate ON assistance_distributions (
  CASE WHEN is_exception = 'N' THEN beneficiary_id END,
  CASE WHEN is_exception = 'N' THEN category_id    END,
  CASE WHEN is_exception = 'N' THEN programme_id   END,
  CASE WHEN is_exception = 'N' THEN period_code    END);

-- Foreign-key / filter indexes
CREATE INDEX ix_loc_region      ON service_locations(region_id);
CREATE INDEX ix_ben_household   ON beneficiaries(household_id);
CREATE INDEX ix_hh_location     ON households(location_id);
CREATE INDEX ix_hn_ben          ON health_needs(beneficiary_id);
CREATE INDEX ix_hn_loc          ON health_needs(location_id);
CREATE INDEX ix_ref_need        ON medical_referrals(need_id);
CREATE INDEX ix_ref_status      ON medical_referrals(status);
CREATE INDEX ix_req_ben         ON assistance_requests(beneficiary_id);
CREATE INDEX ix_req_loc_status  ON assistance_requests(location_id, status);
CREATE INDEX ix_req_cat_status  ON assistance_requests(category_id, status);
CREATE INDEX ix_req_period      ON assistance_requests(period_code);
CREATE INDEX ix_dist_req        ON assistance_distributions(request_id);
CREATE INDEX ix_dist_loc_period ON assistance_distributions(location_id, period_code);
CREATE INDEX ix_act_org_period  ON humanitarian_activities(org_id, period_code);
CREATE INDEX ix_act_loc         ON humanitarian_activities(location_id);
CREATE INDEX ix_audit_table_dt  ON audit_log(table_name, event_date);
CREATE INDEX ix_notif_region    ON notifications(region_id, is_read);
CREATE INDEX ix_stg_batch_stat  ON stg_unhcr_population(batch_id, load_status);
CREATE INDEX ix_pop_year        ON unhcr_population(data_year);
CREATE INDEX ix_pop_coa_year    ON unhcr_population(coa_country_id, data_year);
CREATE INDEX ix_pop_coo         ON unhcr_population(coo_country_id);
CREATE INDEX ix_rej_batch       ON rejected_records(batch_id);
