# Agentforce + Data Cloud reference build: plan

A hands-on reference build in a Developer Edition org with Agentforce and Data 360.

**Scenario.** A fictional distributor runs a partner portal on Experience Cloud. A partner logs in and asks an agent about order status, stock levels, and their requests. The agent answers from org data and Data Cloud, and performs actions. All companies and data are invented.

**Working mode.** Small steps, a review stop after every phase, nothing deployed without explicit approval. Decisions go to [02-decisions-log.md](02-decisions-log.md), open questions to [03-open-questions.md](03-open-questions.md), pitfalls to [04-pitfalls.md](04-pitfalls.md). The code follows [rules.md](rules.md) and the owner's choices in `CLAUDE.md` §6.

## Phase 0: Preparation

- [x] Choose the repository (this repo, `agentforce/` package directory)
- [x] Confirm the scenario
- [x] Verify the org connection and API version (68.0)
- [x] Check licences and metadata types needed for the portal and the agent
- [x] Project skeleton: package layout, plan, notes, README, `.forceignore`
- [x] Resolve which site template supports running the agent as the logged-in user (before phase 4): any, with
  credential-based user verification on Enhanced Chat (OQ-1, [research](investigation/11-portal.md))

## Phase 1: Data model and test data

- [x] Decide: standard `Order` / `OrderItem` / `Product2` with custom fields
- [x] Decide: stock lives in both CRM (`Stock_Level__c` snapshot) and Data Cloud (ERP feed, phase 3)
- [x] Decide: the request is a return / claim (`Return_Request__c`)
- [x] Decide: seed data through an idempotent Apex script
- [x] Metadata: `Warehouse__c`, `Stock_Level__c`, `Return_Request__c`, custom fields on `Order` and `Account`, tabs
- [x] Permission set `Distributor_Data_Admin`
- [x] Check-only deploy passes
- [x] Deploy the data model
- [x] Assign `Distributor_Data_Admin` to the admin user
- [x] Seed script: partner accounts and contacts, products and price book entries, warehouses and stock, orders in every fulfillment status, return requests
- [x] Apex test for the seed script
- [x] Deploy `SeedData` and `SeedDataTest`
- [x] Load data: 3 partners, 6 contacts, 8 products, 2 warehouses, 16 stock levels, 18 orders, 36 order lines, 3 return requests; since 2026-12-18 each partner has its own order history: 33 orders, 66 lines, 6 return requests (D-77)

## Phase 2: Agentforce

- [x] Decide: Service agent from the start, with a dedicated agent user
- [x] Decide: the partner account comes from a session variable in phase 2; the portal sets it from the logged-in user in phase 4
- [x] Decide: "list my return requests" is the Flow action, the rest are Apex
- [x] Decide: Agent Script; Git holds the `AiAuthoringBundle` and the action implementations, not generated runtime metadata (see [research](investigation/01-agent-authoring.md))
- [x] Agent user access in the repo: permission set `Distributor_Agent_Access` (Einstein Agent licence), role `Partner_Service_Agent`, read sharing rule on `Return_Request__c` (deployed)
- [x] First agent user, created by hand in Setup (Partner Service Agent; role, four permission sets, read access to all return requests confirmed)
- [x] Second agent user, created with `sf org create agent-user`, to compare the two ways (role and `Distributor_Agent_Access` assigned afterwards; same record access as the first)
- [x] Apex service layer and invocable wrappers: order status, stock availability, create return request (validated, not deployed)
- [x] Flow action: list the partner's return requests (`List_Return_Requests`, record collection output, Apex test; deployed and smoke-tested)
- [x] Confirm in the agent that a record collection works as a Flow action output (it does, OQ-2)
- [x] Apex grounding for the prompt template: `GetReturnRequestFactsAction` with service, selector and domain rules (26 returns tests, validated, not deployed)
- [x] Flex prompt template `Explain_Return_Request`, built by hand in Prompt Builder, previewed on three cases, activated and retrieved into the repo
- [x] Apex tests for the service layer and wrappers (28 tests with the seed tests)
- [x] Reorganize into feature folders with selector and domain layers (40 tests, validated)
- [x] Deploy the Apex actions (61 components, 40 tests) and smoke-test the read-only actions on org data
- [x] Agent Script: system block, subagents (orders, stock, returns), instructions, actions
- [x] Validate and preview, live-test in Builder, commit version 2 and activate it (D-47)
- [ ] Agent tests (`AiEvaluationDefinition` / Testing Center)

