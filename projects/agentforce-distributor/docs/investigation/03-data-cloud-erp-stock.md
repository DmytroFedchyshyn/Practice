# Research: the ERP stock feed in Data Cloud (checked 2026-11-25)

Phase 3, first part (D-49): a CSV that imitates an ERP stock export goes into Data Cloud, is mapped to a data model
object, and the agent answers stock questions from it beside the CRM snapshot `Stock_Level__c` (D-5).

## What the org has

Read-only checks on `agentforce-dev`:

- The objects `DataStream`, `DataLakeObjectInstance` and `MarketSegment` exist, and so do the CDP and Data Cloud
  permission sets.
- There were no data streams, data lake objects or segments, and no `DataStreamDefinition` metadata.
- The admin user has the **Data Cloud Architect** permission set (`GenieAdmin`), which grants Create on
  `DataStream`.
- **Correction:** these checks do not prove that Data Cloud is set up. The instance was not provisioned until
  Setup → Data Cloud Setup → Home → Get Started was run (see the pitfalls).

## Getting the CSV in

| Option | How it works | Fits a practice org because | Against it |
|---|---|---|---|
| **File Upload connector** | Data Streams → New → File Upload; pick a category and a primary key; re-uploading the file updates the stream | Nothing outside the org; a few clicks | Manual; the beta announcement said such streams cannot be scheduled or refreshed and suit small one-time loads |
| **Ingestion API** | A connector with a schema; a script pushes records over REST (streaming or bulk) | Closest to a real ERP integration; scriptable and repeatable | Needs an app and an OAuth flow to authenticate the script; more setup |
| **Amazon S3 / Google Cloud Storage / Azure / SFTP** | A connector to a bucket or server; the stream reads files on a schedule | A real file-drop pattern | Needs an outside account and credentials kept out of the repository |

The help's File Upload rules:

- CSV only, under 100 MB, with a header row.
- No newlines inside values.
- No null values in the primary key column, or no records load.
- Needs Data Cloud Architect.
- A File Upload stream installed into another org through a data kit can be left inactive.

## Permissions

- **Data Cloud Architect** covers the whole Data 360 setup area: data streams, mapping, identity resolution and
  insights. The connector docs name it as the permission for creating a connection.
- Data streams belong to a data space. A Trailhead module says the default data space must be enabled for the
  architect user.
- **The agent user will need access to the DMO** before an action can read it. Community threads report empty
  results, with no error, when the running user lacks access to the DMO or its fields. See the next section.

## Agent user access to the DMO (2026-12-12)

What the Salesforce Help says:

- **Two layers.** A user reads Data 360 objects through a permission set that is associated with a data space,
  and through a data governance policy. The org starts with an **Allow All** policy, which "grants users access
  to all objects in their assigned data spaces using permission sets" (Assign Data Access).
- **Default data space.** When Data Cloud is enabled, `default` is associated with the standard Data Cloud
  permission sets, except Data Cloud Architect. Other permission sets, custom ones included, are associated by
  hand: Setup → Permission Sets → the set → Apps → **Data Cloud Data Space Management** → Data Spaces → Edit
  (Associate a Permission Set with a Data Space).
- **Custom permission sets.** The docs recommend cloning a standard Data Cloud set, because "some Data Cloud
  features can't be accessed with permission sets created from scratch". A set made from scratch must be
  associated with a data space by hand (Custom Permission Sets in Data Cloud).
- **Agents.** The Knowledge troubleshooting article for Agentforce data libraries asks for the same thing: give the
  agent's permission set the data space under Data Cloud Data Space Management.

What the org has:

- The agent user has the Einstein Agent User profile and seven permission sets, none of them a Data Cloud set.
  Our own set `Distributor_Agent_Access` uses the Einstein Agent user license.
- The standard **Data Cloud User** set (`GenieUserEnhancedSecurity`) needs the **Data Cloud** permission set
  license; the org has 200,000 of them, 2 used.
- No permission set is associated with a data space through `SetupEntityAccess`, and `ObjectPermissions` has no
  rows for `ERP_Stock_Level__dlm`: the association is not stored as ordinary object permissions.

Two ways to give the access:

