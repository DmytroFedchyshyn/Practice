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

### Created and run (2026-12-16 and 2026-12-18)

- `POST /ssot/calculated-insights` accepted the body at once: the API name with `__cio`, `NotScheduled` and no start
  time. The answer listed the dimension and the six measures, all `AGGREGATABLE`, with `queryDialect: ANSI_SQL`.
- The answer shows `<=` as `&lt;=`; that is only how the text comes back: the empty warehouses are counted right.
- Status went from `PROCESSING` to `ACTIVE` in about 20 seconds. **An active insight is not run**: its table stayed
  empty and `lastRunStatus` null for 45 hours.
- **`sf api request rest` sends no `POST` without a body**: `actions/run` without `-b` answered nothing useful and
  ran nothing; it wants a body even where the endpoint takes none. With `-b` pointing to a file holding `{}` it answered
  `success: true` with a `runId`.
- The run went `PENDING` → `PROCESSING` → `SUCCESS` in about 2½ minutes. The insight is a table, `ERP_Stock_By_Product__cio`,
  that SQL reads like a DMO; its 8 rows equal the plain query.
- The Query API for insights works too:
  `GET /ssot/insight/calculated-insights/ERP_Stock_By_Product__cio?dimensions=product_code__c&measures=available__c,incoming__c&filters=[product_code__c=DST-2002]`.
- Products with an empty warehouse, by what is left: DST-2002 (0, 40 incoming), DST-2003 (20), DST-3002 (35),
  DST-1002 (120).

## The agent reads the insight (2026-12-18)

- `ErpStockInsightSelector` reads the insight with `sfsqlquery`, like `ErpStockSelector` reads the DMO; `LowStockService`
  applies the rule of D-65 and takes the product names from `Product2`; `ListLowStockAction` gives the agent one line
  per product. Unit tests mock the insight's rows with `sfsqlquery.SqlTester` (`ErpStockInsightMocks`).
- `sf project deploy validate` with all local tests: 89 passed; coverage 100 % for the selector and the action, 91 % for
  the service (its `catch` is not reachable from a unit test, as with the DMO).
- Deployed the same day (7 classes, `Distributor_Agent_Access` changed, 89 tests). **The agent user reads the insight
  through the same data space and permissions as the DMO**: nothing had to be added.

Live preview of the script, as the agent user:

| Question | First script | After the instruction fix |
|---|---|---|
| Which products are running out? | `list_low_stock`, 5 products, right | the same, now with the reason for each |
| Running out, counting fewer than 10 (Ukrainian) | threshold 10; listed 20, 35 and 120 without saying why | threshold 9; says the three are listed for an empty warehouse |
| When is the torque wrench back? | `check_erp_stock`: 40 to CEN on 18 December | – |
| Anything below 200 units? | **`check_product_stock` with "200"**: matched the name "40-200 Nm", answer wrong | `list_low_stock` with 199: the 5 products under 200 |
| Units of DST-1003 to order now | – | `check_product_stock`: 17 (2 + 15), unchanged |

- The fix is in the Stock instructions: questions about "fewer than N units" go to `list_low_stock`, never to
  `check_product_stock`; "fewer than 10" is 9 and "10 or fewer" is 10; each product is read out with its reason.
- `check_product_stock` matches a name by substring, so a number can find a product whose name holds it.
- After a Ukrainian question in the same session, the English question "Is anything below 200 units?" was answered
  in Ukrainian. On 2026-12-16 a switch the other way worked; not looked into further.

Published as agent version 8 and activated the same day; the org's script equals the repository's. Asked as the
published agent: running out (5 products, with reasons), technical data of DST-3002 (45 Nm, spec sheet) and stock of
DST-1003 (17) were right. For "which products have fewer than 30 units" (Ukrainian) the model **filtered the action's
list by itself**: it kept the three under 30 and said DST-3002 (35) was left out, where the preview of the file had
listed every product with its reason. Both read the question sensibly; the rule of D-65 is applied by the action, and
the model may narrow it to what the partner asked.

## Keeping the insight fresh (OQ-6, 2026-12-18)

Chosen by the owner: a scheduled Apex job instead of the insight's own schedule, which this org ignores.

- Apex can start a run: `ConnectApi.CdpCalculatedInsight.runCalculatedInsight(apiName)` (Apex reference,
  ConnectApi.CdpCalculatedInsight). `RefreshCalculatedInsightsJob` (Schedulable) starts every insight in its list,
  each on its own, and logs a failure instead of stopping. Its `Runner` interface keeps Data Cloud out of unit tests.
- `scripts/apex/schedule-insight-refresh.apex` schedules it hourly at minute 5 and does nothing if it is scheduled
  already. ERP rows reach the DMO about 3 minutes after a send, so the insight lags the ERP by up to an hour.
