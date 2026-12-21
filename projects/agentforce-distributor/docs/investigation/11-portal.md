# Research: the partner portal and the agent on it (phase 4)

Read 2026-12-20, before anything is built. Answers OQ-1 (whose identity the agent runs with on the site) and sets
out the choices the owner makes before Digital Experiences is turned on.

## What the org has

- Digital Experiences is **not on**: `Network` is not a queryable object yet. Turning it on is irreversible.
- User licences, none used: Partner Community 5, Partner Community Login 5, Customer Community 5, Customer Community
  Plus 5 (and the Login variants), Gold Partner 6, Silver Partner 4.
- Permission set licences: Enhanced Chat User 11 (1 used), Partner Messaging User 5, Messaging User 6, Agentforce
  Service Agent User 200 (3 used).
- No Messaging channel and no Embedded Service deployment yet.

## OQ-1: whose identity the agent runs with

Two help pages seemed to disagree. They do not: they talk about two kinds of user verification.

| | Token-based | Credential-based |
|---|---|---|
| Where | External websites, in-app chat; on a Salesforce site only some Aura templates (Build Your Own Aura, Help Center, Customer Service) | Enhanced Web Chat on a Salesforce site (Experience Cloud), any template with the Embedded Messaging component |
| Tells an AI agent the user is verified | No | Yes |
| Agent runs as | the agent user | **the logged-in site user** |

So a Service agent on an Experience Cloud site, deployed through Enhanced Chat v1 or v2 **with credential-based user
verification**, runs as the partner who is logged in: the partner's profile, permission sets, field-level security
and sharing decide what every action can read and write. Without it, the agent runs as its agent user and the
partner's identity is only a context variable (`MessagingSession.ContactId`), which does not limit data access; the
project's actions would then have to scope every query to a verified id themselves, as they scope to the session's
account today.

Setup, from the help page:

1. Setup → Messaging Settings → the Enhanced Chat channel → Edit → **Add User Verification** (the token lifetime box
   is ignored: credential-based tokens renew every 15 minutes).
2. Experience Builder → the **Embedded Messaging** component → **Add credential-based user verification** → Publish.

The help page warns: before turning it on, give the site users the permissions and data access the agent's actions
need, since the actions run as them.

## What running as the partner means for this build

Every action the agent calls today runs as the agent user with `Distributor_Agent_Access`, a permission set on the
Einstein Agent licence. On the site the same actions run as a partner user, so:

- **A permission set for partner users** (on the Partner Community licence): the action Apex classes and flows, the
  objects and fields they read and write, `Account.Partner_Code__c`. `Distributor_Agent_Access` cannot be assigned
  to them (licence).
- **Sharing.** The selectors already run in user mode (D-13), which is what makes this phase a real test: a partner
  must see only their own account's orders, order lines, return requests and contacts. Partner users sit under their
  account's partner role; what they see of `Order` and `Return_Request__c` (Private, D-7) comes from sharing rules or
  sharing sets, to be designed and then proven with a second partner.
- **The account in the session.** In the messengers the gateway passes `partner_account_id` and
  `partner_contact_id`. On the site the logged-in user is the source: the user's `ContactId` and `AccountId`. How
  the agent's variables get filled there is to be worked out with the Agent Script (the messenger session owns the
  script today).