| Option | What changes | For it | Against it |
|---|---|---|---|
| A. Assign **Data Cloud User** to the agent user | One assignment; the Data Cloud license is added with it | `default` is already associated; the documented path | More than read access to one DMO; not known whether the Einstein Agent user license accepts the Data Cloud license |
| B. Associate `default` with **`Distributor_Agent_Access`** | One setting on our own set | Least privilege, our own set | The docs warn some features need a cloned set; not known whether the section shows for an Einstein Agent licence set, or whether it is kept in the set's metadata |

Still unknown: whether a set made from scratch is enough for Flow Get Records and `CdpQuery`. Only a run as the
agent user answers that, so the first Flow action is also the access test.

### Experiment: access tested in the org (2026-12-12)

The flow `Get_ERP_Stock` (autolaunched, User Context, Get Records on `ERP_Stock_Level__dlm` filtered by
`product_code__c`) is run in Flow Builder Debug with `productCode` = `DST-2002`, as the admin and, through **Run
automation as another user**, as the agent user. One access change at a time, undone before the next.

Building the flow showed two things the docs do not say:

- A **Record variable** cannot use a DMO in Flow Builder: the New Resource object list offers only CRM objects. The
  DMO appears in **Get Records** after **Data Source** is switched from Salesforce Object to **Data Cloud Object**,
  which also asks for a **Data Space**. The saved metadata keeps `<object>ERP_Stock_Level__dlm</object>` and no
  data space. A metadata-only flow with a DMO record variable passes `deploy validate`, so the limit is in the
  builder, not the metadata.
- Flow Builder shows the DMO's category as **Related**; the Data Cloud API calls it `OTHER`.

| Step | Run as | Access change | Result |
|---|---|---|---|
| 0 | Admin | none | Records found |
| 1 | Agent user | none | **Error**, not an empty result: `sObject type 'ERP_Stock_Level__dlm' is not supported` |
| 2 | Agent user | B: `default` ticked on `Distributor_Agent_Access` (Data Cloud Data Space Management) | Records found |
| 3 | Agent user | B undone | Error again, same message |

Option B works, and its open questions are answered: the **Data Cloud Data Space Management** section is there
for a permission set on the Einstein Agent user license, and the association is kept in the set's metadata. A
retrieve after step 2 showed a `dataspaceScopes` block with `dataspaceScope` = `default`, `dataAccessLevel` =
`ALL`, `objectAccessLevel` = `BY_POLICY` and every view and customize flag `false`: data access through the Allow
All policy, no Data Cloud setup features. So the access can live in the repository and be deployed.

**Scope of option B.** It is not least privilege. With the org's Allow All policy, a data space on a permission
set opens every object in that space, so B gives the agent read access to all of `default`, not only
`ERP_Stock_Level__dlm`.

**What Salesforce intends (Configure Service Agent Access).** An agent user that Salesforce creates gets the
permission set group `AgentforceServiceAgentUserPsg` (Agentforce Service Agent User, **Data Cloud User**, Prompt
Template User) and the Data Cloud permission set license. So the Einstein Agent license does take the Data Cloud
license, and the standard setup gives every service agent the whole `default` space. Our agent user was set up
by hand (phase 2) and has no such group, which is why it could not read the DMO.

**Narrowing to one object.** Data governance policies decide object access (`objectAccessLevel` = `BY_POLICY`).
While Allow All is active, granular allow policies have no effect and only deny policies are enforced (Trailhead,
data governance strategies). So the choices are deny policies for what the agent must not read, or replacing
Allow All with granular allow policies for everyone. Whether this Developer Edition has the policies is not
checked yet.

**Not the cause:** the flow reads the right object. `__dlm` is a data model object; a lake object would be
`__dll`. The Summer '23 release note on Get Records asks for "Read object permissions for the data model
object", but no permission set in the org has `ObjectPermissions` rows for a DMO: access now goes through data
spaces and policies.

**Data governance in this org (checked 2026-12-12).** Data Cloud → Data Governance → Policies lists one active
policy, **All Data Access Ruleset** (Data Access, Internal User, created by Automated Process). In metadata it is
`PolicyRuleDefinition` `AllDataAccessRule` in the set `AllDataAccessRuleset`: effect `Permit`, action `TupleRead`,
any principal, any resource of type OBJECT or FIELD. The page shows "To access all features, contact your
Salesforce account executive to upgrade your license", yet **New** works: a Data Access policy can protect an
Object, Field or Record, allow or deny, scoped to data spaces, with resource conditions on **Tag** or
**Classification** and principal conditions on **Assigned Permission**. So narrowing is possible here, by tagging
objects and writing deny (or, without Allow All, allow) rules for a custom permission. Not built yet (D-53); the
builder was opened and closed without saving.