## Move onto the delivery kit (inside phase 2)

The project adopts the owner's Salesforce delivery kit as its base, since kit 1.2.0 with its practice profile. Phase 2 resumes with M6.

- [x] M0: extend the kit — hook fixes, Agentforce metadata types, several projects in one repository, GitHub Issues as the tracker, Agentforce guidance and AGT rules, domain classes (kit 1.1.0, 1.1.1)
- [x] M1: repository layout — `projects/agentforce-distributor/`, `exercises/`, root README and shared CLAUDE.md
- [x] M2: copy the kit into this project with `init.sh` (prefixes `DST_` / `Dst` / `dst`, GitHub, the repository's issues; kit 1.1.1, values in `kit.env`)
- [x] M3: move the metadata into the kit's layout (flat by type, features in `project.config.json`), docs into the kit's documents (validated with 53 tests; on the local branch `meta/kit-layout`)
- [x] M4a: `DstDml`, every write through it (PR #2, deployed). The rest of M4 — Parameters, Switches, Logger, test libraries — is not done: the practice profile does not ask for it (D-44)
- [x] ~~M5: prefixed metadata in the org~~ — dropped: the practice profile asks for no prefixes; names stay as they are (D-45)
- [x] Practice profile: the project moves from the kit's delivery profile to its practice profile (kit 1.2.0, D-43)
- [ ] M6: resume phase 2 — prompt template (done), Agent Script (version 2 committed and active, live test passed on seven scenarios), agent tests

## Phase 3: Data Cloud

- [x] Agree on scope: all parts, the two minimum ones first (D-49)
- [x] Set up the Data Cloud instance (Setup → Data Cloud Setup Home → Get Started; started by the owner)
- [x] Research: how to get the CSV in, permissions, how the agent reads a DMO ([research](investigation/03-data-cloud-erp-stock.md); D-50, D-51)
- [x] ERP stock CSV (invented data, keys matching the seed's external ids): `data/data-cloud/erp-stock-export.csv`
- [x] Data stream from the CSV through File Upload (`ERP_Stock_Export`, DLO `ERP_Stock_Export__dll`, 16 records)
- [x] DLO to DMO mapping (custom DMO `ERP_Stock_Level__dlm`, category Other, 16 records; D-52)
- [x] Agent user access to the DMO (`default` data space on `Distributor_Agent_Access`, deployed; D-53)
- [x] Flow action: stock from Data Cloud (`Get_ERP_Stock`, active; `check_erp_stock` in agent version 5, built in Builder and in code, tested live; version 5 active since 2026-12-13, D-54)
- [x] Apex: stock from Data Cloud, compared with `Stock_Level__c` (`sfsqlquery` with parameters, `CdpQuery` for comparison; `compare_stock_sources` in agent version 6, active; D-55, D-56, D-57)
- [x] Ingestion API stream for the same feed, through the CLI and the Connect API; the only source of the DMO (D-58, D-59):
  connection `ERP Stock Feed`, schema, data stream, mapping, external client app `Distributor_ERP_Feed` (JWT), the
  integration user, 16 rows sent with `tools/ingest-erp-stock.sh`, agent answers checked
- [ ] Optional, owner, separately: build an Ingestion API connector, data stream and mapping in the UI (Data Cloud Setup →
  Ingestion API, upload `data/data-cloud/erp-stock-ingestion-schema.yaml`) and compare with the CLI version. Use a
  test connector without a DMO mapping, so the DMO keeps one source (D-59)
- [x] Unstructured data (D-60, [research](investigation/04-unstructured-data.md)):
  - [x] Invented documents: return and warranty terms, spec sheets for Power Tools, Hand Tools, Fasteners (PDF)
  - [x] Agentforce Data Library from the PDFs, through the CLI (ADL API, Beta): `tools/data-library.sh`, library
    `Distributor_Reference_Documents` ready with search index and retriever `File_Distributor_Reference_Documents`
  - [x] Knowledge space through the CLI (Data 360 Connect API): tried, blocked by failed provisioning, removed (D-61)
  - [x] Hand-built pieces, from files attached to a CRM record (D-61):
    - [x] Account `Distributor Documents` with the four PDFs attached
    - [x] Permission Query Non Vetoed Files on the Data Cloud Salesforce Connector permission set (Setup)
    - [x] Data stream `Account_Home` active (it comes mapped), 4 accounts in the Account DMO
    - [x] Content_Bundle deployed (UI); relationship from Content Document Relationship to Account (Connect API)
    - [x] Search index `Distributor_Files` with file attachments, search check with SQL
    - [x] Custom SQL retriever `Distributor Files` on the index, active; its own answers are tested with the template
  - [x] Flex prompt template `Answer_From_Documents` on the custom retriever, deployed and tested by itself
  - [x] The template as an agent action in the repository's script, in Returns and Stock; script validated
  - [x] Live preview of the script: eight questions, documents answered with the right source, agent user's access enough
  - [x] Ukrainian answers: locale `uk` (Beta) in the script, previewed
  - [x] Version 7 published, active and tested since 2026-12-16 (D-62)
  - [x] Compare the variants: same search, different answers around it; the agent keeps the template (D-63)
  - [ ] Optional, owner, separately: build a Data Library in the UI (Setup → Agentforce Data Library) and compare
- [x] Calculated insights ([research](investigation/05-calculated-insights.md), D-64):
  - [x] SQL and request body for `ERP_Stock_By_Product__cio`, checked as a plain query
  - [x] Created in the org through the Connect API, run once by hand; its 8 rows equal the query
  - [x] Keep it fresh: scheduled Apex `RefreshCalculatedInsightsJob` runs it hourly, since this org ignores insight
    schedules; the deployment setting it needs is in the repository (OQ-6, D-70)
  - [x] Let the agent read it ("which products are running out?"): `list_low_stock` in agent version 8, active since
    2026-12-18 (D-65, D-69)
  - [x] Partner insight from orders and returns (D-76):
    - [x] CRM data streams `Order_Home`, `OrderItem_Home`, `Return_Request_Home` through the Connect API, mapped to
      Sales Order, Sales Order Product and a custom DMO `Return_Request__dlm`; 18 orders, 36 lines and 3 returns,
      equal to the CRM
    - [x] Seed data with a different profile per partner (D-77), reseeded; the streams carried the deletes, the DMOs
      hold 33 orders, 66 lines and 6 returns, equal to the CRM
    - [x] Two insights (D-78), `Partner_Order_Summary__cio` (activated orders: count, amount, average, days since
      the last order) and `Partner_Return_Summary__cio` (returns: count, quantity, approved, rejected, open); first
      run equal to the CRM
    - [x] Their refresh in `RefreshCalculatedInsightsJob` and the action `get_partner_summary` (`GetPartnerSummaryAction`)
      in the `orders` subagent, deployed; live preview of the local script passed
    - [x] Publish and activate the agent version with `get_partner_summary`, together with the partner profile work
      of the messenger gateway, which changes the same script: in version 10 and every version since (16 active)
- [x] Identity resolution (D-83, [research](investigation/09-identity-resolution.md)):
  - [x] Second source: object `erp_contact` on the ERP connection, stream and mappings to Individual, Contact Point
    Email and Contact Point Phone; 8 invented ERP contacts sent
  - [x] Activate `Contact_Home` (in the UI) and run it: 14 Individuals, 6 from the CRM and 8 from the ERP
  - [x] Ruleset `Partner People` (`PPL1`, UI): fuzzy name with normalized e-mail or phone, CRM names first; 14
    records gave 11 unified profiles (21 %); configuration in `data/data-cloud/identity-resolution-partner-people.json`
  - [x] Decide about Sofiia / Sofia, which fuzzy Medium Precision keeps apart: left apart on purpose (D-83)
  - [x] Make the phone rule work: CRM contacts got phones, the phone also mapped to `FormattedE164PhoneNumber`; Andrii
    Bondar now merges by phone, 10 profiles. A number without the country code does not match
- [x] Segments (D-87, [research](investigation/10-segments.md)):
  - [x] Partner insights start from Account, so the segment builder offers them
  - [x] `Risky Partners` on Account: no activated order for 30 days or three return requests; Kestrel
  - [x] `Risky Partner People` on the unified profiles, through the insight `Partner_Person_Risk__cio`; Iryna and Andrii
  - [x] The segment reaches the CRM (D-88): `RiskyPartnerFollowUpJob`, hourly at minute 35, gives the account owner a
    follow-up task per partner in Risky Partners (one per 30 days) and publishes the segment for the next run;
    deployed 2026-12-20 (12 tests), live run made the task for Kestrel and a second run none

## Phase 3b: The agent calls the ERP

- [x] Research: Named and External Credentials, Cognito M2M, costs, expected traps ([research](investigation/06-erp-callout.md))
- [x] Decide: credit position and sales order, Cognito client credentials, CDK, DynamoDB (D-66)
- [x] Mock ERP on AWS: CDK stack `DistributorErpMock` in `erp-mock/` (Cognito with resource server and app client, HTTP API with JWT authorizer, Lambda, DynamoDB), seeded credit data, created 2026-12-18 and checked with `curl`: scopes, replay, key reuse, credit limit and its race, blocked partner, throttling
- [x] Salesforce: External Credential and Named Credential in the repository with URLs from `.env` (D-67); principal access on `Distributor_Agent_Access`; deployed 2026-12-18; client id and secret on the principal through the Connect API (status Configured)
- [x] Apex: `get_credit_position` (`GetCreditPositionAction` → `CreditPositionService` → `AccountSelector`, `ErpClient`), `HttpCalloutMock` tests (11), deployed 2026-12-18 with the action and `Account.Partner_Code__c` on `Distributor_Agent_Access`
- [x] Apex: `create_erp_order` in two steps, simulate then create (D-71): ERP route `POST /sales-orders/simulate` deployed, `ErpOrderRules`, `ErpOrderService`, `CreateErpOrderAction`, 30 ERP tests, deployed 2026-12-18
- [x] Agent Script: subagent `erp_account` with `get_credit_position`, live preview as BOR-001, KES-002 and MAR-003 (English and Ukrainian), answers match the ERP; first call 3.1 s, then under 1.6 s
- [x] Agent Script: `create_erp_order` in `erp_account` with the two-step instructions; live preview: simulate, confirm, create, replay, credit refusal, block (instructions tightened twice)
- [x] Publish and activate a new agent version: version 9, active since 2026-12-18 (D-72)
- [ ] What went wrong: pitfalls, knowledge base

## Phase 3c: The agent in messengers

- [x] Research: Slack, Teams, Telegram, WhatsApp and Bring Your Own Channel; what the org has ([research](investigation/07-messengers.md))
- [x] Decide: Telegram first, through a bridge on AWS and the Agent API; partner tied by a one-time code (D-73, D-74)
- [x] Telegram: bot `@dst_partner_practice_bot` ("Distributor Partner Service (practice)") created 2026-12-18 through the owner's Telegram Web, each message to BotFather after the owner's yes
- [x] Salesforce, first cut for Telegram: `Messenger_Link__c`, link service and REST, quick action, External Client App `Distributor_Telegram_Bridge`, API-only user with `Distributor_Messenger_Bridge` (deployed 2026-12-18, 13 tests)
- [x] Decide: one gateway with adapters instead of a bridge per messenger (D-75)
- [x] Salesforce for the gateway: codes with no channel, channel checked against the picklist, quick action "Issue Messenger Code", External Client App `Distributor_Messenger_Gateway`; deployed 2026-12-18 (14 tests); the Telegram-named flow, quick action and app deleted; the user renamed "Messenger Gateway"
- [x] AWS: stack `DistributorMessengerGateway` in `messenger-gateway/` (ingress with adapters, FIFO queue and dead letters, conversation core; 15 tests), deployed 2026-12-18; unknown path 404, missing or wrong Telegram secret 401
- [x] SSM: My Domain URL, agent id, a generated Telegram webhook secret
- [x] SSM: bot token (owner), consumer key (from `/apps/oauth/credentials`), consumer secret (owner, from Setup after a verification code); the gateway user gets a client credentials token with `api`, `chatbot_api`, `sfap_api`
- [x] The Telegram webhook (`scripts/telegram-webhook.sh`), registered 2026-12-18
- [x] Live test, first part: `/start`, a code issued on Borealis Hardware linked the chat, "account information" answered with the ERP credit position
- [x] Decide and build: a chat is tied to a partner's contact, not the account; the account is the contact's current one (D-78). Deployed 2026-12-18 (26 components, 22 tests): the old link deleted, `Account__c` and the account's quick action deleted, "Issue Messenger Code" on the Contact Layout (by hand, out of the Account Layout); the gateway redeployed; the agent reads the contact's title, e-mail and phone and the partner tier
- [x] Live test, rest (2026-12-18): linked through Olena Hrytsenko's contact; an order with confirmation (simulate, then `SO-261218-UKUH2`, 445.50 EUR, found in the ERP table); `/new`; `/unlink` (link Revoked, chat hash cleared); an unlinked chat asked for a code. Gateway log: no errors, agent answers in 7–13 s. The agent switched to English after a message with only a PO number and product words
- [x] Phase B: the agent knows the person (`partner_contact_id`, a partner profile action, greeting by name) and keeps the partner's language (the messenger's language passed as a variable) (D-79). Deployed 2026-12-18 (6 components, 20 tests); preview with live actions: the profile read once, the name in the first answer only, Ukrainian after a message with only a PO, "who am I" answered from the profile, another company's credit refused; agent version 10 published and active; the gateway redeployed; live in Telegram (2026-12-19): relinked with a new code, "who am I and how much credit" answered in Ukrainian with "Олено", the profile and the ERP credit, which now counts the Telegram order
- [x] Phase C: where an order came from and who placed it (channel and person on the ERP order, a task on the contact) (D-80). Deployed 2026-12-19: ERP mock, Apex (6 components, 27 tests), agent version 11, gateway; preview showed the order action getting contact and channel from the session. Live in Telegram: `SO-261218-EGGTE` (PO-TG-2026-002, 222.75 EUR) holds `channel` Telegram and `placedBy` Olena Hrytsenko in the ERP, and a completed task "ERP order SO-261218-EGGTE via Telegram" sits on Olena and Borealis
- [x] Plain-language order test (2026-12-19): "два шуруповерти і коробку саморізів по дереву на наступний тиждень, наше замовлення 4512" found the drill, the wood screws and the PO, but made the box 1 unit and dropped the week. Fix (D-81): ask about packages, a requested delivery day in the ERP. Deployed 2026-12-19: ERP mock, Apex (7 components, 30 tests), agent version 12. Preview first sent "our order 4512" to the orders subagent (an existing-order lookup); sharper subagent descriptions fixed it in two runs in a row. Live in Telegram: the agent greeted Olena and asked for the number of screws in units and the calendar day next week
- [x] BYOC step A (2026-12-19): Messaging Settings has a Bring Your Own Channel section; with *Messaging* switched on (owner's yes) it offers native WhatsApp, Facebook Messenger, Apple Messages for Business and LINE ([research](investigation/08-messaging-byoc.md))
- [ ] WhatsApp through the gateway (D-82): adapter, handshake, signature (25 tests) and the picklist value deployed 2026-12-19; `/whatsapp` answers 502 until Meta's secrets are in SSM. Paused by the owner at Meta's business portfolio step (no Meta app created): Slack first
- [x] Slack through the gateway (D-84): adapter, signature, url_verification (30 tests), picklist value (12 tests), app manifest script; deployed 2026-12-19. The owner made the app "Distributor Partner Service" from the manifest in the Trailhead Slack workspace and stored the signing secret and bot token; Event Subscriptions verified. Live (2026-12-19): a new code on Olena linked the DM; "who am I and what is our credit" answered in Ukrainian with "Олено", the profile and the ERP credit (first answer 16.7 s, no Slack retries, no errors); "3 boxes of M4 screws, next week Tuesday" made the agent ask for units and a calendar day; `SO-261219-JN4EB` (PO-SL-2026-001, 300 wood screws, 5625.00 EUR, delivery 2026-12-22) holds `channel` Slack and `placedBy` Olena in the ERP, and a completed task "ERP order SO-261219-JN4EB via Slack" sits on Olena and Borealis. Seen: the gateway's fixed link text is English and says "partner account"; the agent asks for a date instead of offering the nearest Tuesday; the demo screw price (18.75 EUR each) is far too high
- [x] Fixes from the live tests (D-85): the contact's first name from the link resource (formula field), the gateway's texts in both languages when the messenger sends none and the name in the linked message, a `delivery_calendar` session variable with named weeks (33 gateway tests), the agent's catalogue units and full product names, the ordered products in a credit refusal (13 tests), the Telegram command menu. Deployed 2026-12-19: Apex, agent version 13 (active), gateway, menu. Preview with live actions found what only plain language shows: with a bare list of days "next Tuesday" became 29.12 instead of 22.12 (fixed by naming the weeks), "two drills on Friday, our order PV-091" went to the order lookup (fixed in the orders description), and "2500 screws" became 2500 boxes refused for credit with no box size in sight (fixed by the refusal naming the products). After the fixes: 3 boxes = 3000 screws, 56.25 EUR, Tuesday 22.12; 2 drills, Friday 25.12; 2500 screws offered as 2 or 3 boxes. Left: the summary wrote "3000 pieces x 18.75 EUR" for 3 boxes. Live retest in Slack (2026-12-19): `unlink` and the answer in both languages; a new code linked the DM with "Готово, Olena: …" and "Done, Olena: …" in one message; "2500 screws 4x40 on Tuesday next week, our order 4513" was read as a new order, refused for credit, and the agent offered 2 or 3 boxes of 1000 for Tuesday 22.12 from the gateway's calendar; "3 boxes" priced 56.25 EUR; `SO-261219-YR54F` (PO 4513, 3 x DST-3001, delivery 2026-12-22, channel Slack, placed by Olena) is in the ERP with its task on Olena and Borealis. Gateway: no errors, answers in 7.6–15.6 s. Seen: when the first answer of a session is a refusal the agent leaves out the greeting by name (also in preview); the help text in Slack still shows "/new"
- [x] Agent tests (D-86): 11 turn-level tests in `specs/Partner_Service_Agent-testSpec.template.yaml`, run by `tools/agent-tests.sh` against the active version with live actions (nothing is placed). v13: topics 11/11, actions after expecting the router's profile action 11/11, answers 10/11 (without a calendar the agent worked out 22.12 itself), first answers greeting by name 6 of 10. Fixed in v14 (greet also in a refusal, never work out a date without the calendar): answers 11/11, greetings 7 of 10, so 7 of 11 cases pass in all. Still without a greeting: "who am I" ("Ви — Олена Гриценко…"), the refusal of another company's credit, a question back, and once "Olena," in Latin letters. v15 (every first answer opens with the first name in the vocative, "Олено, …"; a boxed product's price written per box): all greetings, but without a calendar the agent priced "on Tuesday" itself again and the LLM judge passed it; a `# mustNotCall: <action>` comment in the spec, checked by the script, now catches it (10 of 11). v16 (the date rule as an `if` on `delivery_calendar`, so a session without a calendar sees only "ask"): preview asked twice in a row without the calendar and priced Tuesday 22.12 with it; **11 of 11** (2026-12-20). Also deployed: Slack's help without slashes. Seen: one answer slipped a Russian word ("Также") into Ukrainian
- [ ] Native Agentforce in Slack (an Employee agent), for comparison
- [ ] WhatsApp through Salesforce Messaging, for comparison: needs a Meta Business Account and a number of its own
- [ ] The gateway inside Salesforce Messaging through Bring Your Own Channel (Telegram)
- [ ] Next adapters: Slack (Employee agent), WhatsApp and Teams after a feasibility check

## Phase 4: Portal

- [x] Enable Digital Experiences (irreversible; 2026-12-20, at the owner's request)
- [x] Experience Cloud site and partner login
  - [x] First partner user: Olena Hrytsenko of Borealis Hardware, custom profile and two permission sets (D-90)
  - [x] Site `Distributor Partners`, Build Your Own (LWR), path `partners`, live, partner profile as member (D-91)
  - [x] Sign in as the partner: "Administrators Can Log in as Any User" on (owner's yes), Login As opens the site as
    Olena (audit trail: "Logged in using Login-As access for Olena Hrytsenko")
- [x] Enhanced Chat channel and the agent embedded in the site
  - [x] Queue `Partner Support`, escalation flow `Route_To_Partner_Support`, Enhanced Chat v2 connection, version 17 active (D-92)
  - [x] Channel and deployment (terms accepted by the owner)
  - [x] Embedded Messaging on the site with credential-based user verification (D-93): the chat opens for Olena, and the session's end user is her
  - [x] Orders, CRM stock and the ERP credit as Olena, proven with her Apex logs (OQ-7)
  - [x] Data Cloud on the portal with the Portal tag and an Allow policy (D-95): ERP stock, low stock, partner summary
  - [x] The documents retriever for partners: sharing rule on the documents account (OQ-8, D-96)
  - [x] Data Cloud only through permissions: both policies need a custom permission from a permission set (D-98)
  - [x] A record-level policy for partner rows: not buildable in this org (no join block, no `$User.AccountId`), decided in D-98
  - [x] The site's bundle in source, org values as placeholders (D-99)
  - [x] The account from the logged-in user: Get Site Partner in the router, version 18 (D-94)
- [x] Verify the agent sees only the partner's own account data: sharing, agent user permissions, guest versus authenticated
  - [x] Guest: the portal sends a visitor without a session to the login page, the chat does not load, no self-registration
  - [x] "Administrators Can Log in as Any User" turned off again after the portal tests (2026-12-21)
  - [x] Second partner Iryna (Kestrel): CRM and the agent keep each partner to their own account
  - [x] Partners read their own return requests: master-detail to Account, Controlled by Parent (D-97)

## Phase 5: Wrap-up

- [x] What works, Developer Edition limitations, what to do differently ([wrap-up](05-wrap-up.md))
- [x] Skills that can honestly be claimed in a portfolio
- [x] Blog post candidates
