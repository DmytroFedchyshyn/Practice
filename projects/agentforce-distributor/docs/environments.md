# Environments

**Internal · Agentforce Distributor**
**Status:** project-owned page beside the practice profile's four documents. Credentials and usernames
never go here: the repository is public.

## Orgs

| Org | Alias | Type | What it is for |
|---|---|---|---|
| Build org | `agentforce-dev` | Developer Edition with Agentforce and Data 360, API 68.0 | Everything: build, data, the agent, Data Cloud and the portal. One org, one developer |
| CI | `agentforce-ci` | — | Not set up: the pipeline's Apex validation needs a sandbox, which a Developer Edition does not have. Validation runs by hand |

## Users the build relies on

| User | How it is made | Access |
|---|---|---|
| Admin (the owner) | The org's own | `Distributor_Data_Admin` |
| Partner Service Agent | Setup → Users (agent user, Einstein Agent licence) | Role Partner Service Agent; Agentforce Service Agent Secure Base, Agentforce Service Agent User, Prompt Template User, `Distributor_Agent_Access` |
| Partner Agent CLI | `sf org create agent-user` | Role Partner Service Agent; Agentforce Service Agent Object Access, Agentforce Service Agent User, Prompt Template User, `Distributor_Agent_Access` |
| Olena Hrytsenko (partner, Borealis Hardware) | Contact's user, 2026-12-20, `sf data create record` | Profile `Distributor Partner User` (Partner Community licence), partner role of Borealis; `Distributor_Partner_Access`, permission set licence Data Cloud and `Distributor_Partner_Data_Cloud`. No password, no site yet. Username in `.env` as `PARTNER_USER` |
| Iryna Savchuk (partner, Kestrel Supply Co) | Contact's user, 2026-12-21, `sf data create record` | Same as Olena; username in `.env` as `PARTNER_USER_2` |

## Org data changed by hand

- The Developer Edition's 17 demo products (GenWatt, Installation, SLA) are inactive (`IsActive = false`), not
  deleted (decision D-36).
- Testing Center experiments created return requests `RR-00003` (legacy Testing Center, Simulate Mode, version 3) and
  `RR-00004` (new Testing Center, conversation-level, Live Mode, version 2); both were deleted afterwards (recycle bin).
- Testing Center suites: five in the legacy Testing Center (`AiEvaluationDefinition`, Setup) and three in the new one
  (Agentforce Studio → Tests: a Live and a Simulate conversation suite, a Simulate turn-level suite on version 3), all
  from the experiments recorded in the pitfalls.
- Data Cloud was set up from Setup → Data Cloud Setup Home → Get Started (phase 3). The setup created the `default`
  data space, the standard data model objects and 17 inactive Salesforce CRM data streams named `<Object>_Home`
  (Account, Contact, Pricebook2 and others), with nothing ingested yet.
- Data stream `ERP_Stock_Export` (File Upload, category Other, primary key `stock_key`) loaded
  `data/data-cloud/erp-stock-export.csv` into the data lake object `ERP_Stock_Export__dll`: 16 records.
- The DLO `ERP_Stock_Export__dll` is mapped to the custom data model object `ERP_Stock_Level__dlm` (ERP Stock
  Level, category Other, primary key `stock_key__c`): the nine CSV fields plus four system fields, 16 records.
- Process Automation Settings: **Let admins debug flows as other users** was turned on (phase 3) for the Data
  Cloud access experiment.
- `Distributor_Agent_Access` was deployed with the `default` data space (D-53); before that the data space had been
  ticked and unticked by hand for the access experiment. Flow `Get_ERP_Stock` is deployed and active (version 1, activated 2026-12-12).
- Partner Service Agent has a committed version 3 that creates return requests without asking for confirmation. It
  exists only for the Testing Center experiment and must never be activated (D-48).
- Apex `ErpStockSelector`, `StockComparisonService` and `CompareStockSourcesAction` are deployed (2026-12-13), and
  `Distributor_Agent_Access` grants the action class and `AccessGeniePlatform` (D-56).
- Version 6 of Partner Service Agent (2026-12-13) adds `compare_stock_sources`; published from the repository's
  script, tested live as the agent user. Active from 2026-12-13 until version 7 (D-57).