Also seen in Setup: the DMO field `KQ_stock_key__c` is labelled **Key Qualifier stock_key**.

Step 1 disproves the community reports for this path: without access, Get Records on a DMO fails with an
"object not supported" error instead of returning nothing. (Whether an agent turns that fault into an empty
answer is a separate question, to check when the flow becomes an action.)


## How the agent reads the DMO

| Option | What it is | Fits this project because | Against it |
|---|---|---|---|
| **Apex with `ConnectApi.CdpQuery.queryAnsiSqlV2`** | ANSI SQL over DMOs and DLOs from Apex; up to 8 MB per call, then `nextBatchAnsiSqlV2` | Fits the layered Apex (D-17, D-31); the existing stock service can compare the CRM and Data Cloud answers (D-5) | Not a SOQL query, so the selectors' user-mode rule does not apply as written; no documented test mock, so tests need a stub behind a small wrapper |
| **Flow: Get Records on a DMO** | Get Records works on DMOs when the flow is set to Actions and Related Records; the flow becomes an agent action | Low-code, like `List_Return_Requests` | Community reports of DMO fields missing in the filter, and empty results when access is missing |
| **Prompt template grounded on Data Cloud** | Data Cloud data used directly in a prompt template | No new action needed | Grounds a generated text, not an action with checked output |

Data graphs precompute a shape for reading, aimed at profile-style data. Stock levels are a simple table, so a direct
query fits better.

## Developer Edition limits

- One data space.
- 100 data streams.
- Identity resolution rulesets do not run on a schedule.

These come from the limits page cited in `environments.md`. The search found no Developer Edition credit allocation
for Data 360. Check the org's Data Cloud usage page before running anything large.

## What the first stream showed (2026-12-12)

- **File Upload:** the tile is offered under Other Sources with no Beta badge. The wizard accepts a CSV up to 2 GB
  and 1050 columns.
- **Field types:** detected correctly, including the date and datetime formats.
- **Refresh mode:** `TOTAL_REPLACE` (Data Cloud REST API, `/ssot/data-streams`), so a new upload replaces the whole
  object.
- **Record Modified Field:** disabled in the wizard. It is meant for record-by-record updates, which a total replace
  does not do (an inference, not stated in the docs).
- **Names in the data lake object:** the DLO is `ERP_Stock_Export__dll` and its fields are the CSV headers with
  `__c` (`stock_key__c`).
- **Querying it:** Data Cloud SQL through `POST /services/data/v68.0/ssot/query-sql` reads it: `CEN:DST-1001`
  returned 198 available.
- **Candidate standard DMO:** `ssot__LocationProductInventory__dlm` (Location Product Inventory). It has location,
  product and on-hand quantity, but no reserved, available or incoming quantity and no delivery date.

## What the mapping showed (2026-12-12)

- **Fields offered:** the wizard for a new custom DMO lists 13 fields, all selected: the nine CSV columns and four
  fields Data Cloud adds to the DLO (`DataSource__c`, `DataSourceObject__c`, `InternalOrganization__c`,
  `cdp_sys_SourceVersion__c`). All 13 were kept, so a later Ingestion API stream into the same DMO can be told
  apart by its data source.
- **Category:** the DMO took `OTHER` from the DLO.
- **Key qualifier:** the DMO also got `KQ_stock_key__c`, empty in every record. It is the key qualifier field for
  the primary key (not yet checked in the docs).
- **Data:** right after saving the mapping, SQL on `ERP_Stock_Level__dlm` returned all 16 records, with
  `DataSource__c` = `UploadedFiles` and `DataSourceObject__c` = the file name.
- **Enable Value Suggestion:** offered for text fields only; left off.

## The flow as an agent action (2026-12-12)

`Get_ERP_Stock` takes `product` (a code or one keyword of the name), finds one active Product2, reads its rows from
`ERP_Stock_Level__dlm` and returns `success`, `errorCode`, `message` and `stockRows` (the DMO records). The DMO
output variable exists only in the XML: Flow Builder cannot create it. Flow Debug as the agent user:

