# Erasure runbook — request DSAR-2026-014 (Camille Rousseau)

**Received:** Tue 1 Dec 2026, 08:12 (email to privacy@shopfast.example)
**Deadline:** one month from receipt (GDPR art. 12.3) → **Fri 1 Jan 2027**
**Owner of the decision:** Sara Martin (Head of Sales, owner of the customer domain)   **DPO informed on:** 1 Dec 2026   **Executed by (custodian):** Thomas Chometon (data engineer)
**Steward (inventory):** Karim Benali · **Identity check:** the request comes from the email address registered on both accounts.

## 1. Identify the person (all accounts!)
| System / table | How we searched | IDs found |
|---|---|---|
| raw.customers | `customer_id = '10423'`, then the same email (`lower(email) = 'camille.rousseau@orange.fr'`), same phone and same first + last name, case-insensitive | **10423** and **11233** (2nd account: same email, phone, birth date and address; name typed `camille ROUSSEAU`) |
| raw.orders | `customer_id IN ('10423','11233')` | 9 orders (7 + 2) |
| raw.support_tickets | `customer_id IN (...)` **and** a text search for her email, phone and street in `message` / `agent_notes` | tickets 30421, 30422 (both on 10423; no ticket mentions her under another account) |
| raw.marketing_campaign_export | `customer_id IN (...)` or same email | 1 row (10423, campaign spring_2026) |

## 2. Inventory of her data (lineage from CTP 3 + inventory from the CM 2 lab)
| Where | What | Action: DELETE / ANONYMISE / KEEP | Legal reason if kept | Rows |
|---|---|---|---|---|
| raw.customers | Identity, contact, birth date, address, consent, tier (2 accounts) | **ANONYMISE**: every column set to NULL except `customer_id` and `country`; consent set to false | `customer_id` + country kept only so the kept invoices still point to a row (VAT by country) | 2 |
| raw.orders | 9 orders: date, status, amount | **KEEP** | Accounting records: 10 years (Code de commerce L123-22, GDPR art. 17.3.b). No direct identifier once the customer row is anonymised | 9 |
| raw.order_items | 15 order lines | **KEEP** | Same as orders (invoice detail) | 15 |
| raw.payments | 9 payments: amount, date, method, card last 4 digits | **KEEP** amounts/dates · **ANONYMISE** `card_last4` | Amounts are accounting records (10 years); card digits are not needed for accounting | 9 |
| raw.support_tickets | 2 tickets with her name, email, phone, address and birth date | **DELETE** | — (no obligation; the erasure request itself is evidenced by this runbook + the log) | 2 |
| raw.marketing_campaign_export | Email, first name, tier | **DELETE** + keyed hash of the email added to `governance.marketing_suppression` so a future import never re-adds her | Suppression list: art. 21 objection must be respected in the future (keyed hash, not the email) | 1 |
| analytics.* / dbt DuckDB file | `analytics.customers` (copy of the 2 accounts), `analytics.orders` (copy of the orders); DuckDB `stg_customers`, `dim_customers` (CTP 3) | `analytics.customers` **DELETE** · `analytics.orders` **KEEP** (copy of kept data) · DuckDB: **rebuild** with `dbt build` once the source files are cleaned | Same as orders for the orders copy | 2 + 9 |
| CSV files, exports, OpenRefine projects | `shopfast-kit/data/customers.csv`, `orders.csv`, `support_tickets.csv`, `marketing_campaign_export.csv`; CTP 2 `customers_clean.csv` + OpenRefine project; CTP 4 `pii_findings*.csv` (her name, email and phone in clear), `support_tickets_redacted.csv` (her 2 tickets, text already redacted) | **DELETE** her rows from every file and the OpenRefine project; delete `pii_findings*.csv` once the exercise is graded | — | **Pending — custodian, before 15 Dec 2026** |
| Backups and logs | PostgreSQL backups (35-day rotation), DB logs, email tool (marketing platform) | Backups: **not edited**; they expire after 35 days, and if one is restored the erasure script is re-applied before use (rule recorded in the retention policy). Email tool: unsubscribe her address. DB logs: no statement logging of data, nothing to delete | Backups are kept for security (art. 32); they are not used for any other purpose | Pending: email tool unsubscribe by Marketing, 2 Dec 2026 |

## 3. Execution (SQL file name, date, who)
- **File:** `erase_10423.sql`: one transaction (`BEGIN … COMMIT`) that handles both accounts and writes one line per action in `governance.erasure_log`.
- **Log content:** request number, table, action, row count, legal basis, timestamp, executing user. **No personal data** (no name, no email, no customer_id).
- **Run on:** 1 Dec 2026 by Thomas Chometon (custodian), `docker exec -i shopfast-db psql -v ON_ERROR_STOP=1 -U shopfast_admin -d shopfast < erase_10423.sql`
- **Log (8 lines, DSAR-2026-014):** marketing_suppression INSERT 1 · support_tickets DELETE 2 · marketing_campaign_export DELETE 1 · payments ANONYMISE card_last4 9 · orders KEEP 9 · order_items KEEP 15 · customers ANONYMISE 2 · analytics.customers DELETE 2. Full output: `erase_10423_output.txt`.

## 4. Verification (queries proving nothing is left, Presidio re-scan)
The verification block at the end of `erase_10423.sql` returned **0 for each check**:
| Check | Result |
|---|---|
| Customer rows of 10423 / 11233 that still hold a name, email, phone, birth date, address, city or postal code | 0 |
| Tickets on her accounts, or mentioning "rousseau", her phone or her street, in any ticket | 0 |
| Marketing export rows (by id or email) | 0 |
| Payments of her orders with card digits | 0 |
| `analytics.customers` rows | 0 |
| Her email in raw.customers, marketing export or analytics.customers | 0 |

- **Presidio re-scan:** `python presidio_scan.py --db 10423` and `--db 11233` → 0 tickets, 0 PII findings: "CLEAN - no PII left".
- **Access tests** re-run after the erasure: all 9 pass (`test_access.py`).

## 5. Answer to the customer (5 lines: what was deleted, what is kept and why, until when)
> Dear Ms Rousseau, we have handled your request of 1 December 2026 (ref. DSAR-2026-014) for **both** of your ShopFast accounts.
> We deleted your identity, contact details, date of birth and address, your 2 customer-service messages, your marketing data and your card digits; you will receive no more promotional emails.
> We must keep the 9 invoices of your orders (date, products, amounts) for 10 years under French accounting law (until 2036 at the latest); they are no longer linked to your name and are used for accounting only.
> Copies in our working files are being deleted and will be gone by 15 December 2026; our backups are overwritten automatically within 35 days.
> You can contact our Data Protection Officer at privacy@shopfast.example, and you have the right to complain to the CNIL (www.cnil.fr).
