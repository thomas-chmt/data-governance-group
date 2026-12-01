-- CTP 3 - Exercise 2: the test that would have caught the cents incident.
-- A payment amount is in EUROS with 2 decimals: history goes from 13.70 to 1400.79 EUR.
-- Any amount <= 0 or above 5000 EUR (e.g. 7879 = 78.79 EUR sent in cents) fails the build.
select payment_id, order_id, amount
from {{ ref('stg_payments') }}
where amount <= 0 or amount > 5000