- **Data Cloud actions** (`check_erp_stock`, `compare_stock_sources`, `list_low_stock`, `get_partner_summary`) read
  DMOs and insights as the running user. Data Cloud access for portal users is a separate, restricted area ("Control
  External User Access"); whether a partner user can run these reads in this org is **unknown and must be tested**.
- **ERP callouts** (`get_credit_position`, `create_erp_order`) go through the Named Credential; the partner user's
  permission set needs principal access to the External Credential. Also to be tested.
- **Prompt template** `Answer_From_Documents` and its retriever run as the user too.

If some of these cannot work for a partner user, the fallback is a Service agent without credential-based
verification (runs as the agent user, scoped by the session's ids as in the messengers), which proves less about
sharing.

## The first partner user (OQ-7)

2026-12-20, after Digital Experiences was turned on (D-90):

- **A partner account needs an owner with a role.** The admin owns the accounts and had none; it got CEO. Then
  `IsPartner = true` on Borealis Hardware, and the user's partner role was made with the first user.
- **Standard external profiles are refused:** "To create or update users for this profile, go to Setup > Digital
  Experiences > Settings and select Allow using standard external profiles…". Salesforce recommends a custom profile
  instead, so `Distributor Partner User` was cloned from Partner Community User. A profile deployed from source is
  skipped here (`.forceignore` keeps profiles out), so the clone is made in Setup.
- **What the Partner Community licence allows**, found by validating `Distributor_Partner_Access` (a copy of
  `Distributor_Agent_Access` on that licence): the action classes, the flow, read on Account, Contact, Order,
  Pricebook2, Product2, Stock_Level__c, Warehouse__c, create on Return_Request__c, `EditTask`, the `default` Data Cloud
  data space and principal access to the ERP External Credential. It refused only one permission:
  **`AccessGeniePlatform`** ("The user license doesn't allow the permission"), which Data Cloud SQL from Apex needs.
- **The Data Cloud permission set licence** (`GenieDataPlatformStarterPsl`) could be assigned to the partner user, and
  a permission set on it, `Distributor_Partner_Data_Cloud`, holds `AccessGeniePlatform`. So, on paper, a partner user
  can have everything the actions need.
- **Still to prove at run time:** that the Data Cloud reads, the ERP callout and the prompt template really work as
  that user, and that Data Cloud does not refuse external users in another way. That needs a session of the partner
  user, which needs the site (or an OAuth app the user may use).


1. **Licence for partner users.** Partner Community (roles under the partner account, sharing rules, 5 seats) or
   Customer Community Plus (also roles, 5 seats). Partner Community fits the scenario.
2. **Site template.** Build Your Own (LWR), the current template and the one Enhanced Chat v2 is built for, or an Aura
   template (Partner Central, Customer Service, Build Your Own Aura). Credential-based verification does not depend on
   the template; Partner Central's lead and deal features are not needed here.
3. **Agent identity.** Credential-based verification (the agent runs as the partner; the goal of this phase) or the
   agent user with the session's ids (as in the messengers).
4. **Turning on Digital Experiences.** Irreversible, done by the owner in Setup (Digital Experiences → Settings →
   Enable Digital Experiences, with a domain name).

## The agent on the portal (OQ-7 at run time)

2026-12-20, version 18 (D-94), a chat on the portal signed in as Olena (Login As), each answer checked against her
Apex logs (a trace flag on her user):

| Question | Action | Result as Olena |
|---|---|---|
| start of the chat | Get Site Partner, Get Partner Profile | her account and contact; greeted as "Олено" |
| our most recent order | Get Partner Orders | Order 00000151 of Borealis, read in user mode |
| DST-1002 in the ERP | Check Product Stock | stock per warehouse, but from CRM `Stock_Level__c`, not Data Cloud |
| our credit | Get Credit Position | callout to `Distributor_ERP`, limit and balance |
| warranty on hand tools | Answer From Documents | "the documents do not answer" |
| our orders and returns in figures | Get Partner Summary | refused: `Partner_Order_Summary__cio` "does not exist" |

- Before D-94 the session had no account, and the agent first echoed the question, then said warranty details are not
  available, then escalated to Partner Support (the escalation itself worked).
- The documents action needs Prompt Template User and the Einstein Prompt Templates licence; both were given. Read
  access to the `Distributor Documents` account (a manual share, removed again) changed nothing.
- **The cause (OQ-8):** for Olena, Data Cloud answered `table "Partner_Order_Summary__cio" does not exist`. Data 360
  denies authenticated and unidentified external users every object unless the object is classified for external
  use (tag `ExternalData.Visibility.Portal` or `Public`) and an Allow policy with the authorization level
  Authenticated External User grants it; row-level policies should then limit rows to the user's own data. The help
  also says not to give external users a data space through a permission set, as `Distributor_Partner_Access` does
  now. The retriever is denied the same way (it joins `ssot__Account__dlm`), so the prompt gets no chunks. The org
  has only the internal policy "All Data Access Ruleset"; Policy Builder offers the Authenticated External User level.
  Source: [Controlling External User Access in Data 360](https://help.salesforce.com/s/articleView?id=data.c360_a_control_external_user_access.htm&type=5).
- The session's messaging end user is "Olena Hrytsenko": credential-based verification identifies her.

## Opening Data Cloud to partners (D-95)

2026-12-21, in Data Cloud → Data Governance:

1. **Tag Manager**: the standard tag `ExternalData.Visibility.Portal` (classification Data Categorization.Access
   Level.Portal) on each object, under Data Model Objects or Calculated Insight Objects → the object → Attach Tags →
   the tag, with "Add these tags to <object>" ticked (only the object, not its fields).
2. **Policies → New → Data Access**: name `Partner Portal Objects`, authorization level Authenticated External User,
   rule Resource Object, Action Allow access. Policy Builder adds the conditions itself: only objects classified Public
   or Portal, only users of that level. Users: All users. Save and Activate.
3. **Wait.** The first test, right after saving, still said `ERP_Stock_Level__dlm` "does not exist"; three minutes
   later Compare Stock Sources fetched 2 rows as Olena.

| Object | Read by | As Olena after D-95 |
|---|---|---|
| `ERP_Stock_Level__dlm` | Compare Stock Sources | works (log: "Fetched 2 rows") |
| `ERP_Stock_By_Product__cio` | List Low Stock | works |
| `Partner_Order_Summary__cio`, `Partner_Return_Summary__cio` | Get Partner Summary | works: 13 orders, 15 per 100 |
| `Distributor_Files_chunk__dlm`, `_index__dlm`, `ssot__ContentDocumentVersion__dlm`, `ssot__Account__dlm` | the documents retriever | still "the documents do not answer" (OQ-8) |

- No record-level policy yet. With object-level access a partner's code could read every account's rows of these
  objects; the actions prevent it by filtering on the account from Get Site Partner. A record-level policy would need
  a join (`$User.ContactId` is offered, `AccountId` is not), and RLS has a known caveat in the help: "any RLS permit
  policy disables the Day 0 Allow All policy" in an upcoming change.
- Sources: [Create an Object or Field-Level Access Policy](https://help.salesforce.com/s/articleView?id=data.c360_a_create_ols_fls_policy.htm&type=5),
  [Create a Record-Level Policy](https://help.salesforce.com/s/articleView?id=data.c360_a_create_rls_policy.htm&type=5),
  [Troubleshoot External User Access Errors](https://help.salesforce.com/s/articleView?id=data.c360_a_troubleshoot_external_user_access.htm&type=5).

## The documents retriever (OQ-8)

2026-12-21. With the eight objects tagged and the policy active (D-95), the documents action still answered "the
distributor's documents do not answer it" for Olena. To see why, a temporary probe (an Apex class with an
`@AuraEnabled` method, a Lightning web component showing its result on the portal's home page, and a permission set
for the class) ran the retriever's own SQL as Olena, one table at a time and then whole:

| Query | As Olena |
|---|---|
| `COUNT(*)` on the chunk, index, Account and Content Document Version DMOs | rows returned |
| `hybrid_search` on the index | 5 rows |
| the retriever's full query with its joins and the `Distributor Documents` filter | 5 rows |

So the data reached her and the answer was lost later, in the retrieval or the template. Her prompt-template
permissions matched the agent user's. A manual read share of the `Distributor Documents` account made the action
answer ("5 years … spec-sheet-hand-tools, page 1"): the retriever keeps only chunks whose CRM source record the user
can see. An earlier test of the same share had failed only because Data Cloud was still closed then. The share was
replaced by a sharing rule (D-96), and the probe was deleted from the site and the org.

## Isolation with a second partner

2026-12-21. A second partner user, Iryna Savchuk of Kestrel Supply Co, with the same profile, permission sets and
licences as Olena (Kestrel became a partner account).

**CRM record access** (`UserRecordAccess`, HasReadAccess):

| | Borealis account / orders / returns / contacts | Kestrel | Marlow and Finch |
|---|---|---|---|
| Olena (Borealis) | 1/1, 14/14, **0/2**, 2/2 | 0/1, 0/8, 0/3, 0/2 | 0/1, 0/11, 0/1, 0/2 |
| Iryna (Kestrel) | 0/1, 0/14, 0/2, 0/2 | 1/1, 8/8, **0/3**, 2/2 | 0/1, 0/11, 0/1, 0/2 |

**The agent as Iryna on the portal:**

- "Status of order 00000151" (a Borealis order): "no order 00000151 was found for your account", the same answer as a
  missing order (AGT-06).
- Her figures and Borealis's: her own (7 orders, about 43 per 100) and "I can only provide figures for your account,
  not another company's". The figures come from Data Cloud, which has no record-level policy yet; the action filters
  by the account from Get Site Partner.
- "Show me our return requests": none, although Kestrel has three. Partners cannot read their own return requests:
  `Return_Request__c` is Private (D-7) and owned by internal users, and nothing shares it with partner roles.
- **Fixed by D-97** (master-detail to Account, Controlled by Parent): Olena reads 2/2 Borealis requests, Iryna 3/3
  Kestrel, neither the others', the agent user all six; the agent then listed Iryna's RR-00016, RR-00015 and
  RR-00012.

## Sources

- Salesforce Help: Agent Execution Context and Data Access by Type (`ai.agent_execution_data.htm`); Configure Service
  Agent Access (`ai.agent_user.htm`); Persist Secure Messaging History Across Multiple Devices with User Verification
  (`service.user_verification.htm`); Set Up Credential-Based User Verification
  (`service.miaw_credential_user_verification_setup.htm`). Read in the browser, 2026-12-20.
- Trailblazer Community threads on the Data Cloud security notification for portal and guest users (external user
  access to Data Cloud entities).