| Input | Result |
|---|---|
| `DST-2002` | success: "ERP stock found for Torque Wrench 40-200 Nm (DST-2002) in 2 warehouse(s)." |
| `hammer` | success, Rotary Hammer SDS-Plus (DST-1003), 2 warehouses |
| `box` | `AMBIGUOUS_PRODUCT`, lists DST-3001 and DST-3002 |
| `ladder` | `PRODUCT_NOT_FOUND` |
| empty | `PRODUCT_REQUIRED` |

Traps found while building it:

- **`Id` in the DMO's queried fields** deploys, and `deploy validate` passes, but the version is saved as
  **InvalidDraft**: Flow Builder reports `The field "null__NotFound" ... doesn't exist` for `ERP_Stock_Level__dlm`.
  The sObject describe lists `Id`, the Data Cloud model of the DMO does not. Query `stock_key__c` instead.
- **An empty input is null, not ""**: a decision `productTerm Equals ""` did not match, Get Records ran with a null
  filter and every active product matched. A Boolean formula `NOT(ISBLANK(TRIM({!product})))` works.
- **A text collection in a text template** renders as `[a,b]`; build the list as one string instead.
- Each deploy of a draft replaces the inactive version and gives it a new Id, so an open Flow Builder tab on the old
  Id fails with "We can't open this flow right now".

## The action in the agent, built twice (2026-12-13)

The same action, `check_erp_stock` → `flow://Get_ERP_Stock` in the Stock subagent, was added once in Agentforce
Builder and once in the Agent Script file, and each was tested with live actions.

**In Builder** (a new draft, version 5, made from the active version 2): Stock → **+** → New Action. Add from Asset
Library does not list the flow: it holds standard actions only. Builder pulled every input and output description
from the flow and typed `stockRows` as `list[object]` with `complex_data_type_name: "lightning__recordInfoType"`: a
collection of DMO records is accepted as an action output, the same as a CRM record collection (OQ-2).

**In code**: the same block in `Partner_Service_Agent.agent`, `sf agent validate authoring-bundle`, then a live
preview of the local file (`sf agent preview start --authoring-bundle ... --use-live-actions`), then
`sf agent publish authoring-bundle`.

| Utterance | Builder version | Code version |
|---|---|---|
| "When is the next delivery of DST-2002 and how many are incoming?" | `check_erp_stock`: 40 incoming to CEN, delivery 2026-12-02, none to WST | same |
| "And what is incoming for box products in the ERP?" | `AMBIGUOUS_PRODUCT`, lists DST-3001 and DST-3002, asks which | same |
| "How many units of DST-1003 can I order right now?" | `check_product_stock`: 17 (2 + 15) | same |
| "Is anything incoming for ladders?" | — | "No active product matches ladder", asks for a code |

The answers match the CSV. The agent user's data space was proved by Flow Debug as the agent user (above).
*Corrected 2026-12-16:* this said both previews ran as the admin. A trace flag later the same day showed that the CLI's
live preview of the local file runs its actions as the agent user (below).

Where the two differ:

- The New Action dialog's **Reference Action Type = Flow is lost**: the action is created as a placeholder
  (`target: "placeholder://"`) and the type and flow are chosen again in the action's form.
- Builder leaves the input `is_required: False` and omits `is_user_input`, `require_user_confirmation` and
  `include_in_progress_indicator`; the code version sets them as `check_product_stock` does.
- Builder's rich-text instructions are saved as one multi-line `|` block instead of one `|` line each, and an action
  named in plain text stays plain text, not `{!@actions.check_erp_stock}`.
- **Publishing from the CLI does not make a new version when the agent has an uncommitted draft**: it writes the
  local script into that draft and commits it. Version 5, built in Builder, became the code version; the Builder
  text survives only in a retrieve taken before. Version 5 is committed and inactive; version 2 stays active.

## Apex: sfsqlquery and CdpQuery compared (2026-12-13)

The Data 360 query guide now recommends the **`sfsqlquery` namespace** for all new development and keeps
`ConnectApi.CdpQuery` "for backward compatibility" as a low-level mirror of the Connect REST API. Both run as the
current user and take a data space name.

