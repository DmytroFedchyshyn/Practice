# Phase review

A walk through the build phase by phase: what was done, which decisions were taken and why, and what is worth looking
at again. It is written for a review of the build, so each phase ends with open points rather than praise. The full
wording of each decision is in the [decisions log](02-decisions-log.md); the traps are in the [pitfalls](04-pitfalls.md);
the short version of the whole build is the [wrap-up](05-wrap-up.md).

How to read the tables: **Decision** is what was chosen, **Why** is the reason recorded at the time, **Later** says
whether a later decision changed it.

## Phase 0: Preparation (2026-11-24)

**Done.** Repository and scenario chosen; org, API version 68.0, licences and metadata types checked; project skeleton
with plan, notes, README and `.forceignore`. The question of how the agent runs as the logged-in partner (OQ-1) was
parked here and answered in phase 4.

| ID | Decision | Why | Later |
|---|---|---|---|
| D-1 | Build in this repository | One repository for all practice work | Superseded by D-29 (projects folder) |
| D-2 | Scenario: a fictional distributor with a partner portal (orders, stock, requests) | Covers data access, actions, Data Cloud grounding and per-account security in one story | Held to the end |
| D-3 | Docs and scripts outside the package | Keep non-metadata out of `main/default` | Superseded by D-29, D-37 |

**Look again.** The licence check found Partner Community and Data Cloud, but not that Partner Community does not allow
`AccessGeniePlatform` (found in phase 4, D-90). A first check that runs one action as each kind of user would have
found it in week one.

## Phase 1: Data model and test data (2026-11-24)

**Done.** Standard `Order` / `OrderItem` / `Product2` with custom fields, `Warehouse__c`, `Stock_Level__c`,
`Return_Request__c`, tabs, `Distributor_Data_Admin`; an idempotent Apex seed script with its test; 3 partners, 33
orders and 6 return requests after D-77.

| ID | Decision | Why | Later |
|---|---|---|---|
| D-4 | Standard order objects, logistics state in `Fulfillment_Status__c` | Realistic, maps to standard DMOs; standard `Status` has only Draft and Activated | Paid off in phase 3: orders mapped to the standard Sales Order DMO (D-76) |
| D-5 | Stock in two places: CRM snapshot and an ERP feed in Data Cloud | Lets the agent answer in phase 2 and compares SOQL with Data Cloud access | Became the `compare_stock_sources` action (D-55) |
| D-6 | The request is a return / claim | Real validation rules and a reason for a returns-policy PDF | Held |
| D-7 | `Return_Request__c` with lookups, Private | Keep the sharing design open for phase 4 | **Changed by D-97**: master-detail, because partners could not read their own requests |
| D-8 | External ids on Account, Warehouse, Stock Level | Idempotent upserts now, join keys for the ERP feed later | Paid off: the ERP CSV and feed use them |
| D-9 | Seed data through an Apex script | Idempotent, dates relative to today | Held; grew in D-77 |
| D-19 | Formula fields `Order_Number__c`, `Product_Name__c` | Flow Get Records cannot read relationship fields | Held |
| D-36 | Demo products deactivated, not deleted | The catalogue should be the distributor's | Held |

**Look again.**
- D-7 is the clearest lesson of the build: the "open" choice was the wrong default for a portal object. Decide the
  sharing model with the data model.
- The seed's size was later pinned in four tests that broke when the seed grew (fixed in phase 4). Tests should
  compare against what the seed made, not a number.

## Phase 2: Agentforce (2026-11-24 to 2026-11-25)

**Done.** A Service agent in Agent Script with subagents for orders, stock and returns; a dedicated agent user (made
twice, in Setup and with the CLI); Apex actions in layers; a Flow action returning a record collection; a Flex prompt
template grounded in Apex; version 2 active after a live test.

