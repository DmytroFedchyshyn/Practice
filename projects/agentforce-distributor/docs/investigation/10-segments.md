# Segments

Research for D-87, 2026-12-19.

## What the org had

- No segments (`GET /ssot/segments` empty). Account, Account Contact and the unified profiles of `PPL1` are Profile
  objects, so a segment can be built on each.
- The partner insights `Partner_Order_Summary__cio` and `Partner_Return_Summary__cio` (D-78) grouped by
  `ssot__SalesOrder__dlm.ssot__BillToAccountId__c` and `Return_Request__dlm.account_id__c`.
- No official Developer Edition limits on segments were found; Trailhead gives 20 rapid segments.

## Connect API first: refused

The Connect API spec (`cdp-connect-api-Swagger.yaml`, downloaded again) gives `POST /ssot/segments` with
`segmentType` `Dbt`, a segment written as SQL that returns the ids of the segment's object.

- `includeDbt.models` as an array, as the schema says: `JSON_PARSER_ERROR` "unexpected array". The spec's example
  nests it, `{"models": {"models": [...]}}`, which passes the parser.
- With SQL that joined the two insights: `DATA_MODEL_OBJECT_INVALID_API_NAME` "Need api name of DMO". A Dbt segment
  takes DMOs only, no calculated insights.
- A UI segment's criteria go in `includeCriteria` as a string whose format the spec does not describe, so the owner
  chose to build the segment in the UI first and read it back.

## Risky Partners (Account)

- UI: Segments → New → Use a Visual Builder → Standard Segment; data space `default`, Segment On **Account**, Standard
  Publish, Do Not Schedule, lookback 90 days. A new segment holds the whole population (4) until filters are added.
- **The builder offered no calculated insight for Account.** Trailhead (Create Insights Using Data Cloud): an insight
  used in segmentation must JOIN the object the segment is on and have that object's primary key as a dimension.
  Both partner insights were changed with `PATCH /ssot/calculated-insights/{apiName}` (only `expression`) to start
  `FROM ssot__Account__dlm JOIN …` and group by `ssot__Account__dlm.ssot__Id__c`, keeping `account_id__c` and every
  measure name, so `PartnerInsightSelector` and `get_partner_summary` did not change. A PATCH sets the insight to
  PROCESSING and does not run it; the run after it gave the same figures as before. Then both insights showed in the
  builder.
- Rule: `Partner_Order_Summary.days_since_last_order__c > 30` **OR** `Partner_Return_Summary.return_count__c >= 3`.
  Count 1 of 4. Published with `POST /ssot/segments/{segment id}/actions/publish`; `GET /ssot/segments/Risky_Partners/
  members` and the membership DMO `Account_SM_…__dlm` gave **Kestrel Supply Co** (3 return requests).
- `GET /ssot/segments/Risky_Partners` returns `includeCriteria` as a JSON string: a `LogicalComparison` with
  operator `or` and one `CalculatedInsight` filter per condition, each with the join path
  `ssot__Account__dlm.ssot__Id__c` → `<insight>.account_id__c` and a `NumberComparison`. It is kept, with the rest of
  the segment, as the `POST` body `data/data-cloud/segment-risky-partners.json`; that body was not sent again, to
  avoid a second segment.
- **Drag and drop:** the builder adds attributes only by dragging. Neither a click nor a mouse drag from the browser
  tool worked; HTML5 drag events sent from page JavaScript did (`dragstart` on the attribute's draggable element,
  `dragenter`, `dragover`, `drop` on the canvas). The attribute buttons say "Press Enter to add to canvas", which was
  not tried.

## Risky Partner People (Unified Individual PPL1)

- The builder's Segments tab offers only segments on the same object, so Risky Partners cannot be nested in a
  segment of people. From a unified person the builder reaches Account Contact → Account, with Account's fields and
  Sales Order, but no insight and no segment membership.
- The owner chose a fourth insight, `Partner_Person_Risk__cio` (4 of 10 used): unified person → unified link →
  Account Contact → the partner's return requests and activated orders, grouped by the unified person's id
  (`person_id__c`). Measures `partner_return_count__c` and `partner_days_since_last_order__c`.
  - The legacy dialect refuses `COUNT(DISTINCT …)` ("please use function APPROX_COUNT_DISTINCT"); the two LEFT JOINs
    multiply rows, so the return count uses `APPROX_COUNT_DISTINCT`, exact at these sizes. `MIN` is not affected.
  - Checked first as a plain query (Data 360 SQL wants `DATEDIFF('day', start, end)`), then created; values: Iryna
    and Andrii 3 returns, Olena and Taras 2, Sofiia and Maksym 1.
- Same rule on the person insight: count 2 of 10. The first publish stayed `PUBLISHING` for over 4 hours with no
  error and no members; a second `actions/publish` finished in about a minute. Members: **Iryna Savchuk** and
  **Andrii Bondar** of Kestrel.
- Known limit: people only from the ERP (Oksana Lysenko, the Shevchuks) have no Account Contact, so no partner
  links them; the ERP's partner code is not mapped to an account.
- `RefreshCalculatedInsightsJob` runs the new insight too. Segments are not refreshed by it: both are `NoRefresh`
  and are published by hand.

## From the segment to the CRM (D-88)

The owner chose a follow-up task for the account owner over a flag in the partner-facing agent. Paths looked at:

- **Data Cloud-triggered flow.** It starts when a record of a DMO or a calculated insight changes, but a DMO only
  when it is mapped from a data stream. The membership objects are generated by the segment (category
  `SEGMENT_MEMBERSHIP`, `Account_SM_<number>__dlm` for "Latest", `Account_SMH_<number>__dlm` for "History"), so
  not tried. Segment-triggered flows belong to Marketing Cloud Next.
- **Data action.** Targets the core event bus, a webhook or Marketing Cloud, but is built on a streaming insight.
- **Scheduled Apex** (chosen), like the insight refresh (OQ-6). `ConnectApi.CdpSegment.getSegment(apiName)`
  returns `marketSegmentId`, `publishStatus` and `segmentMembershipDmo.latestTable` (Apex type
  `ConnectApi.CdpSegmentMembershipTableOutput`), so no org-specific name is written in code. The latest table holds
  `Id__c` (the account id) and `Segment_Id__c` (the segment id in 15 characters). `executePublishAdhoc(segmentId)`
  starts a publish; the one started from Apex finished in about 3 minutes.

`RiskyPartnerFollowUpJob` (minute 35) → `RiskyPartnerFollowUpService.run()`: read the segment, its members, the
partners with a follow-up task in the last 30 days, the accounts and the partner insights, start the next publish
unless one is going, and only then insert the tasks, since Data Cloud refuses a call after uncommitted DML.

## Sources

- Connect API spec: `POST /ssot/segments`, `CdpSegmentInputRepresentation`, `CdpSegmentDbtInputRepresentation`,
  `PATCH /ssot/calculated-insights/{apiName}`
- Trailhead: Create Insights Using Data Cloud (join the segment's object, its key as a dimension); Use Insights in
  Data Cloud; Build a Segment and Report; Manage Segment Lookback Schedules and Publish
