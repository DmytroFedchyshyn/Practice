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
  results, with no error, when the running user lacks access to the DMO or its fields. Which permission set gives
  that access is still to be confirmed in the docs.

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

## Open items

- Re-uploading the file to refresh the stream: not tried yet.
- Which permission set gives the agent user read access to a DMO?
- Exact `ConnectApi.CdpQuery` signatures and test behaviour: check the Apex reference.
- Standard DMO with custom fields, or a custom DMO: a custom DMO (D-52).

## Sources

- [Ingest Data by Uploading a File (Salesforce Help)](https://help.salesforce.com/s/articleView?language=en_US&id=data.c360_a_upload_a_csv_file.htm&type=5)
- [Troubleshooting record counts with the File Upload connector](https://help.salesforce.com/s/articleView?id=005036328&language=en_US&type=1)
- [Introducing Local File Upload Connector in Data Cloud (Beta)](https://developer.salesforce.com/blogs/2025/02/introducing-local-file-upload-connector-in-data-cloud)
- [Unlocking the Power of Apex in Salesforce Data Cloud, Part 1](https://developer.salesforce.com/blogs/2023/07/unlocking-the-power-of-apex-in-salesforce-data-cloud-part-1)
- [New and Changed Connect in Apex Classes (release notes)](https://help.salesforce.com/s/articleView?id=release-notes.rn_connect_in_apex_classes.htm&type=5&language=en_US&release=236)
- [Access Data Cloud from Flows (Trailhead)](https://trailhead.salesforce.com/content/learn/modules/data-cloud-in-flows/access-data-cloud-from-flows)
- [Grant Permissions to Data Cloud (Trailhead)](https://trailhead.salesforce.com/content/learn/modules/data-cloud-enrichments/grant-permissions-to-data-cloud)
- [Leveraging Data Cloud data in your Agentforce agent (Perficient)](https://blogs.perficient.com/leveraging-data-cloud-data-in-your-agentforce-agent/)