| ID | Decision | Why | Later |
|---|---|---|---|
| D-10 | Agent Script; Git keeps the authoring bundle plus Apex, Flow and templates, not generated runtime metadata | Salesforce's recommended pipeline; reviews read the `.agent` file | Held through version 18 |
| D-11 | Rule failures are an error code plus one sentence, never exceptions | The LLM can pass the sentence on; one bad request does not fail the bulk call | Held; became a project rule |
| D-12 | Action outputs are plain text lines, not Apex-defined types | Works with any agent setup today | Not revisited |
| D-13 | Services in user mode and `with sharing` | The agent user's, and later the partner's, permissions decide visibility | The base of the phase 4 security model |
| D-14 | Another partner's order gets the same answer as a missing one | The agent cannot be used to probe order numbers | Held |
| D-15 | Return policy in code | Deterministic rules belong in Apex | Held |
| D-16, D-17 | Feature folders; plain-class layers, no fflib | Same separation without a library | D-16 superseded by D-30; D-17 amended by D-31 |
| D-18 | Flow action returns a record collection, newest 10 | Tries the documented `list[object]` output | Worked (OQ-2) |
| D-20 | The flow runs in user context | Sharing of the running user applies | Held |
| D-21 | Agent user access in our own permission set on the Einstein Agent licence | Versioned with the actions it unlocks | Held; the model for every later set |
| D-22 | A sharing rule lets the agent's role read all return requests | Recommended by the help page | **Removed by D-97** (master-detail) |
| D-23 | Two agent users, Setup and CLI | Learn both ways | The CLI user is unused now |
| D-24 to D-27 | Flex template `Explain_Return_Request`; free-text inputs; Apex grounding; next steps per status in code | Tone in the prompt, facts and rules in code | Held (D-46) |
| D-46 | Template reworked after three previews; model GPT 5 Mini | The first version invented a check and padded answers | Held |
| D-47 | Repository keeps only the draft bundle, not version snapshots | Snapshots carry the agent username in clear text | Held |
| D-48 | Version 3 without confirmation kept only as a test subject | To learn whether Simulate Mode writes (it does) | Never activated |

**Look again.**
- D-12: structured outputs (Lightning types) were never tried; text lines worked, but the agent sometimes reformatted
  numbers (the "3000 pieces x 18.75 EUR" summary).
- D-23: the CLI agent user is a second identity with the same access and nothing using it; a candidate for
  deactivation.
- Agent tests were planned here and came only in phase 3c (D-86); they found answers the previews had passed.

## Move onto the delivery kit (inside phase 2, 2026-11-24)

**Done.** The project adopted the owner's delivery kit: layout, rules, `DstDml`, documents; then moved to the kit's
practice profile.

| ID | Decision | Why | Later |
|---|---|---|---|
| D-28 | The kit is the project's base | One way of working across projects | Amended by D-43 |
| D-29 | One repository, several projects | The owner keeps many projects here | Held |
| D-30, D-34 | Flat-by-type metadata; one build folder | The kit's tooling works on it | Held |
| D-31 | Domain classes for rules without the database | Testable without data; offered to the kit | Held |
| D-32, D-45 | Prefixes, then none | Practice profile asks for none; renaming would rebuild data | No prefixes |
| D-33 | GitHub issues as tracker | Public repository | Dropped by D-43 |
| D-35, D-37, D-39 | `kit.env`; kit's documents; seed in `scripts/apex` | One place per kind of document | Held |
| D-38, D-40 | Five features; move on a branch | The kit's model | Superseded |
| D-41, D-42 | Every write through `DstDml` with a named mode; access refusal becomes `INSUFFICIENT_ACCESS` | Testable writes; the access mode visible at each call; a refusal is an answer, not a crash | Held |
| D-43, D-44 | Practice profile: `docs/rules.md`, no tracker, direct pushes; keep layers and `DstDml`, skip the rest of the foundation | Built to learn; the delivery process adds work, not learning | Held |

**Look again.** The move cost most of a day before any agent work and produced decisions that were superseded the same
day (D-32, D-33, D-38, D-40). For a practice project, starting directly on the practice profile would have saved that.

## Phase 3: Data Cloud (2026-11-25 to 2026-12-20)

**Done.** The Data Cloud instance; ERP stock in by File Upload and then the Ingestion API; a custom DMO; flow and Apex
readers; documents three ways with a custom retriever and template; four calculated insights refreshed by scheduled
Apex; CRM streams for orders and returns; identity resolution over CRM and ERP contacts; two segments; a segment turned
into CRM follow-up tasks.

