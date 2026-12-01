-- CTP 4 - Exercise 4: erasure request DSAR-2026-014 (Camille Rousseau, GDPR art. 17) - both accounts 10423 and 11233
-- Run as shopfast_admin, after rbac.sql (it uses governance.pseudo_key):
--   docker exec -i shopfast-db psql -v ON_ERROR_STOP=1 -U shopfast_admin -d shopfast < erase_10423.sql
-- One transaction: either every action is applied and logged, or nothing is.
-- The log holds NO personal data: only the request number, the table, the action, the row count and the legal basis.
-- The customer IDs appear only in this script (kept in the restricted DSAR case file), never in the log.

BEGIN;

CREATE SCHEMA IF NOT EXISTS governance;
CREATE TABLE IF NOT EXISTS governance.erasure_log (
    log_id        serial PRIMARY KEY,
    request_id    text        NOT NULL,              -- DSAR number, maps to the person only in the DPO case file
    executed_at   timestamptz NOT NULL DEFAULT now(),
    executed_by   text        NOT NULL DEFAULT current_user,
    table_name    text        NOT NULL,
    action        text        NOT NULL,              -- DELETE / ANONYMISE / KEEP
    rows_affected int         NOT NULL,
    legal_basis   text        NOT NULL
);
-- Marketing suppression list: a keyed hash of the email so a future import can never re-add her (objection, art. 21).
CREATE TABLE IF NOT EXISTS governance.marketing_suppression (email_hash text PRIMARY KEY, added_on date NOT NULL DEFAULT current_date);
REVOKE ALL ON ALL TABLES IN SCHEMA governance FROM PUBLIC;

DO $$
DECLARE
    req  text   := 'DSAR-2026-014';
    ids  text[] := ARRAY['10423', '11233'];        -- BOTH accounts (same email, phone, birth date)
    n    int;
    k    text   := (SELECT key FROM governance.pseudo_key LIMIT 1);
BEGIN
    -- 0. Suppression list first (needs the email, which is erased just after)
    INSERT INTO governance.marketing_suppression (email_hash)
    SELECT DISTINCT encode(sha256(convert_to(lower(trim(email)) || ':' || k, 'UTF8')), 'hex')
    FROM raw.customers WHERE customer_id = ANY(ids) AND email IS NOT NULL
    ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS n = ROW_COUNT;
    INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
    VALUES (req, 'governance.marketing_suppression', 'INSERT keyed hash', n, 'Art. 21 objection: never contact again');

    -- 1. Support tickets: no legal reason to keep them -> DELETE (by account AND by any text mentioning her)
    DELETE FROM raw.support_tickets
    WHERE customer_id = ANY(ids)
       OR coalesce(message, '') || coalesce(agent_notes, '') ~* 'camille\.rousseau@|12 48 93 27|14 rue paul bert';
    GET DIAGNOSTICS n = ROW_COUNT;
    INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
    VALUES (req, 'raw.support_tickets', 'DELETE', n, 'Art. 17.1: purpose ended, no retention obligation');

    -- 2. Marketing export: DELETE
    DELETE FROM raw.marketing_campaign_export
    WHERE customer_id = ANY(ids) OR lower(trim(email)) IN
          (SELECT lower(trim(email)) FROM raw.customers WHERE customer_id = ANY(ids) AND email IS NOT NULL);
    GET DIAGNOSTICS n = ROW_COUNT;
    INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
    VALUES (req, 'raw.marketing_campaign_export', 'DELETE', n, 'Art. 17.1 + art. 21: consent withdrawn');

    -- 3. Payments: amounts and dates are accounting records -> KEEP; card digits are not needed -> ANONYMISE
    UPDATE raw.payments SET card_last4 = NULL
    WHERE order_id IN (SELECT order_id FROM raw.orders WHERE customer_id = ANY(ids));
    GET DIAGNOSTICS n = ROW_COUNT;
    INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
    VALUES (req, 'raw.payments', 'ANONYMISE card_last4, KEEP amounts', n, 'Art. 17.3.b: accounting records kept 10 years (Code de commerce L123-22)');

    -- 4. Orders and order lines: KEEP (invoices), they hold no direct identifier once the customer row is anonymised
    SELECT count(*) INTO n FROM raw.orders WHERE customer_id = ANY(ids);
    INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
    VALUES (req, 'raw.orders', 'KEEP', n, 'Art. 17.3.b: accounting records kept 10 years (Code de commerce L123-22)');
    SELECT count(*) INTO n FROM raw.order_items WHERE order_id IN (SELECT order_id FROM raw.orders WHERE customer_id = ANY(ids));
    INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
    VALUES (req, 'raw.order_items', 'KEEP', n, 'Art. 17.3.b: accounting records kept 10 years (Code de commerce L123-22)');

    -- 5. Customer accounts: ANONYMISE (not delete, so the kept orders still point to a row).
    --    Only customer_id and country stay (country is needed for VAT on the kept invoices).
    UPDATE raw.customers
    SET first_name = NULL, last_name = NULL, email = NULL, phone = NULL, birth_date = NULL,
        address = NULL, city = NULL, postal_code = NULL, signup_date = NULL,
        marketing_consent = 'false', loyalty_tier = NULL
    WHERE customer_id = ANY(ids);
    GET DIAGNOSTICS n = ROW_COUNT;
    INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
    VALUES (req, 'raw.customers', 'ANONYMISE (all columns except id and country)', n, 'Art. 17.1; id + country kept only to link the invoices');

    -- 6. Analytics copies: customer rows are a derived copy -> DELETE; orders copy follows raw.orders -> KEEP
    DELETE FROM analytics.customers WHERE customer_id = ANY(ids::int[]);
    GET DIAGNOSTICS n = ROW_COUNT;
    INSERT INTO governance.erasure_log (request_id, table_name, action, rows_affected, legal_basis)
    VALUES (req, 'analytics.customers', 'DELETE', n, 'Art. 17.1: derived copy, no retention obligation');
END $$;

COMMIT;

-- ===== Verification (run after the commit) - every count must be 0 =====
SELECT 'customers with identity left' AS check, count(*) AS n FROM raw.customers
 WHERE customer_id IN ('10423', '11233') AND coalesce(first_name, last_name, email, phone, birth_date, address, city, postal_code) IS NOT NULL
UNION ALL SELECT 'tickets left', count(*) FROM raw.support_tickets
 WHERE customer_id IN ('10423', '11233') OR coalesce(message, '') || coalesce(agent_notes, '') ~* 'rousseau|12 48 93 27|paul bert'
UNION ALL SELECT 'marketing rows left', count(*) FROM raw.marketing_campaign_export
 WHERE customer_id IN ('10423', '11233') OR lower(email) LIKE 'camille.rousseau%'
UNION ALL SELECT 'card digits left', count(*) FROM raw.payments
 WHERE card_last4 IS NOT NULL AND order_id IN (SELECT order_id FROM raw.orders WHERE customer_id IN ('10423', '11233'))
UNION ALL SELECT 'analytics customers left', count(*) FROM analytics.customers WHERE customer_id IN (10423, 11233)
UNION ALL SELECT 'any table still holding her email', count(*) FROM (
   SELECT email FROM raw.customers UNION ALL SELECT email FROM raw.marketing_campaign_export
   UNION ALL SELECT email FROM analytics.customers) e WHERE lower(email) LIKE 'camille.rousseau%';

SELECT log_id, request_id, executed_at, executed_by, table_name, action, rows_affected, legal_basis
FROM governance.erasure_log WHERE request_id = 'DSAR-2026-014' ORDER BY log_id;