- Validated with all local tests (91); 86 % of the job is covered, the two lines that call ConnectApi are not.
- Deployed on 2026-12-18 (2 classes, 91 tests) and scheduled by the script as the admin: job `Refresh calculated
  insights`, `0 5 * * * ?`, state `WAITING`, first run due 13:05 UTC.
- **First scheduled run:** the job fired at 13:17:58, 13 minutes late (Developer Edition queues scheduled Apex), and
  started the insight 14 seconds later: `PENDING` 13:18:12, `PROCESSING` 13:19:12, `SUCCESS` 13:20:44, 8 rows equal to
  the query. The insight ran although its source had not changed since the last run.
- The job's `AsyncApexJob` row stays `Queued` between runs: a scheduled job keeps one row for its next run; read
  `CronTrigger.PreviousFireTime` and `TimesTriggered` to see that it fired.
- **A scheduled class blocks every deploy that includes it.** A validate of the whole classes folder failed with
  "This schedulable class has jobs pending or in progress" (reported on another class), and the job class alone with
  "This Apex class has asynchronous Apex jobs ... pending or in progress". `tools/deploy-build.sh` deploys the whole
  build folder, so every full deploy would fail. The org had `DeploymentSettings.doesSkipAsyncApexValidation` set to
  `false`; the Metadata API reference gives `true` as the default. Set to `true` on 2026-12-18 by deploying the
  settings file from a scratch project (the Setup page is Deployment Settings, "Allow deployments of components when
  corresponding Apex jobs are pending or in progress"). After that the whole folder validated with the job scheduled:
  66 classes, 102 tests. The risk the reference names: a deploy of a class that a running job is using.
- The setting is kept in the repository: `force-app/distributor/settings/Deployment.settings-meta.xml`. The kit's
  `.forceignore` ignores every `settings/` folder, so the file is un-ignored by its exact path, as the kit already
  does for a profile the build owns; a validate then lists it (`Unchanged Settings Deployment`).
- Considered and not chosen: a run at the end of `tools/ingest-erp-stock.sh` (covers only that script), and a Data
  Cloud-triggered flow on the DMO (fires once per changed row; Developer Edition support unchecked).

## Orders and returns in Data Cloud (D-76, 2026-12-18)

The partner insight needs orders, order lines and return requests, which were only in the CRM.

- **Before:** none of the three had a data stream (the setup's 17 `<Object>_Home` streams do not include them); the
  Data Cloud Salesforce Connector permission set already read `Order` and `Return_Request__c` with every field needed
  (order lines follow the order). The standard DMOs `ssot__SalesOrder__dlm` and `ssot__SalesOrderProduct__dlm` existed,
  empty and with no category yet.
- **Fields:** `POST /ssot/connections/{id}/objects/{object}/fields` with the body `{}` lists what the CRM connector
  offers (Order 61 fields, OrderItem 21, `Return_Request__c` 22), with types; read-only.
- **Streams:** `POST /ssot/data-streams` with `datastreamType` `SFDC`, connector `SalesforceDotCom` /
  `SalesforceDotCom_Home`, the source object and the fields, shaped after `GET /ssot/data-streams/Account_Home`. The
  spec has no CRM example. The first try failed with "duplicate targetFieldName Id": for a CRM stream `mappings` must
  stay empty, the connector maps source fields to DLO fields by itself. Custom fields become `Account_c` in the DLO
  (`Account_c__c` in the mapping). Each stream added system fields (`KQ_Id`, `DataSource`, `SfdcOrganizationId`, ...).
- **Mapping:** the field pairs are the documented standard ones (Order DLO Mappings, OrderItem DLO Mappings), for
  example `AccountId` → `BillToAccountId`, `Status` → `SalesOrderStatusId`, `Quantity` → `OrderedQuantity`. The custom
  DMO `Return_Request__dlm` came from `POST /ssot/data-model-objects`; the three mappings from
  `POST /ssot/data-model-object-mappings?dataspace=default`, which again added the system fields.
- **First run:** created streams are `ACTIVE` with no run; `POST /ssot/data-streams/{name}/actions/run` with `{}`
  queued them. They stayed `PENDING` 6 to 10 minutes. The stream counters said 19 and 4 rows, the DMOs hold 18 orders,
  36 lines and 3 returns, the same as the CRM, with the same totals per partner. A SQL join of lines to orders works.
- **Data:** every partner had 5 activated orders, one draft and one return, and all last orders were dated 2026-11-23,
  so a partner insight on that seed data would give three nearly equal rows.
- **Reseed (D-77):** `SeedData` now adds 15 delivered history orders and 3 returns. Activated orders, amount and
  returns: Borealis 13, 16 093.05, 2; Kestrel 7, 6 940.75, 3; Marlow and Finch 10, 38 851.15, 1; every last order is
  dated the day before the seed. The seed deletes and recreates every order and return; after one run of the three
  streams the DMOs held exactly the new 33 orders, 66 lines and 6 returns: the CRM connector carries deletes.

## Partner insights (D-78, 2026-12-18)

- **First design:** one insight with the returns grouped per order in a subquery and joined to the activated orders,
  `MIN(DATEDIFF('day', OrderStartDate, CURRENT_DATE))` for the days since the last order. Run as a plain query
  (`POST /ssot/query-sql`) it gave exactly the CRM's numbers.
- **Refused on create:** `POST /ssot/calculated-insights` answered `ENTITY_SAVE_ERROR` with "no viable alternative at
  input 'MIN(DATEDIFF('day', ...", "Invalid Attribute name return_count, name must be ended with __c" and "Remaining
  text are not considered the same sql query". Nothing was created. The API's `expression` is the ANSI SQL of the
  legacy dialect, not Data 360 SQL that `/ssot/query-sql` speaks: a plain query passing proves nothing about an
  insight. Legacy SQL allows `FROM <DMO> JOIN <DMO>`, no subquery, and Spark functions: `DATEDIFF(end, start)`,
  `CURRENT_DATE()`.
- **Two insights:** a direct join of returns to orders would count an order with two returns twice, amount included,
  so returns got their own insight. Both were accepted at once; every measure is `Number`, the dimension
  `account_id__c` is `Text`. They were `ACTIVE` with no run until `.../actions/run`; both runs took about 2 minutes.
- **Result, read with `GET /ssot/insight/calculated-insights/{name}`, equal to the CRM:**

  | Partner | Orders | Amount | Average | Returns | Approved / rejected / open |
  |---|---|---|---|---|---|
  | Borealis Hardware | 13 | 16 093.05 | 1 237.93 | 2 | 1 / 0 / 1 |
  | Kestrel Supply Co | 7 | 6 940.75 | 991.54 | 3 | 1 / 1 / 1 |
  | Marlow and Finch Trading | 10 | 38 851.15 | 3 885.12 | 1 | 0 / 1 / 0 |

- **Open:** `days_since_last_order__c` is 2 for every partner, run at 21:21 UTC on 2026-12-18 with the last orders
  dated 2026-12-17; the plain query gave 1. The insight's `CURRENT_DATE()` may be later than the UTC date; to be
  checked on a run earlier in the UTC day before an agent relies on the exact number.

## `get_partner_summary` (2026-12-18)

- **Read:** `PartnerInsightSelector` joins the two insights in one Data Cloud SQL query
  (`Partner_Order_Summary__cio o LEFT JOIN Partner_Return_Summary__cio r ON r.account_id__c = o.account_id__c`) with
  the session's accounts as parameters, so one `SqlTester` mock serves a test. Insights can be joined in a plain query
  although an insight's own SQL could not take a subquery.
- **Tests:** without a mock, `sfsqlquery` in a test returned no error, so the "insight unavailable" path is tested
  with a mocked row whose account is not an ID.
- **Live preview as Kestrel:** the figures, the return rate (43 per 100) and the order status were right. Asked "how
  many orders does Borealis Hardware have", the agent first answered with Kestrel's figures as Borealis's. No other
  partner's data can leave the action, but the answer misled. A line in the `orders` subagent ("both actions read only
  the partner's own account… never present the partner's figures as another company's") changed it to "your account
  has 7 activated orders" and, for Marlow and Finch, "I can only show order information for your own account". Agent
  tests should keep these questions.
- **Publish refused:** the script in the working tree also held the messenger gateway's unfinished
  `get_partner_profile`, whose class was not deployed; `sf agent publish authoring-bundle` failed validation and
  created no version. Version 9 stays active until the two changes are published together.
- **Where the code is:** the classes, the permission set and the refresh job landed in the gateway work's commit
  `df1add3`, and the action in the script in `395eead`, both made while the two sessions shared the working tree.

## Sources

- Salesforce Help: SQL Rules for Calculated Insights; Use SQL to Create Insights (legacy); Legacy SQL Functions for
  Insights; Data Types for Insights SQL; Create a Calculated Insight with
  SQL; Developer Edition Limits and Guidelines for Data 360; Data 360 Limits and Guidelines
- Data 360 Connect API spec, `cdp-connect-api-Swagger.yaml` (paths `/ssot/calculated-insights*`, `/ssot/data-streams*`,
  `/ssot/data-model-objects*`, `/ssot/data-model-object-mappings*`, `/ssot/connections/{id}/objects/{object}/fields`)
- Data 360 DMO and Mapping Guide: Order DLO Mappings, OrderItem DLO Mappings, Sales Order DMO
