-- CTP 4 - Exercise 2: ShopFast access policy (run as shopfast_admin after 00_setup_analytics.sql)
--   docker exec -i shopfast-db psql -U shopfast_admin -d shopfast < rbac.sql
-- Each job sees only what it needs. Check with:  python test_access.py
-- The masking rules come from classification_matrix.csv. The script can be re-run safely.

-- 1. Group roles = jobs, not people (done for you)
DO $$ BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'analyst')      THEN CREATE ROLE analyst NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'marketing')    THEN CREATE ROLE marketing NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'data_science') THEN CREATE ROLE data_science NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'support_fr')   THEN CREATE ROLE support_fr NOLOGIN; END IF;
END $$;
GRANT analyst TO ana; GRANT marketing TO mkt; GRANT data_science TO ds; GRANT support_fr TO sup_fr;

-- 2. Nobody but the admin reads raw; the 4 jobs may only enter schema analytics (and see nothing until granted)
REVOKE ALL ON SCHEMA raw FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA raw FROM PUBLIC;
REVOKE ALL ON SCHEMA analytics FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA analytics FROM PUBLIC;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA analytics TO analyst, marketing, data_science, support_fr;

-- Governance schema: secret key for pseudonymisation (+ erasure log in Ex 4). Admin only - never granted to a job.
CREATE SCHEMA IF NOT EXISTS governance;
REVOKE ALL ON SCHEMA governance FROM PUBLIC;
CREATE TABLE IF NOT EXISTS governance.pseudo_key (key text NOT NULL);
-- The key is generated inside the database, so it is never written in Git. Created once, then kept stable.
INSERT INTO governance.pseudo_key (key)
SELECT md5(random()::text || clock_timestamp()::text) || md5(random()::text)
WHERE NOT EXISTS (SELECT 1 FROM governance.pseudo_key);

-- 3. Analysts: masked customers (initial, c***@domain, birth decade) + orders
CREATE OR REPLACE VIEW analytics.v_customers_masked AS
SELECT customer_id,
       left(first_name, 1) || '.'                              AS first_initial,
       regexp_replace(email, '^(.)[^@]*@', '\1***@')           AS email_masked,    -- camille.rousseau@orange.fr -> c***@orange.fr
       country_code,
       loyalty_tier,
       (birth_year / 10) * 10                                  AS birth_decade     -- 1991 -> 1990
FROM analytics.customers;
GRANT SELECT ON analytics.v_customers_masked, analytics.orders TO analyst;

-- 4. Marketing: consented customers only, only the 4 columns an email campaign needs (purpose limitation)
CREATE OR REPLACE VIEW analytics.v_marketing_audience AS
SELECT first_name, email, loyalty_tier, country_code
FROM analytics.customers
WHERE has_marketing_consent AND email IS NOT NULL;
GRANT SELECT ON analytics.v_marketing_audience TO marketing;

-- 5. Data science: salted (keyed) hash instead of customer_id + order features, no direct identifier
CREATE OR REPLACE VIEW analytics.v_ds_churn_features AS
SELECT encode(sha256(convert_to(c.customer_id::text || ':' || (SELECT key FROM governance.pseudo_key LIMIT 1), 'UTF8')), 'hex')
                                                               AS customer_pseudo_id,
       c.country_code,
       c.loyalty_tier,
       (c.birth_year / 10) * 10                                AS birth_decade,
       c.has_marketing_consent,
       count(o.order_id)                                       AS n_orders,
       count(o.order_id) FILTER (WHERE o.status = 'cancelled') AS n_cancelled_orders,
       coalesce(sum(o.total_amount_eur) FILTER (WHERE o.status <> 'cancelled'), 0) AS total_spent_eur,
       max(o.order_date)                                       AS last_order_date,
       current_date - max(o.order_date)                        AS days_since_last_order
FROM analytics.customers c
LEFT JOIN analytics.orders o ON o.customer_id = c.customer_id
GROUP BY c.customer_id, c.country_code, c.loyalty_tier, c.birth_year, c.has_marketing_consent;
GRANT SELECT ON analytics.v_ds_churn_features TO data_science;

-- 6. Support France: 5 columns only (column-level grant), French customers only (row-level security)
GRANT SELECT (customer_id, first_name, last_name, phone, country_code) ON analytics.customers TO support_fr;
ALTER TABLE analytics.customers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS support_fr_french_customers ON analytics.customers;
CREATE POLICY support_fr_french_customers ON analytics.customers
    FOR SELECT TO support_fr
    USING (country_code = 'FR');
-- Views are owned by shopfast_admin (table owner), so they are not filtered by this policy: analysts,
-- marketing and data science see all countries through their own views, support_fr only French rows.