| | `sfsqlquery` | `ConnectApi.CdpQuery.queryAnsiSqlV2` |
|---|---|---|
| Call | `sfsqlquery.SqlStatement.create(input, 'default').execute()`, a `SqlRowIterator` of `Row` | `queryAnsiSqlV2(input, 'default')`, a `CdpQueryOutputV2` |
| User input | `ConnectApi.QuerySqlInput.sqlParameters`, named `:code0` in the SQL | `CdpQueryInput.sql` only: text, so codes are format-checked before they go in |
| Reading a row | typed by column name: `getString`, `getDecimal`, `getDate`, `getDateTime` | `rowData` as `List<Object>`, positions from `metadata.placeInOrder` |
| Numbers | `Decimal` 40 | `Decimal` 40.000000000000000000 (18 decimal places) |
| Datetimes | read by `getDateTime` | text `2026-11-25 06:00:00.000 UTC`, not ISO 8601: `JSON.deserialize` fails on it |
| Tests | `sfsqlquery.SqlTester.setMockMetadata` / `setMockRows` | no mock; the output classes can be built by hand and the mapping tested apart |
| Run in the org (DST-1003, DST-2002) | same 4 rows | same 4 rows, same values |

The first call took 309 ms and the second 91 ms in one run of `scripts/apex/compare-dc-query-apis.apex`: the order of
the calls likely matters more than the API, so no speed claim is made.

Traps:

- The `SqlTester` example in the Apex reference sets `mockRow.rowData`; the field of `ConnectApi.QuerySqlRow` is
  `row` ("Variable does not exist: rowData").
- A test that sets no `SqlTester` mock does not fail on the query, so the `ERP_STOCK_UNAVAILABLE` branch cannot be
  reached from a unit test.
- `merge` is a reserved word in Apex and cannot name a method.

`StockComparisonService` found the expected difference: DST-1003 at CEN, CRM 2 available, ERP 0 (8 on hand, 8
reserved), difference −2; DST-2002 agrees in both warehouses. The script ran as the admin; the agent user's access
goes through the same data space (D-53).

### The agent user and Apex SQL (2026-12-13)

`compare_stock_sources` in a live preview of the agent answered `ERP_STOCK_UNAVAILABLE`, while the same Apex worked
from anonymous Apex as the admin and `check_erp_stock` (the flow) worked in the same agent session. A trace flag on
the agent user showed the cause in `sfsqlquery.SqlRowIterator.hasNext()`:

> Insufficient Privileges: This feature is not currently enabled for this user.

The data space on the permission set (D-53) is enough for Flow Get Records on a DMO, not for Data Cloud SQL from
Apex. Of the user permissions Data Cloud User has and our set lacks (`AccessGeniePlatform`, `AccessCdpDataExplorer`,
`AccessCdpProfileExplorer`, `AccessSegment`, `AccessActivation`, `CdcReportingViewReports`, `ConfigureCCTarget`,
`ConfigureCommunicationCapping`, `ViewAllDataGovTags`, `ViewDataGovTab`, `ViewDeveloperName`,
`LightningExperienceUser`), adding only **`AccessGeniePlatform`** to `Distributor_Agent_Access` fixed it (D-56). The
set's licence is Einstein Agent and the agent user has no Data Cloud permission set licence; the deploy was accepted
all the same.

After the fix, as the agent user: DST-1003 "differ" (CEN: CRM 2 available of 8, ERP 0 with 8 reserved; WST 15 in
both), DST-2002 "agree" (and 40 incoming at CEN), "box" asks which product.

## Ingestion API through the CLI (2026-12-13)

The setup runs through the Data 360 Connect REST API with the CLI's own org login (`sf api request rest`), scripted
in `tools/ingestion-api-setup.sh` with the request bodies in `data/data-cloud/ingestion-api/` (D-58). Metadata alone
was not used: `DataConnectorIngestApi` holds only a name and a label, and the retrieved file stream's
`DataStreamDefinition` holds org-specific S3 paths and upload Ids. The request shapes come from the public Connect
API spec (`cdp-connect-api-Swagger.yaml`) and from a `GET /ssot/data-streams/ERP_Stock_Export` of the file stream.