- Version 7 (2026-12-16) adds `answer_from_terms` and `answer_from_spec_sheets` on the template
  `Answer_From_Documents`, and Ukrainian answers; published from the repository's script. Active from 2026-12-16
  until version 8 (D-62).
- Version 8 (2026-12-18) adds `list_low_stock` on `ListLowStockAction`, which reads the calculated insight
  `ERP_Stock_By_Product__cio` (D-65); published from the repository's script. Active on 2026-12-18 until version 9 (D-72).
- Version 9 (2026-12-18) adds the `erp_account` subagent with `get_credit_position` and `create_erp_order`, which call
  the mock ERP on AWS through the `Distributor_ERP` Named Credential. Published with `--skip-retrieve`; active from
  2026-12-18 (D-72).
- Deployment Settings: "Allow deployments of components when corresponding Apex jobs are pending or in progress" is on
  (`doesSkipAsyncApexValidation` `true`, from the repository's settings file, 2026-12-18, D-70).
- Scheduled Apex job `Refresh calculated insights` (`RefreshCalculatedInsightsJob`, hourly at minute 5, owned by the
  admin) runs `ERP_Stock_By_Product__cio`, since 2026-12-18 (OQ-6). Stop it in Setup → Scheduled Jobs.
- Apex `ErpStockInsightSelector`, `LowStockService`, `ListLowStockAction` and their tests are deployed (2026-12-18);
  `Distributor_Agent_Access` grants `ListLowStockAction`.
- The agent user's old trace flag (from the callout experiment) was reused on 2026-12-13 with the new debug level
  `Dst_Agent_Debug` for one hour, then expired again.
- Data Cloud has an Ingestion API connection labelled `ERP Stock Feed` (2026-12-13, through the Connect API) with
  the schema object `erp_stock_level`, an active data stream `ERP_Stock_Feed_erp_stock_level_<suffix>` (category
  Other, key `stock_key`, upsert) and a mapping of its DLO to `ERP_Stock_Level__dlm`. It is the DMO's only source
  since 2026-12-14 (D-59): 16 rows exported 2026-12-14 09:00 UTC. The file stream `ERP_Stock_Export` and its DLO
  remain, unmapped.
- Agentforce Data Library `Distributor_Reference_Documents` (2026-12-14, through the ADL API with
  `tools/data-library.sh`) holds the four PDFs of `data/documents/`. It built the DLO and DMO
  `ADL_Distributor_Ref`, the search index `ADL_Distributor_Ref` and the retriever and retriever action
  `File_Distributor_Reference_Documents`. Not attached to the agent yet.
- Account `Distributor Documents` (2026-12-15, by CLI) is a technical record, not a partner: it only holds the four
  PDFs of `data/documents/` as Files, the source for the hand-built search index (D-61).
- The permission set Data Cloud Salesforce Connector has Query Non Vetoed Files on (2026-12-15, by hand in Setup), so
  the CRM connector can read files.
- Calculated insight `ERP_Stock_By_Product__cio` (2026-12-16, Connect API), not scheduled: Developer Edition ignores
  schedules, so it is run by hand (`POST .../actions/run` with the body `{}`). Last run 2026-12-18 (D-64).
- Calculated insights `Partner_Order_Summary__cio` and `Partner_Return_Summary__cio` (2026-12-18, Connect API, D-78),
  not scheduled; created `ACTIVE` with no run, first run started by hand 2026-12-18. Since the deployment of
  2026-12-18 `RefreshCalculatedInsightsJob` runs them with `ERP_Stock_By_Product__cio`. Since 2026-12-19 both start
  from Account (`PATCH`, D-87).
- Calculated insight `Partner_Person_Risk__cio` (2026-12-19, Connect API, D-87), run by the same job since its
  deployment that day. 4 of the 10 insights of Developer Edition are used.
- Segments `Risky Partners` (Account) and `Risky Partner People` (Unified Individual PPL1), 2026-12-19, built in the
  UI, `NoRefresh`: published by hand (`POST /ssot/segments/{segment id}/actions/publish`). Last publish 2026-12-19:
  Kestrel Supply Co; Iryna Savchuk and Andrii Bondar. Since 2026-12-20 `Risky Partners` is published every hour by
  `RiskyPartnerFollowUpJob` (D-88); `Risky Partner People` is still published by hand.
- Scheduled Apex job `Risky partner follow-up` (`RiskyPartnerFollowUpJob`, hourly at minute 35, owned by the admin),
  since 2026-12-20. Its first run, by hand, created the task "Risky partner follow-up: Kestrel Supply Co" (High, due
  2026-12-22) for the account owner. Stop it in Setup → Scheduled Jobs.
- Digital Experiences enabled on 2026-12-20 (Setup → Digital Experiences → Settings, by Claude in the owner's Chrome at
  the owner's request). Irreversible: the sites domain is the My Domain name on `my.site.com` and cannot change. No
  site yet; the `Partner Community User` profile is now available (D-89).
- For the first partner user (D-90), 2026-12-20: the admin got the role CEO (a partner account's owner must have a
  role); Borealis Hardware is a partner account (`IsPartner`); profile `Distributor Partner User` cloned in Setup from
  Partner Community User; in source since D-100. `tools/partner-user.sh` repeats these steps for a new partner user.
- Site `Distributor Partners` (Build Your Own (LWR), path `partners`), live since 2026-12-20 (D-91): created and
  published from the CLI; in Administration the welcome e-mail was turned off and the site activated; the profile
  `Distributor Partner User` is a member (a `NetworkMemberGroup` record created from the CLI).
- Login Access Policies: "Administrators Can Log in as Any User" was on from 2026-12-20 to 2026-12-21 for the portal
  tests, and is off again.
- Partner Service Agent version 17 active since 2026-12-20 (version 16 plus the Enhanced Chat v2 connection, D-92):
  the connection added in Builder, the version published from the repository's script without the voice block and
  activated from the CLI.
- Enhanced Chat (2026-12-20, D-93): channel `Partner_Portal_Chat` (user verification on, routes to the agent, fallback
  queue Partner Support), its deployment published; Embedded Messaging on the site's home page. The deployment made a
  second site of its own, `ESW_Partner_Portal_…`. Olena got the Einstein Prompt Templates licence and Prompt Template
  User. A debug trace flag on Olena expires an hour after 21:35 UTC. One test conversation of hers waits in the
  Partner Support queue (nobody works it).
- Partner Service Agent version 18 active since 2026-12-20 (D-94: Get Site Partner in the router), published from the
  repository and activated from the CLI. The trace flag on Olena was extended to 23:36 UTC.
- Data governance (2026-12-21, D-95, UI): tag `ExternalData.Visibility.Portal` on 8 objects and the active policy
  `Partner Portal Objects` (Authenticated External User, Allow, objects classified Portal). The policies are in source
  since D-100; the tags are not (click-path in `data/data-cloud/README.md`).
- 2026-12-21 (D-98, UI): "All Data Access Ruleset" limited to users with `Distributor_Data_Cloud_Access`,
  `Partner Portal Objects` to users with `Distributor_Partner_Data_Cloud_Access`. `Distributor_Data_Admin` was taken
  from the admin for a few minutes to test the denial, and assigned again.
- 2026-12-21: a temporary documents probe (Apex class, LWC on the portal home page, permission set `Dst_Docs_Probe`)
  was deployed, used and deleted again; two manual shares of `Distributor Documents` to Olena were deleted, the
  sharing rule `Partners_Read_Distributor_Documents` (D-96) replaces them.
- Second partner user (2026-12-21): Iryna Savchuk of Kestrel Supply Co (now a partner account), same profile,
  permission sets and licences as Olena; username in `.env` as `PARTNER_USER_2`.
- Data stream `Account_Home` is active since 2026-12-15 (UI); its first run brought all 4 accounts into the Account DMO.
- Data stream `Contact_Home` is active since 2026-12-19 (UI, it had been created inactive); its first run brought the
  6 contacts into Individual and the contact points. The ERP connection carries a second object, `erp_contact`, with its
  own stream since 2026-12-19: 8 invented ERP contacts (D-83).
- Identity resolution ruleset `Partner People` (`PPL1`, Individual, 2026-12-19, UI): 1 of the 2 rulesets of Developer
  Edition; runs only by hand (Run Ruleset, or `POST /ssot/identity-resolutions/{record id}/actions/run-now`). Last run
  2026-12-19: 14 records, 10 unified profiles. The phone of both contact streams is also mapped to Formatted E164 Phone
  Number since 2026-12-19 (UI).
- Changed by hand 2026-12-19: contact Andrii Bondar's phone set to `+44 161 496 0202` for the control run; `SeedData`
  writes the same number since then.
- CRM data streams `Order_Home` (Engagement, event date `EffectiveDate`), `OrderItem_Home` (Other) and
  `Return_Request_Home` (Engagement, event date `CreatedDate`) are active since 2026-12-18 (Connect API, from
  `data/data-cloud/crm-streams/`, D-76). They map to `ssot__SalesOrder__dlm`, `ssot__SalesOrderProduct__dlm` and the
  custom DMO `Return_Request__dlm` (Engagement); the first runs, started by hand, brought 18 orders, 36 lines and 3
  return requests, equal to the CRM. After the reseed of 2026-12-18 (D-77) they hold 33 orders, 66 lines and 6 return
  requests; the old records were deleted from the DMOs too.
- Content_Bundle (2026-12-15, UI) added the active data streams `ContentDocument_Home`, `ContentVersion_Home` and
  `ContentDocumentLink_Home`, mapped to the Content Document, Content Document Version and Content Document
  Relationship DMOs. A custom relationship (Connect API) links Content Document Relationship.Related Item to the
  Account DMO, N:1.
- Search index `Distributor_Files` (2026-12-15, Connect API, from `data/data-cloud/search-index-distributor-files.json`)
  on the Account DMO with file attachments, PDF only: 5 chunks of the four PDFs. A PDF attached to any account would be
  indexed too.
- Retriever `Distributor Files` (2026-12-15, Connect API, from `data/data-cloud/retriever-distributor-files.json`),
  type Custom SQL, version 1 active: hybrid search, 5 results, only files of the account `Distributor Documents`.
- Prompt template `Answer_From_Documents` (2026-12-16, version 2 active) answers from that retriever. Not used by the
  agent yet.
- The ERP feed's integration user (username only in `.env`) has the Salesforce API Integration and Data Cloud
  permission set licences and `Distributor_ERP_Ingest`; the external client app `Distributor_ERP_Feed` is deployed,
  its consumer key and the key pair are only local.
- Version 4 of Partner Service Agent (2026-11-25) adds a Carrier Status subagent on `CalloutProbeAction`: an
  earlier callout experiment, never activated, not in the repository.
- Version 5 (2026-12-13) adds `check_erp_stock`: made in Builder from version 2, then overwritten and committed by
  `sf agent publish` from the repository's script. Active from 2026-12-13 until version 6 (D-54).
- 2026-12-19: Setup → Messaging Settings → *Messaging* switched on (owner's yes); no channel created yet.

## Outside the org

- Mock ERP stack `DistributorErpMock` (2026-12-18, `erp-mock/`), AWS `eu-central-1`, in the owner's second account
  (CLI profile `portfolio-old`), not the one hosting the owner's sites. Its API and token URLs are CDK outputs
  (`erp-mock/cdk.out/outputs.json`, not in Git); the app client's secret is read in the AWS console only.
- ERP data changed by the smoke tests: BOR-001 has 2 test orders (365.40 EUR); KES-002 has 9 (1 328.40 EUR) and only
  21.60 EUR credit left, so any order of it is refused for credit until the data is reset; MAR-003 is unchanged and
  blocked. The account allows 10 concurrent Lambda executions.
- The agent's preview of 2026-12-18 placed SO-261218-ZUWHB for BOR-001 (PO-2026-118, 445.50 EUR); the ERP holds 12
  orders in all.

- External Credential and Named Credential `Distributor_ERP` (2026-12-18, deployed from the repository with the
  AWS URLs from `.env`); the principal `ErpIntegration` holds the Cognito client id and secret, entered through the
  Connect API. First callouts 2026-12-18 from the agent's live preview (credit position of all three partners). `Callout_Probe` (the earlier experiment) is still in the org, untouched.

- Telegram bot `@dst_partner_practice_bot` (2026-12-18), created with BotFather in the owner's Telegram account. Its
  token is the owner's and is kept out of Git and chat. Its command menu (/new, /unlink, /help, English and Ukrainian)
  was set by `messenger-gateway/scripts/telegram-commands.sh` on 2026-12-19.

- Messenger gateway (2026-12-18, D-75). Org: `Messenger_Link__c`, the link REST resource, quick action "Issue Messenger
  Code" (not on the page layout yet), External Client App `Distributor_Messenger_Gateway`, and the API-only user
  "Messenger Gateway" (username only in `.env`) with `Distributor_Messenger_Bridge`; the first, Telegram-named flow,
  quick action and app were deleted. AWS: stack `DistributorMessengerGateway` in `portfolio-old`, settings under
  `/distributor/messenger-gateway/` in SSM.

- Slack app "Distributor Partner Service" (2026-12-19, D-84), made from `messenger-gateway/scripts/slack-manifest.sh` in the
  owner's Trailhead Slack workspace and installed there (scopes `chat:write`, `im:history`; bot event `message.im`). Its
  signing secret and bot token are the owner's, stored in SSM as `slack/signing-secret` and `slack/bot-token`, and kept out
  of Git and chat.

## Findings at the start (phase 0)

- Licences are present for the whole plan: Partner Community and Customer Community (5 each), Agentforce Service Agent User, Enhanced Chat User, Data Cloud, Prompt Templates.
- The org exposes the metadata types we need: `Bot`, `GenAiPlannerBundle`, `GenAiPlugin`, `GenAiFunction`, `GenAiPromptTemplate`, `AiAuthoringBundle`, `AiEvaluationDefinition`, `MessagingChannel`, `EmbeddedServiceConfig`, `DigitalExperienceBundle`, `DataStreamDefinition`.
- Digital Experiences is not enabled yet (the `Network` object is unavailable). Enabling it is irreversible and fixes the site domain. Enabled on 2026-12-20 (see Org data changed by hand).
- "Messaging for In-App and Web" is now called Enhanced Chat.
- Developer Edition allows 150 LLM generation requests per hour. Expect this to matter for Testing Center runs.
- Data 360 developer org limits per the docs: one data space, 100 data streams, ruleset runs are not scheduled.
- Agent metadata has two models. Agent Script keeps a design-time `AiAuthoringBundle` (`.agent` file) that `sf agent publish authoring-bundle` turns into runtime metadata. Building an agent without Agent Script is now labelled legacy in the docs.
- **Correction (phase 2 research):** in API v68 (Winter '27) the runtime types are `AiAgentDefinition` and `AiAgentDefinitionVersion`, plus `GenAiPlugin` (subagent) and `GenAiFunction` (action). `Bot`/`BotVersion` are used only by Einstein Bots and `GenAiPlannerBundle` no longer exists. The earlier note that a deploy needs `Bot`/`BotVersion` came from v67-era sources. Both orgs must be on v68 to move agents with the new types.
- In Agent Script, topics are called subagents. Actions point straight at their implementation with `target: "apex://Class"`, `"flow://Flow"` or `"prompt://Template"`; `reasoning.actions` exposes them to the LLM as tools, `run @actions.x` calls them deterministically, `available when` gates them.
- `sf agent test` and `AiEvaluationDefinition` are documented as the pro-code side of the legacy Testing Center; a new Testing Center in Agentforce Studio is in beta and its pro-code docs are not out yet.
- `developer.salesforce.com` refuses scripted fetches (HTTP 403). The docs pages have Markdown twins (`.md` instead of `.html`) that load fine in a browser.

## References

- [Developer Edition with Agentforce and Data Cloud](https://help.salesforce.com/s/articleView?language=en_US&id=xcloud.overview_developer_edition_agentforce_datacloud.htm&type=5)
- [Agent Execution Context and Data Access by Type](https://help.salesforce.com/s/articleView?language=en_US&id=ai.agent_execution_data.htm&type=5)
- [Deploy the Agent to Your Experience Cloud Site](https://help.salesforce.com/s/articleView?language=en_US&id=experience.support_deploy_agent_to_site.htm&type=5)
- [Add User Identification to Agentforce Actions](https://help.salesforce.com/s/articleView?language=en_US&id=ai.service_agent_secure_actions_implement.htm&type=5)
- [Data 360 Limits and Guidelines](https://help.salesforce.com/s/articleView?language=en_US&id=sf.c360_a_limits_and_guidelines.htm)
- [Agent Metadata](https://developer.salesforce.com/docs/ai/agentforce/guide/agent-dx-metadata.html)
- [The New Agentforce Metadata and Development Lifecycle](https://developer.salesforce.com/blogs/2026/05/new-agentforce-metadata-and-development-lifecycle)