| ID | Decision | Why | Later |
|---|---|---|---|
| D-49 | Scope: all four parts, two minimum first | The owner chose full coverage for practice | Done |
| D-50, D-58, D-59 | File Upload first, then Ingestion API (JWT, own integration user); the API becomes the only source | File Upload needs nothing outside the org; the API is the realistic feed; two sources gave two rows per key | The file stream stays, unmapped |
| D-51, D-55 | Read the DMO by flow and by Apex; `sfsqlquery` with parameters, `CdpQuery` only to compare | Low-code versus pro-code; `sfsqlquery` is the recommended API, takes parameters and has a mock | Held |
| D-52 | Custom DMO, not the standard inventory DMO | The standard one lacks reserved, available, incoming | Held |
| D-53, D-56 | Agent user gets the `default` data space and `AccessGeniePlatform` in our own set, not Data Cloud User | Tested: without them "not supported" and "insufficient privileges"; Data Cloud User has eleven more permissions | **Narrowed by D-98**: Allow All had opened everything |
| D-54, D-57, D-62, D-69 | New agent versions 5 to 8 | Each adds one action; live preview before activation | Pattern held |
| D-60, D-61, D-63 | Documents three ways; knowledge space blocked; files on a CRM account; template kept over Data Library and `retriever://` | Learn what each builds; the Data Library invented page numbers; `retriever://` is Beta | Data Library left unused in the org |
| D-64, D-65 | Insights in two steps; "running out" rule in Apex, not in the insight | Show the whole path first; the rule changes without recalculation | Held |
| D-70 | Scheduled Apex refreshes the insights; deployment setting to deploy while the job is scheduled | The org ignores insight schedules; the job blocked every deploy of its class | Held (OQ-6) |
| D-76, D-77, D-78 (insights) | CRM streams through the Connect API to standard DMOs; per-partner seed profiles; two partner insights | Bodies in the repository rebuild the setup; identical partners gave the insight nothing to say | Held |
| D-83 | Identity resolution over CRM and ERP contacts with invented edge cases | One source has nothing to merge | 10 profiles from 14 records |
| D-87, D-88 | Two segments built in the UI and read back; segment becomes a follow-up task by scheduled Apex, not an agent flag | A Dbt segment refused insights; the partner should not be told they are "risky" | `Risky Partner People` is still published by hand |

**Look again.**
- D-53 is the second big lesson: the org's Allow All policy made the data space look like precise access. D-98 fixed
  it in phase 4; it should have been part of D-53.
- Leftovers in the org: the File Upload stream, the Data Library, and the unpublished people segment. Each is a
  candidate for clean-up.
- Data Cloud setup was scripted through the Connect API and kept as request bodies, not as metadata. D-100 added the
  retrieved metadata as a record; a DevOps data kit would be the supported way to move it.

## Phase 3b: The agent calls the ERP (2026-12-18)

**Done.** A mock ERP on AWS (Cognito client credentials, HTTP API, Lambda, DynamoDB); External and Named Credentials
with placeholders; `get_credit_position` and a two-step `create_erp_order`; subagent `erp_account`; version 9.

| ID | Decision | Why | Later |
|---|---|---|---|
| D-66 | Real-time callouts to a mock ERP, read then write, OAuth client credentials | The outbound half of an ERP integration | Held |
| D-67 | Credentials in the repository with URL placeholders; secret entered through the Connect API | Public repository; the secret stays on the principal | Pattern reused for the portal (D-99) |
| D-68 | ERP actions in their own subagent | Keeps the write's instructions apart from read-only lookups | Held |
| D-71 | Order in two steps (simulate, then create); idempotency key from partner code and PO number; nothing written in Salesforce | The partner agrees to the ERP's own total; a PO number makes a retry safe | Extended by D-80, D-81 |
| D-72 | Version 9 active | Passed credit, simulate, create, replay, refusal, block | Held |

**Look again.**
- The PO number is required for the idempotency key; a partner without one cannot order through the agent. Worth a
  decision whether the agent should generate one.
- The plan's "What went wrong: pitfalls, knowledge base" item of this phase is still open.

## Phase 3c: The agent in messengers (2026-12-18 to 2026-12-20)

**Done.** One gateway on AWS with adapters for Telegram, Slack and (waiting for Meta) WhatsApp; a chat tied to a
partner contact by a one-time code; partner profile and language in the session; channel and person on the ERP order;
a delivery calendar from the gateway; 11 turn-level agent tests; versions 10 to 16.

| ID | Decision | Why | Later |
|---|---|---|---|
| D-73, D-74 | Telegram first through a bridge and the Agent API; partner tied by a one-time code; own API-only user | Telegram has no Salesforce channel; a chat id proves nothing about the partner | Amended by D-75 |
| D-75 | One gateway with adapters instead of a bridge per messenger | No copy of objects and logic per messenger | Proven by Slack in one adapter |
| D-78 (link) | A chat is tied to a contact, not the account; the account is the contact's current one | The agent should know who wrote and who placed an order | Held |
| D-79 | Partner profile read once per session; the messenger's language passed in | A greeting by name; keep the partner's language | Held |
| D-80 | Channel and person on the ERP order; a Task on the contact | Who placed what, visible in both systems | Held |
| D-81, D-85 | Requested delivery day; ask about packages; then a `delivery_calendar` variable and catalogue units | Plain-language tests turned "a box next week" into 1 screw and no date | Fixed in versions 12 and 13 |
| D-82, D-84 | WhatsApp adapter built, paused at Meta; Slack adapter live | Meta needs a business portfolio; Slack was available | WhatsApp waits for secrets |
| D-86 | Turn-level agent tests from a template, run by a script that also checks greetings and "must not call" | Dates, version and IDs change and may not be in Git | 11 of 11 on version 16 |

