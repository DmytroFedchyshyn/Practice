# Data Cloud source files

Invented data for phase 3 (D-49, D-50).

## `erp-stock-export.csv`

An ERP stock export as of 2026-11-25 06:00 UTC, the morning after the CRM snapshot `Stock_Level__c` was seeded. It
is loaded into Data Cloud through the File Upload connector.

| Column | Meaning |
|---|---|
| `stock_key` | Primary key: warehouse code and product code joined by a colon. Same value as `Stock_Level__c.Stock_Key__c` |
| `warehouse_code` | `Warehouse__c.Code__c` (`CEN`, `WST`) |
| `product_code` | `Product2.ProductCode` |
| `quantity_on_hand` | Units in the warehouse |
| `quantity_reserved` | Units allocated to orders not shipped yet |
| `quantity_available` | On hand minus reserved |
| `quantity_incoming` | Units on a purchase order not received yet; the CRM snapshot does not have this |
| `next_delivery_date` | When the incoming units are due; empty when nothing is incoming |
| `exported_at` | When the ERP wrote the file |

It differs from the CRM snapshot on purpose, so the agent's answer shows which source it used:

| Key | CRM snapshot (available) | ERP export (available) | Why |
|---|---|---|---|
| `CEN:DST-1001` Cordless Drill 18V | 210 | 198 | 12 shipped overnight |
| `CEN:DST-1003` Rotary Hammer SDS-Plus | 2 | 0 | two more reserved |
| `WST:DST-3001` Wood Screws 4x40 | 400 | 310 | 50 shipped, 40 reserved |

Four rows have incoming stock: `CEN:DST-2002` (40 due 2026-12-02), `CEN:DST-2003` (25 due 2026-12-05),
`WST:DST-1002` (20 due 2026-11-28) and `WST:DST-3002` (30 due 2026-11-30).

The help's rules for File Upload, which this file follows:

- CSV with a header row, under 100 MB.
- No newlines inside values.
- No empty values in the primary key column.

## `search-index-distributor-files.json`

The request body of the search index `Distributor_Files` (D-61), for `POST /ssot/search-index` of the Data 360 Connect
API: the PDF files attached to accounts, with the chunking and model the Agentforce Data Library chose for itself.

## `retriever-distributor-files.json`

The request body of the retriever `Distributor Files`, for `POST /ssot/machine-learning/retrievers`: a Custom SQL query
over that index, limited to the files of the account `Distributor Documents`, with title and page number.

## `calculated-insight-erp-stock-by-product.json`

The request body of the calculated insight `ERP_Stock_By_Product__cio` (D-64), for `POST /ssot/calculated-insights`:
one row per product with the ERP stock of all warehouses added up. `POST
/ssot/calculated-insights/ERP_Stock_By_Product__cio/actions/run` runs it; with the CLI give it a body file holding
`{}`, as `sf api request rest` sends no `POST` without one.

## `calculated-insight-partner-order-summary.json`, `calculated-insight-partner-return-summary.json`

The request bodies of the partner insights `Partner_Order_Summary__cio` and `Partner_Return_Summary__cio` (D-78), for
`POST /ssot/calculated-insights`: one row per partner account (`account_id__c`), from the activated orders and from the
return requests. They read the DMOs of `crm-streams/`, so create those first. A created insight is `ACTIVE` with no run;
start it with `POST /ssot/calculated-insights/{apiName}/actions/run` and `{}`.

Since D-87 both start `FROM ssot__Account__dlm` and group by its id, which the segment builder needs; they were
changed with `PATCH /ssot/calculated-insights/{apiName}` and the body `{"expression": …}`.

## `calculated-insight-partner-person-risk.json`

`Partner_Person_Risk__cio` (D-87): one row per unified person of the ruleset `PPL1` (`person_id__c`) linked to a
partner through a CRM account contact, with the partner's return requests and days since its last activated order.
It reads the identity resolution output, so the ruleset must have run.

## `segment-risky-partners.json`, `segment-risky-partner-people.json`

The segments of D-87 as `POST /ssot/segments` bodies, taken from `GET /ssot/segments/{apiName}` of the segments built
in the UI; `includeCriteria` is a JSON string. Not sent as they are. Publish a segment with
`POST /ssot/segments/{segment id}/actions/publish` and `{}`.

## `erp-stock-ingestion-schema.yaml`

The OpenAPI 3.0 schema uploaded to the Ingestion API connector (D-58): one object, `erp_stock_level`, with the same
nine fields as the CSV. Dates are `yyyy-MM-dd`, datetimes `yyyy-MM-dd'T'HH:mm:ss.SSS'Z'`. A field or object, once
uploaded, can never be removed, and field names must not contain `__`.

## `ingestion-api/`

Request bodies for `tools/ingestion-api-setup.sh` (`01`–`04`) and the payloads sent with `tools/ingest-erp-stock.sh`:

- `erp-stock-update-2026-12-13.json`: the first two rows sent, to see what a second source does to the DMO.
- `erp-stock-full-2026-12-14.json`: all 16 rows, the ERP's export of 2026-12-14 09:00 UTC, which makes the API the
  only source of `ERP_Stock_Level__dlm` (D-59). It is the CSV with two changes: `CEN:DST-1003` has 6 reserved and 2
  available (it agrees with the CRM again), and every delivery date is 16 days later (`CEN:DST-2002` due 2026-12-18).

## `crm-streams/`

Connect API request bodies that bring CRM orders, order lines and return requests into Data Cloud (D-76), sent in
order:

| File | Endpoint | Creates |
|---|---|---|
| `1-stream-order.json` | `POST /ssot/data-streams` | Stream `Order_Home`, DLO `Order_Home__dll` |
| `2-stream-order-item.json` | `POST /ssot/data-streams` | Stream `OrderItem_Home`, DLO `OrderItem_Home__dll` |
| `3-stream-return-request.json` | `POST /ssot/data-streams` | Stream `Return_Request_Home`, DLO `Return_Request_Home__dll` |
| `4-dmo-return-request.json` | `POST /ssot/data-model-objects` | Custom DMO `Return_Request__dlm` |
| `5-map-order.json` | `POST /ssot/data-model-object-mappings?dataspace=default` | `Order_Home__dll` → `ssot__SalesOrder__dlm` |
| `6-map-order-item.json` | same | `OrderItem_Home__dll` → `ssot__SalesOrderProduct__dlm` |
| `7-map-return-request.json` | same | `Return_Request_Home__dll` → `Return_Request__dlm` |

The streams use the org's CRM connection `SalesforceDotCom_Home`. Then run each stream once with
`POST /ssot/data-streams/{name}/actions/run` and the body `{}`.

