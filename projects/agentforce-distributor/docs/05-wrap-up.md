# Wrap-up

Where the build stands at its end (2026-12-21), what the Developer Edition would not do, what would be done
differently, the skills the build honestly shows, and what is worth a blog post. The details sit in the
[plan](01-build-plan.md), the [decisions](02-decisions-log.md) (D-1 to D-99) and the [pitfalls](04-pitfalls.md).

## What was built

About four weeks (2026-11-24 to 2026-12-21), some 220 commits.

| Part | What works | Where |
|---|---|---|
| Data model | `Order` / `OrderItem` / `Product2` with custom fields, `Warehouse__c`, `Stock_Level__c`, `Return_Request__c` (master-detail to Account); idempotent seed: 3 partners, 33 orders, 6 return requests | Phase 1, D-4 to D-9, D-77, D-97 |
| Agent | Service agent `Partner_Service_Agent` in Agent Script, version 18 active: router plus subagents for orders, stock, returns and the ERP account; Ukrainian and English; 11 of 11 turn-level agent tests with live actions | Phase 2, 3c; D-10, D-47, D-86 |
| Actions | Apex in layers (action → service → domain → selector in user mode, writes through `DstDml`), three flows, two Flex prompt templates; 104 Apex classes, 185 Apex tests passing | `classes/`, `flows/`, `genAiPromptTemplates/` |
| Data Cloud | ERP stock through File Upload and then the Ingestion API (JWT), CRM streams for orders and returns, three calculated insights refreshed by scheduled Apex, documents in a search index with a custom retriever, identity resolution over CRM and ERP contacts, two segments, a segment that turns into CRM tasks | Phase 3, D-49 to D-65, D-76 to D-88 |
| ERP callout | Mock ERP on AWS (CDK: Cognito client credentials, HTTP API, Lambda, DynamoDB); External and Named Credential; credit position and a two-step order (simulate, then create with an idempotency key) | Phase 3b, D-66 to D-72 |
| Messengers | One gateway on AWS with adapters (Telegram, Slack; WhatsApp built and waiting for Meta), FIFO queue, Agent API; a chat is tied to a partner contact by a one-time code; channel and person recorded on the ERP order | Phase 3c, D-73 to D-85 |
| Portal | Experience Cloud LWR site, partner users on a custom profile, Enhanced Chat v2 with credential-based user verification: the agent runs as the logged-in partner; Data Cloud opened to partners by tag and policy, gated by custom permissions; isolation of two partners checked; the site in source with placeholders | Phase 4, D-90 to D-99 |

### Security model, in one paragraph

Every read and write runs in user mode, so the person behind the conversation decides what is visible: the
agent user in the messengers, the partner user on the portal. An order of another partner gets the same answer
as a missing one (D-14). Partners see their own account, orders, contacts and return requests through the
partner licence's sharing and the master-detail (D-97). Data Cloud has no "everyone" policy any more: the
internal ruleset and the portal policy each need a custom permission that a project permission set grants
(D-98). What is not enforced by the platform is row-level filtering of Data Cloud for partners; the actions
filter by the account that Get Site Partner reads from the logged-in user (D-94, D-98).

## What the Developer Edition would not do

| Limit | What it cost | Workaround |
|---|---|---|
| Record-level Data Cloud policy by account: the policy builder has no join, and `$User` has no `AccountId` | Partner rows in Data Cloud are not filtered by the platform | Filter in the actions by the logged-in user's account (D-98) |
| Calculated insight schedules are ignored | Insights went stale | Scheduled Apex runs them hourly (OQ-6, D-70) |
| Knowledge space provisioning failed | No Knowledge-based grounding | Files on a CRM record, a search index and a custom retriever (D-61) |
| Voice is not available | Builder's Enhanced Chat v2 connection added a voice block that broke activation | Removed by hand from the script |
| Salesforce Platform licence does not allow API Only | The gateway's client credentials user could not be a Platform user | A Salesforce licence (2 of 4 free) with Minimum Access and a permission set |
| Partner Community licence does not allow `AccessGeniePlatform` | Partners could not run Data Cloud SQL | A second permission set on the Data Cloud permission set licence |
| Native WhatsApp needs a Meta Business Account and a number | Not tried | The gateway adapter is ready, waiting for Meta's secrets |
| Segment publish can hang without an error (once for over 4 hours) | Unreliable segment refresh | Check the status and publish again; the CRM follow-up job publishes the segment for its next run (D-88) |
| Several features are Beta: Data Library API, locale `uk` | Behaviour may change | Recorded in the decisions with the date tried |

## What to do differently next time

1. **Decide the portal and the run-as user first.** The agent was built for the agent user and moved to the
   portal last; on the portal, Data Cloud denied partners everything (OQ-7). Testing one action as a partner
   user in week one would have shown the Data Cloud governance work early.
2. **Choose master-detail or lookup with the sharing model, not the data model.** D-7 kept a lookup "to keep
   the sharing open", and phase 4 had to change it with a destructive deploy of a sharing rule (D-97).
