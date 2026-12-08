Team, please ship cents safely as follows:

1. Do not rename or change the existing `amount` field: keep `amount` as EUR in the active v1.x contract.
2. Add a new optional `amount_cents` integer field in a backward-compatible v1.1.0 release.
3. Publish a migration guide mapping `amount_cents = round(amount EUR * 100)` and dual-run the two representations.
4. Record the migration date in the deprecation notice and give consumers at least 90 days to migrate.
5. Remove `amount` only in v2.0.0 after all consumers have migrated, consumers have approved the breaking change, and CI has passed.
