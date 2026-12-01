# Impact note: payments `amount` switches from euros to cents

1. **What breaks:** `source payments → stg_payments → fct_orders (refunded_eur, net_revenue_eur) → dim_customers (lifetime_net_revenue_eur)`: every refund becomes 100× too big, so net revenue turns strongly negative.
2. **Who to warn:** Sara Martin (Sales dashboard, owner of fct_orders / dim_customers), Paul Girard (Finance monthly revenue report, board figures) and the Data Science team (churn-prediction model, trained on lifetime revenue).
3. **Test to add:** `tests/assert_payment_amount_in_euros.sql` fails the build if any amount is ≤ 0 or > 5000 EUR (history max 1400.79), plus the CTP 2 GX checks (mean, median, 2 decimals).
4. **Who approves:** Paul Girard (Head of Finance), owner of `stg_payments`, signs the change in the data contract; Karim Benali (steward) reviews the pull request.
5. **How to ship it:** keep `amount` in euros in the export (or convert ÷ 100 in `stg_payments` in the same release), announce the date to the 3 owners above, and re-run `dbt build` before the first new file is loaded.