3. **No default "allow all" policy from day one.** It hid the fact that the agent user had no designed Data
   Cloud access (D-98).
4. **Tests that do not count the seed.** Four tests broke when the seed grew (pitfall of 2026-12-18), and were
   fixed only in phase 4.
5. **Agent tests from the first agent version.** They came in phase 3c (D-86) and immediately found answers the
   manual previews had passed.
6. **Put the hand-made org setup in source as soon as it works.** The site, the channel and the profile were
   built in the UI and pulled into the repository at the end, with placeholders for org values (D-99).
7. **Let the platform's builders create metadata, then read and trim it.** Builder-generated connections,
   channels and flows taught the metadata shape faster than the docs did, but always brought something extra.

## Skills the build honestly shows

Each line points to something in the repository that shows it.

- **Agentforce in source**: Agent Script with subagents, conditional instructions, variables and an `if` on
  session state; publish, activate and test from the CLI; turn-level agent tests with a script that also checks
  that an action was *not* called (`tools/agent-tests.sh`).
- **Agent actions in Apex and Flow**: invocable wrappers, rule failures as error codes plus one sentence,
  user-mode services, bulk-safe inputs; record collections as Flow outputs; Flex prompt templates grounded in
  Apex.
- **Data Cloud as a developer**: data streams (File Upload, Ingestion API with JWT, CRM), DLO to DMO mapping,
  SQL from Apex (`sfsqlquery`), calculated insights through the Connect API, search index and custom retriever
  for RAG, identity resolution rules, segments, data governance policies with tags and custom permissions.
- **Integration**: External and Named Credentials with OAuth client credentials, callouts with mocks, a
  two-step create with idempotency; the Agent API from an external service.
- **AWS for Salesforce work**: CDK stacks with Cognito, HTTP API, Lambda, DynamoDB, SQS FIFO and SSM; webhook
  signatures for Telegram and Slack.
- **Experience Cloud and Enhanced Chat**: LWR site, partner users and profiles, Embedded Messaging with
  credential-based user verification, Omni-Channel routing flow and queue, the site bundle in source.
- **Security by design**: user mode everywhere, the same answer for another partner's record and a missing one,
  sharing for external users, master-detail access, permission-gated Data Cloud.
- **Delivery discipline**: a decisions log, open questions and pitfalls kept during the work; small commits;
  secret scanning; org values replaced at deploy time.

Not claimed: production scale or load, a real ERP, a real Meta or Teams integration, a managed package, or
Data Cloud cost and credit planning.

## Blog post candidates

The portfolio's topic list already has most of these; new ones are marked. Each has its evidence here.

| Topic | Kind | Evidence |
|---|---|---|
| #73 An agent can't read a Data 360 DMO: data spaces, Allow All and "sObject type is not supported" | Pitfall | Pitfalls of 2026-12-12 and 2026-12-13, D-53, D-98 |
| New: Data 360 denies portal users every object — tags, the external user policy and custom permissions | Pitfall | D-95, D-98, OQ-7 |
| New: The documents retriever returns nothing for a partner — source record visibility | Pitfall | OQ-8, D-96 |
| New: Running an Agentforce agent as the logged-in portal user — Enhanced Chat v2 and credential-based verification | Guide | OQ-1, D-93, D-94, [research](investigation/11-portal.md) |
| #70 Agentforce DX: an agent as source code with Agent Script and the CLI | Guide | D-10, D-47, publish and activate pitfalls |
| #66 Testing an agent: turn-level tests, the router's action, and "must not call" | Guide | D-86, pitfalls of 2026-12-19 |
| #43 Deterministic agents: an `if` on a session variable instead of an instruction | Guide | D-86, version 16 in the plan |
| #59 Apex as an agent action: the invocable wrapper and the permission trap | Pitfall | D-11, D-13, `AccessGeniePlatform` pitfall |
| #39 Prompt templates grounded in Apex | Guide | `Explain_Return_Request`, D-63 |
| #62 Grounding: Data Library or a custom retriever on a search index | Decision | D-60, D-61, D-63 |
| #64 Data 360 for agents: streams, identity resolution, segments into CRM tasks | Guide | D-76 to D-88 |
| New: One messenger gateway for an Agentforce agent — Telegram and Slack through the Agent API | Guide | D-73 to D-85, `messenger-gateway/` |
| New: An agent places an ERP order — simulate, confirm, create, with idempotency | Guide | D-71, D-72 |
| New: Calculated insights that never refresh in a Developer Edition | Pitfall | OQ-6, D-70 |
| #15 LWR vs Aura sites | Decision | D-91, Embedded Messaging pitfall |

## Left open

Optional items in the plan, not needed for the build: the Ingestion API and Data Library built in the UI for
comparison, native Agentforce in Slack, WhatsApp through Salesforce Messaging, the gateway through Bring Your Own
Channel, and the pitfalls write-up of phase 3b for the knowledge base. Org-only setup that is not in source is
listed in [environments.md](environments.md).