**Look again.**
- Two security models now exist. In messengers the agent runs as the agent user and trusts the gateway's
  `partner_account_id`; on the portal it runs as the partner and sharing applies. The messenger path relies entirely on
  the actions' filters and the gateway's link.
- The same person can be a portal user and a messenger contact with separate links; nothing ties the two.
- D-81 noted that Apex counts days in the user's time zone and the ERP in UTC; the calendar (D-85) is in UTC too. An
  edge-of-day order can still pass one check and fail the other.
- The gateway user takes a Salesforce licence (2 of 4 free here); in a real org that is a cost decision.

## Phase 4: Portal (2026-12-20 to 2026-12-21)

**Done.** Digital Experiences enabled; two partner users on a custom profile; an LWR site; Enhanced Chat v2 with
credential-based verification so the agent runs as the partner; Get Site Partner; Data Cloud opened to partners by tag
and policy and gated by custom permissions; documents shared to partners; return requests moved to master-detail;
isolation and guest checks; the portal in source.

| ID | Decision | Why | Later |
|---|---|---|---|
| D-89 | Partner Community, LWR, Enhanced Chat with credential-based verification | Lets the phase prove sharing, not only the actions' filters, keeps a partner to their account | Held |
| D-90 | Custom profile plus two permission sets; admin gets the role CEO | Standard external profiles are refused; Partner Community does not allow `AccessGeniePlatform` | Profile in source since D-100 |
| D-91 | Site created and published from the CLI, welcome e-mails off | Sensible defaults; invented addresses should get no mail | Held |
| D-92 | Enhanced Chat v2 connection from Builder; escalation queue and Omni flow; voice removed | The help's path; the org has no voice | Version 17 |
| D-93 | Embedded Messaging added through the bundle JSON with attributes set by hand | Builder's drag and drop failed; JSON saved no attributes | Worked; recorded in the pitfalls |
| D-94 | Get Site Partner from the signed-in user, with a dummy input | The server knows the partner, the browser cannot change it; an action needs an input | Version 18 |
| D-95 | Portal tag and an Allow policy for authenticated external users, object level only | Data 360 denies external users every object | Gated by D-98 |
| D-96 | Sharing rule on the documents account | The retriever drops chunks whose source record the user cannot see | Held |
| D-97 | Return requests master-detail to Account, Controlled by Parent | Partners read their own account, so their own requests | Internal users now read and edit every request |
| D-98 | Both Data Cloud policies need a custom permission from a permission set; no record-level policy | The owner's rule: only the access granted; the policy builder here has no join and `$User` no AccountId | Policies in source since D-100 |
| D-99 | Site and chat in source with placeholders | Public repository | Validated with replacements |

**Look again.**
- The main open security point: Data Cloud rows are not filtered for partners by the platform. If an action ever
  received another account id, the policy would not stop it returning that account's Data Cloud rows; today Get Site
  Partner sets the id from the signed-in user, and the CRM side is protected by sharing as well.
- D-97 follows Account's internal default, Public Read/Write: every internal user can edit every return request. Fine
  for a distributor's staff here; in a real org the Account default would be the thing to decide.
- D-94's dummy `channel` input exists only because an action needs one.

## After the wrap-up: D-100 (2026-12-21)

Everything made by hand in the org is now in the repository: the Data Cloud policies, the partner profile, the CEO role
and two settings deploy with the build; the org's Data Cloud definitions are a retrieved record in
`data/data-cloud/metadata/`; the by-hand CLI steps became scripts in `tools/`. Not in source: the Portal tags (their
type is missing from the CLI's registry), with a click-path instead.

## Points to decide in the review

| # | Question | Where it comes from |
|---|---|---|
| 1 | Should the messenger path also run as a person (a licensed partner user) instead of the agent user, so sharing applies there too? | Phase 3c, two security models |
| 2 | Accept object-level Data Cloud access for partners, or move the Data Cloud reads behind a check that the account is the user's own? | D-95, D-98 |
| 3 | Account's internal default Public Read/Write, now inherited by return requests: keep or tighten? | D-97 |
| 4 | Clean up the org: the CLI agent user, the File Upload stream, the Data Library, `Callout_Probe`, version 3 and 4 of the agent | D-23, D-59, D-60, environments |
| 5 | Move Data Cloud setup into a DevOps data kit, so it deploys instead of being rebuilt from request bodies? | D-100 |
| 6 | Try structured action outputs (Lightning types) in place of text lines | D-12 |
| 7 | Should the agent generate a PO number when the partner has none? | D-71 |
| 8 | Renumber the second D-78 (two decisions share the number) | Decisions log |