| Step | Call | Result |
|---|---|---|
| Connection | `POST /ssot/connections` `{"connectorType": "IngestApi", "name": "ERP_Stock_Feed", ...}` | created; the name came back as `ERP_Stock_Feed_<uuid>`, status `CONNECTED`, with a tenant-specific endpoint |
| Schema test | `POST /ssot/connections/{id}/schema/actions/test` | `success: true`, also for a made-up data type and for an object label with a space: it does not check types or names |
| Schema | `PUT /ssot/connections/{id}/schema` (JSON, not the OpenAPI YAML the UI takes) | first refused: `InvalidCharacterObjectName:ERP Stock Level` (the object **label** follows the name rules); then stored, 9 fields |

| Data stream | `POST /ssot/data-streams` (`datastreamType: INGEST_API`, DLO category Other, only the primary key `stock_key` in the DLO fields, `recordModifiedFieldName: exported_at`, `UPSERT`) | created and `ACTIVE`; Data Cloud named it `ERP_Stock_Feed_erp_stock_level_<suffix>` and its DLO `..._<suffix>__dll`, ignored the label sent, and built the other DLO fields from the schema (with a `KQ_stock_key` key-qualifier field, as in the file stream) |
| Mapping | `POST /ssot/data-model-object-mappings?dataspace=default` | created: a second source on `ERP_Stock_Level__dlm` is accepted; system fields such as `DataSource__c` were added to the mapping without being asked for. The DMO still has 16 records |
| Endpoints | `GET /ssot/connections/{id}/endpoints` | an OpenAPI YAML (not JSON): `POST` and `DELETE` on `https://<tenant>/api/v1/ingest/sources/ERP_Stock_Feed/erp_stock_level`; the source path uses the name sent, without the UUID |

Traps:

- Names sent for the connection and the data stream come back with a generated suffix, so every later step looks
  them up (`connectionName` filter on `GET /ssot/data-streams`).
- `sf api request rest -b -` (body from standard input) sent an empty body (`JSON_PARSER_ERROR`); a temporary file
  with `-b @file` works.
- `sf api request rest -b` takes a file only with an `@` prefix (`-b @file.json`); without it the path is sent as the
  body and the API answers `JSON_PARSER_ERROR`.
- Data Cloud appends a UUID to the connection's name, so the script finds the connection by its label and puts the
  generated name into the data stream request.
- The schema's field types include `Date`, `DateOnly` and `DateTime`. The file stream's DLO types
  `next_delivery_date` as `Date` and maps it to the DMO's date field, so the schema uses `Date` too.
- The Connect API spec does not parse as strict YAML: a sample on line 68479 uses typographic quotes.

### Sending rows: the integration user and the token exchange (2026-12-14)

The external client app `Distributor_ERP_Feed` (JWT bearer: a certificate in its global OAuth settings, scopes
`Api, RefreshToken, CDPIngest`, pre-authorised through the permission set `Distributor_ERP_Ingest`) was deployed and
an API-only user on the Salesforce Integration licence created from the CLI. `sf org create user` refused ("works
with only scratch orgs"), so `tools/ingest-user.sh` creates the user and its assignments as records.

| Attempt | Step 1: Salesforce token (JWT) | Step 2: `/services/a360/token` |
|---|---|---|
| Permission set with the app only | success (Login History: Remote Access 2.0) | `access_denied`, "end-user denied authorization" |
| + Salesforce API Integration licence | success | same |
| + `AccessGeniePlatform` | success | same |
| + Data Cloud permission set licence | success | same |
| + standard Data Cloud User set | success | **success** |
| Data Cloud User removed, `default` data space added to `Distributor_ERP_Ingest` | success | **success** |

So the exchange needs the user to reach a data space, as the agent user's flow did (D-53); the error text says
nothing of the kind, and the two token steps fail with the same words until the script labels its steps. The user
now has the Salesforce API Integration and Data Cloud permission set licences and `Distributor_ERP_Ingest` with
`AccessGeniePlatform` and the `default` data space; whether `AccessGeniePlatform` is needed too is not tested.

Then:

- `POST .../erp_stock_level/actions/test` refused a row without `next_delivery_date` ("required key not found"),
  also with `"next_delivery_date": null`, though the schema marks no field required. The real `POST` accepted the
  same payload: `{"accepted": true}`, HTTP 202.
- About four minutes later the DMO had **two rows for each key**: the file's (`DataSource__c = UploadedFiles`,
  exported 2026-11-25) and the API's (`ERP_Stock_Feed_<uuid>`, exported 2026-12-13; DST-2002 due 2026-12-18,
  DST-1003 reserved 6, available 2). A second source mapped to the same DMO does not upsert the first source's
  records: they stay apart per data source (the `KQ_stock_key` key qualifier), so every reader sees duplicates.
  The API becomes the only source (D-59): `erp-stock-full-2026-12-14.json` (16 rows) was sent, and the file
  stream's mapping deleted with `DELETE /ssot/data-model-object-mappings/{name}?dataspace=default` (HTTP 204).
  `sf api request rest -X DELETE` failed in the CLI itself ("No 'mode' found in 'body' entry"), with or without
  `-b ""`; a request file for `-f` with `"body": {"mode": "raw", "raw": ""}` works.
