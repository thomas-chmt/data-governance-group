# ShopFast — Data Retention Policy (draft)

**Version:** 0.1 · **Owner:** Paul Girard (Head of Finance) for the policy, each data owner for their domain · **Approved by DPO on:** pending (submitted 1 Dec 2026) · **Review:** every 12 months

## 1. Purpose and scope
GDPR art. 5.1.e ("storage limitation") says personal data may be kept only as long as its purpose needs it. This policy sets, for each category of ShopFast data, how long it is kept, when the clock starts, and what happens at the end.
It covers the PostgreSQL database (schemas `raw`, `analytics`, `governance`), the dbt / DuckDB catalog, CSV exports and files on laptops, the helpdesk, the email-sending tool, logs and backups. Anonymised aggregates (k ≥ 5, Ex 3) are out of scope: they are no longer personal data.

## 2. Retention schedule
| Data category | Example tables | Retention period | Starts from | Legal or business reason | Action at the end (delete / anonymise / archive) |
|---|---|---|---|---|---|
| Customer account | raw.customers, analytics.customers | 3 years | Last activity of the customer (last order, login or contact) | Contract and customer relationship; CNIL guidance for prospects/customers: 3 years after the last contact | **Anonymise**: identity and contact columns set to NULL, `customer_id` + country kept while invoices exist (same as `erase_10423.sql`) |
| Orders & invoices | raw.orders, raw.order_items, raw.payments | 10 years (card digits: 13 months) | End of the financial year of the order | Accounting records: Code de commerce L123-22. Card data only for chargeback disputes (13 months, card scheme rules) | **Archive** to restricted storage for years 4–10 (finance role only), then **delete**; `card_last4` set to NULL after 13 months |
| Support tickets | raw.support_tickets | 3 years | Ticket closed | Handling complaints and possible disputes about the order | **Delete**. For statistics, only the Presidio-redacted text is kept, without `customer_id` |
| Marketing lists | raw.marketing_campaign_export, analytics.v_marketing_audience | Until consent is withdrawn, max. 3 years without contact | Consent date / last contact | Consent (art. 6.1.a); CNIL: 3 years after the last contact | **Delete**. The keyed hash of the email stays in `governance.marketing_suppression` as long as the objection applies |
| Analytics aggregates | dbt marts (fct_orders, dim_customers), DuckDB file | Same as their source rows; anonymised aggregates (k ≥ 5) without limit | Rebuilt at each `dbt build` | Derived data must never outlive its source | **Rebuild** after every purge (they follow the source automatically); aggregates with k ≥ 5 kept |
| Logs & backups | Database backups, PostgreSQL logs, `governance.erasure_log` | Backups 35 days · technical logs 6 months · erasure log 5 years | Backup / log date | Security and restore (art. 32); CNIL recommends 6 months for logs. The erasure log has no personal data and proves accountability (art. 5.2) | Backups and logs are **overwritten automatically**. Before any restore, the erasure log is replayed so erased people do not come back |

## 3. Legal hold
- **When:** a dispute or lawsuit, a tax or financial audit, a request from the police or a court, or a CNIL inspection that concerns the data.
- **Who decides:** the **DPO**, together with the legal team. Only they can place or lift a hold. A data owner can ask for one, but cannot decide alone.
- **How it is recorded:** one row in `governance.legal_hold` (hold id, scope = tables + filter, reason, decided by, start date, review date). It contains no personal data, only references such as an order or case number.
- **Effect:** the purge job reads `governance.legal_hold` first and skips the rows in scope. Skipped rows are written to the purge log as "SKIPPED – legal hold <id>". Holds are reviewed every 6 months and lifted as soon as the reason ends; normal retention then applies again.

## 4. Roles (RACI)
| Task | Owner (data owners: Sales, Finance) | DPO | Steward (Karim Benali) | Custodian (data engineering) |
|---|---|---|---|---|
| Define the retention periods | **A** | C | R | C |
| Approve the policy and every change | I | **A/R** | C | I |
| Run the monthly purge job | I | I | C | **A/R** |
| Check that the purge worked (counts, log, sample queries) | I | **A** | R | C |
| Place / lift a legal hold | C | **A/R** | I | I (applies it) |

## 5. Evidence
- `governance.purge_log` and `governance.erasure_log`: date, job, table, action, row count, legal basis. **No personal data.**
- A monthly check query (rows older than their period = 0), its result kept with the DPO's monthly report.
- The policy, the SQL purge job and the access tests live in Git: every change is reviewed in a pull request and dated.
- An annual review by the DPO, recorded in the RoPA (`ropa.csv`, column "retention_period").
