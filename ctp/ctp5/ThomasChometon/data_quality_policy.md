# ShopFast — Data Quality Policy

**Version** 1.0 · **Owner** Chief Data Officer · **Review** every 12 months

## 1. Purpose
ShopFast data must be accurate, protected and usable for finance, sales and customer operations. The cents incident showed that undocumented unit changes can publish incorrect data and harm downstream decisions.

## 2. Scope
This policy applies to Gold and production reporting datasets; in year 1, that means the ShopFast payments, customers and orders models plus dashboards that use them. Bronze and exploration data are excluded unless promoted to Gold.

## 3. Principles
- Every Gold dataset has a named owner and steward.
- Data is tested before use and quarantined when quality rules fail.
- Contract changes are versioned and consumer impacts are approved before release.
- Personal data is classified, minimized and protected according to purpose.
- Data quality failures are measured, owned and resolved within agreed deadlines.

## 4. Standards
| Dimension | Standard | Threshold |
|---|---|---|
| Completeness | Mandatory fields are populated | At least 99% for Gold datasets |
| Uniqueness | Primary keys are unique | 100% |
| Validity | Allowed values, units and ranges are respected | At least 99% |
| Timeliness | Gold deliveries meet the published schedule | At least 95% on time |

## 5. RACI
| Activity | Data Owner | Data Steward | Custodian | Data Council |
|---|---|---|---|---|
| Set quality thresholds | A | R | C | I |
| Monitor tests and KPIs | A | R | R | I |
| Fix invalid data | C | A | R | I |
| Approve breaking contract changes | C | C | R | A |
| Approve exceptions | C | R | C | A |

**R** performs; **A** accountable; **C** consulted; **I** informed.

## 6. Incident handling
Critical customer, revenue or privacy impact is SEV-1; material single-report impact is SEV-2; isolated, reversible errors are SEV-3. Escalate SEV-1 immediately to the owner and CDO, SEV-2 within 30 minutes, and SEV-3 in the normal daily review. See the CTP 2 severity and impact rules.

## 7. Procedures
Implement and evidence these standards through the CTP 2 quality rules, CTP 3 catalog and lineage, CTP 4 access tests and retention runbooks, and CTP 5 data contracts. Every exception requires an owner, rationale, expiry date and consumer approval.