- The file source's records left the DMO at once with the mapping; the 16 API rows were there about three minutes
  after the send. `StockComparisonService` now finds DST-1003 in agreement (CEN: 2 available in both) and DST-2002
  due 2026-12-18.
- The active agent (version 6) answered from the API rows the same day: DST-2002 due 18 December 2026 with 40
  incoming at CEN; DST-1003 "agree" (CEN 2 of 8, WST 15 of 15, export of 14 December 09:00 UTC); DST-3002 30
  incoming at WST, due 16 December.

## Open items

- Re-uploading the file to refresh the stream: not tried yet.
- Agent user access to the DMO: option B chosen (D-53); option A not run, it gives more than B.
- Standard DMO with custom fields, or a custom DMO: a custom DMO (D-52).

## Sources

- [Configure Service Agent Access (Salesforce Help)](https://help.salesforce.com/s/articleView?language=en_US&id=ai.agent_user.htm&type=5)
- [Get Records from Data Cloud Objects in Flow Builder (release note)](https://help.salesforce.com/s/articleView?id=release-notes.rn_automate_flow_builder_access_data_cloud_objects_from_get_records_element.htm&language=en_US&release=244&type=5)
- [Manage the day zero policy (Trailhead)](https://trailhead.salesforce.com/content/learn/modules/data-cloud-data-governance-strategies/manage-the-day-zero-policy)
- [Associate a Permission Set with a Data Space (Salesforce Help)](https://help.salesforce.com/s/articleView?id=data.c360_a_data_spaces_associate_perm_sets.htm&type=5)
- [Assign Data Access (Salesforce Help)](https://help.salesforce.com/s/articleView?id=data.c360_a_dc_access.htm&type=5)
- [Custom Permission Sets in Data Cloud (Salesforce Help)](https://help.salesforce.com/s/articleView?id=data.c360_a_userpermissions_custom.htm&type=5)
- [Agentforce: Setup & Troubleshoot Agentforce Data Libraries (Salesforce Help)](https://help.salesforce.com/s/articleView?id=004333412&language=en_US&type=1)
- [Ingest Data by Uploading a File (Salesforce Help)](https://help.salesforce.com/s/articleView?language=en_US&id=data.c360_a_upload_a_csv_file.htm&type=5)
- [Troubleshooting record counts with the File Upload connector](https://help.salesforce.com/s/articleView?id=005036328&language=en_US&type=1)
- [Introducing Local File Upload Connector in Data Cloud (Beta)](https://developer.salesforce.com/blogs/2025/02/introducing-local-file-upload-connector-in-data-cloud)
- [Unlocking the Power of Apex in Salesforce Data Cloud, Part 1](https://developer.salesforce.com/blogs/2023/07/unlocking-the-power-of-apex-in-salesforce-data-cloud-part-1)
- [New and Changed Connect in Apex Classes (release notes)](https://help.salesforce.com/s/articleView?id=release-notes.rn_connect_in_apex_classes.htm&type=5&language=en_US&release=236)
- [Access Data Cloud from Flows (Trailhead)](https://trailhead.salesforce.com/content/learn/modules/data-cloud-in-flows/access-data-cloud-from-flows)
- [Grant Permissions to Data Cloud (Trailhead)](https://trailhead.salesforce.com/content/learn/modules/data-cloud-enrichments/grant-permissions-to-data-cloud)
- [Leveraging Data Cloud data in your Agentforce agent (Perficient)](https://blogs.perficient.com/leveraging-data-cloud-data-in-your-agentforce-agent/)
