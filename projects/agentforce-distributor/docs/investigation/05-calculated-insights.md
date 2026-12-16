# Calculated insights

Research for D-64, 2026-12-16.

## What the org has

- No calculated insights. Data Cloud holds the ERP stock (16 rows), 4 accounts and the files; **orders, order lines,
  returns and contacts are not there**, so an insight about partners needs new CRM data streams first.
- Developer Edition allows 10 calculated insights and **ignores their schedules**, so a run is started by hand.

## Rules that shape the SQL

- At least one measure (a field inside an aggregation); every other selected field is a dimension and must be in
  `GROUP BY`. At most 10 dimensions and 50 measures.
- **A measure is a number.** The next delivery date and the export time of the ERP rows cannot be measures, so they
  stay out; the agent reads them from the DMO with `check_erp_stock`.
- A `CASE` around an aggregate gives a non-aggregatable measure, which can only be read with all dimensions. A `CASE`
  inside `SUM` does not have that limit, so empty warehouses are counted as `SUM(CASE WHEN ... THEN 1 ELSE 0 END)`.
- Currency is not supported in Data 360 SQL insights: the partner insight needs its amounts as numbers.
- No threshold for "low stock" in the insight: that is a rule for whoever reads it.

## `ERP_Stock_By_Product__cio`

Dimension `product_code__c`; measures `on_hand__c`, `reserved__c`, `available__c`, `incoming__c`,
`warehouse_count__c`, `empty_warehouse_count__c`. Body: `data/data-cloud/calculated-insight-erp-stock-by-product.json`.

The same SQL run as a plain query (`POST /ssot/query-sql`) gives 8 rows, equal to a separate sum over the 16 source
rows. DST-2002 has none available in both warehouses and 40 incoming; DST-1002, DST-2003 and DST-3002 have one empty
warehouse each.

To find out when creating it: the API spec is not clear about two things. It says the API name must end in `__cio`,
while its example has no suffix; and it lists `publishScheduleStartDateTime` as required, while the field's own text
asks for it only with a schedule. The body has the suffix and no start time.

## Sources

- Salesforce Help: SQL Rules for Calculated Insights; Data Types for Insights SQL; Create a Calculated Insight with
  SQL; Developer Edition Limits and Guidelines for Data 360; Data 360 Limits and Guidelines
- Data 360 Connect API spec, `cdp-connect-api-Swagger.yaml` (paths `/ssot/calculated-insights*`)
