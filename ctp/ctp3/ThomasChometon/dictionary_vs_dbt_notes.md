# Exercise 4: hand-written dictionary vs `export_dictionary.py`

**The same in both:** the 15 columns, their descriptions, the owner of each table, and the personal data: `customer_id` (confidential) and `card_last4` (restricted) are the only PII columns of orders and payments.

**In our heads (and in `data_dictionary_template.csv`) but not yet in the code:**
1. **Data type** (INTEGER, DATE, DECIMAL(12,2)…): dbt knows it in `catalog.json`, but the export does not include it.
2. **Unit / format:** it is only written in a few descriptions (e.g. `amount` "EUROS with 2 decimals, NOT cents"). It is not a separate, checkable field.
3. **Allowed values / range:** only some are code, as `accepted_values` tests (status, currency, payment_status). The range of `amount` (0.01–5000) is a single SQL test, and the ranges of `order_date` and `total_amount_eur` are not tested yet.
4. **Nullable:** only written as a `not_null` test on a few columns. `order_date` is nullable in practice, which is a known issue.
5. **Example value** and **source system:** not in the YAML at all.
6. **Classification of non-personal columns** ("internal"): the YAML only classifies PII columns.

**Next step:** move unit, nullable and source system into `meta` (e.g. `meta: {unit: EUR, nullable: false, source_system: psp_export}`) and add them to `export_dictionary.py`, so the dictionary is generated from the code and never drifts.
