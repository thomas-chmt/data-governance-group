{% docs gross_revenue %}
**Gross revenue (EUR)** — total amount paid by the customer for an order, VAT included, shipping included, before refunds.
Owner: Head of Sales · Steward: Karim Benali · Status: approved (2026-11-10)
{% enddocs %}

{% docs net_revenue %}
**Net revenue (EUR)** — what ShopFast really keeps from an order: the amount paid minus refunds, without VAT.
Formula: `(gross_revenue_eur - refunded_eur) / 1.20`, rounded to 2 decimals. Shipping fees stay in. VAT is never included.
Example: order 700002, €217.38 paid, no refund → (217.38 − 0) / 1.20 = **€181.15**. Order 700053, €89.62 paid, €89.62 refunded → **€0.00**.
Owner: Paul Girard (Head of Finance) · Steward: Karim Benali · Status: approved (2026-11-25)
Sales commissions keep using amounts VAT included: they use `gross_revenue_eur - refunded_eur`, which is not called "net revenue".
{% enddocs %}

{% docs active_customer %}
**Active customer** — a customer account with at least one non-cancelled order in the last 12 months.
Rule: `count(distinct customer_id)` from orders where `status <> 'cancelled'` and `order_date` in the 12 months before the reference date.
Example: on 2026-11-25, **1,080** of the 1,233 accounts are active customers.
Owner: Paul Girard (Head of Finance) — company definition used in the board report, the annual accounts and every dashboard · Steward: Karim Benali · Status: approved (2026-11-25)
For a 6-month view, use the separate term *recently active customer* — never change this definition.
{% enddocs %}

{% docs recently_active_customer %}
**Recently active customer (6 months)** — a customer account with at least one non-cancelled order in the last 6 months.
Rule: same as active customer, with a 6-month window instead of 12. Used by Sales and Marketing for seasonal campaigns.
Example: on 2026-11-25, **775** accounts are recently active customers.
Owner: Sara Martin (Head of Sales) · Steward: Karim Benali · Status: approved (2026-11-25)
{% enddocs %}

{% docs churned_customer %}
**Churned customer** — a customer account that has ordered at least once in the past but has no non-cancelled order in the last 12 months.
Rule: `max(order_date)` of its non-cancelled orders is more than 12 months before the reference date. A customer is either active or churned once they have ordered; accounts that never ordered are neither.
Example: on 2026-11-25, **145** accounts are churned customers. This is the target of the churn-prediction model.
Owner: Sara Martin (Head of Sales) · Steward: Karim Benali · Status: approved (2026-11-25)
{% enddocs %}

{% docs customer %}
**Customer** — a customer account registered on ShopFast, identified by `customer_id`. One person may own several accounts (same email).
Rule: one row in `stg_customers` = one customer account, after removing exact duplicate rows. An account does not need to have ordered.
Example: on 2026-11-25 there are **1,233** customer accounts, of which **15** have never ordered.
Owner: Sara Martin (Head of Sales) · Steward: Karim Benali · Status: approved (2026-11-25)
Personal data: `customer_id` is a pseudonymous identifier, so it is classified *confidential*.
{% enddocs %}

{% docs order %}
**Order** — one purchase placed by a customer on the web shop, the mobile app or a marketplace, identified by `order_id`, whatever its status.
Rule: one row in `stg_orders` = one order; duplicate `order_id`s are removed (first occurrence kept). Cancelled orders are still orders but do not count for *active customer*.
Example: order 700002 was placed via mobile_app, shipped to BE, delivered, for €217.38. There are **5,200** orders in total.
Owner: Sara Martin (Head of Sales) · Steward: Karim Benali · Status: approved (2026-11-25)
{% enddocs %}
