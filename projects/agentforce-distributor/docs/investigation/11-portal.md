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

## Choices for the owner

1. **Licence for partner users.** Partner Community (roles under the partner account, sharing rules, 5 seats) or
   Customer Community Plus (also roles, 5 seats). Partner Community fits the scenario.
2. **Site template.** Build Your Own (LWR), the current template and the one Enhanced Chat v2 is built for, or an Aura
   template (Partner Central, Customer Service, Build Your Own Aura). Credential-based verification does not depend on
   the template; Partner Central's lead and deal features are not needed here.
3. **Agent identity.** Credential-based verification (the agent runs as the partner; the goal of this phase) or the
   agent user with the session's ids (as in the messengers).
4. **Turning on Digital Experiences.** Irreversible, done by the owner in Setup (Digital Experiences → Settings →
   Enable Digital Experiences, with a domain name).

## Sources

- Salesforce Help: Agent Execution Context and Data Access by Type (`ai.agent_execution_data.htm`); Configure Service
  Agent Access (`ai.agent_user.htm`); Persist Secure Messaging History Across Multiple Devices with User Verification
  (`service.user_verification.htm`); Set Up Credential-Based User Verification
  (`service.miaw_credential_user_verification_setup.htm`). Read in the browser, 2026-12-20.
- Trailblazer Community threads on the Data Cloud security notification for portal and guest users (external user
  access to Data Cloud entities).
