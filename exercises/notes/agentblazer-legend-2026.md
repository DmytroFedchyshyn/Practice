# Path to Agentblazer Legend 2026

A running log of the Trailhead trail *Become an Agentblazer Champion 2026*: what each module teaches, in a
few lines. It is study notes and raw material for a future article, not a walkthrough: hands-on challenge
steps are left out on purpose.

## Progress

| Module | Type | Status |
|---|---|---|
| AI Fluency Fundamentals | Module, 4 units | Done |
| Introduction to Salesforce Headless 360 | Quick Look, 4 units | Done |
| Secure and Trusted Headless Foundation | Module, 3 units | Done |
| Headless 360 Use Cases in Action | Module, 5 units | Done |
| Sales Cloud in Claude | Quick Look | Done |
| New Agentforce Builder | Quick Look | Done |
| Introduction to Agentforce Builder | Module | Done |
| Setup with Agentforce | Quick Look | Done |
| AgentExchange | Quick Look | Done |
| Assemble a Service Agent with Agentforce Builder | Quick Start, hands-on | Done (2026-11-29) |
| Programmatic Instructions in Agentforce | Module, 3 units, optional hands-on | Done (2026-11-29) |
| Use Employee Agents to Get Work Done | Module, 4 units, hands-on | Done (2026-11-29) |

## AI Fluency Fundamentals

Units: Shift Your Perspective on AI, Apply the Human-AI Collaboration Model, Strengthen Your Human
Advantage, Amplify Your Impact with AI. Notes for the first three units were not kept; to fill in.

- Amplify impact carefully: do not launch a large change from a single AI insight. Start with a small,
  measurable pilot (one team, a fixed period, one metric), bring the feedback back to AI, refine, retest.

## Introduction to Salesforce Headless 360

**Headless** decouples Salesforce's backend (data, logic, workflows, permissions, governance) from any
fixed UI. Users and agents reach it from Slack, Teams, ChatGPT or an IDE without opening Lightning, and
security and governance travel with every call. It is an "and", not an "or": Lightning stays.

Key terms:

- **Headless Experience Layer (HXL)**: define an experience once, render it natively on any surface.
- **MCP (Model Context Protocol)**: an open standard, a "universal plug" for agents to call tools.
- **Platform-hosted MCP servers**: Salesforce runs them; no integration code, trust controls enforced.
- **Metadata Catalog**: the org's "table of contents for AI" (objects, fields, permissions, rules).
- **ADLC Skills**: open-source skills that let coding agents develop, test and observe Agentforce agents
  from any IDE.
- **Deterministic vs probabilistic**: a fixed path (a calculator) versus AI reasoning (a weather forecast).
  Good agents combine both.
- **A2A** (agent hands work to agent) and **orchestration** (a conductor coordinating many agents).

The four layers: Data 360 is the system of context, Customer 360 the system of work, Agentforce the
system of agency, Slack the system of engagement.

The problems headless addresses: the **context gap**, the **DIY trap** (brittle custom integration glue),
**infrastructure lag** (a pilot works, production has no governed path), **AI governance**, and the
**developer tension** between "build anywhere" and enterprise control. The answer is a managed service
with the Trust Layer, not a do-it-yourself kit: any coding agent or IDE, any UI framework (Multi-Framework,
React), any surface (HXL), and cross-cloud MCP servers (Tableau, Informatica, Data 360, MuleSoft, Slack,
Commerce).

## Secure and Trusted Headless Foundation

- **The tree metaphor**: the canopy is the visible surface (Slack, chat), the trunk is the Einstein Trust
  Layer, the roots are the unseen controls (identity, permissions, FLS, RBAC, audit, lineage, monitoring,
  network security, DLP).
- **Principle 1, "open access, not open bypass"**: a headless call inherits exactly the governance of a
  UI call. Hosted MCP servers are off by default. They use External Client Apps with the `mcp_api` OAuth
  scope and PKCE. Limit agents with read-only servers, named queries and custom Apex actions.
- **Principle 2, least privilege**: user context versus an integration user; classify data by impact;
  start read-only; add write access only after review. **Progressive authority**: low impact needs
  validated input, moderate needs user confirmation, high needs human approval.
- Salesforce permissions govern what leaves the org, not what a third party does with it afterwards:
  review the vendor's retention, logging and model policies.
- **Monitoring and response**: Event Monitoring, Setup Audit Trail (no agent data operations), Field
  History and Field Audit Trail (no prompts). Salesforce logs stop at its boundary, so correlate across
  systems. Incident phases: triage, contain, investigate, fix and recover, learn (blameless; closed only
  when the improvements are verified).

## Headless 360 Use Cases in Action

- **Sales**: a Slack MCP server gives the conversation context, a Salesforce-hosted MCP server gives
  Agentforce Sales tools (opportunity summary, account health, activity logging, pipeline summary).
  Grounding comes from email and calendar sync and call intelligence.
- **B2C Commerce**: the Agentic B2C Developer Toolkit. Agent Skills hold the knowledge, the MCP server
  acts, the CLI deploys, the VS Code extension is where the developer reviews and approves.
- **Healthcare**: Data 360 is the system of context, Agentforce Health the system of record. MCP tools
  cover setup, care management, home health, provider search and appointments, with HIPAA-aligned rules
  on every surface.
- **Financial services**: journey-level recipes map one request to a sequence of MCP calls (run my day,
  meeting prep, live meeting, follow-up, client 360). Nothing is written back until the advisor confirms.
  MuleSoft and Tableau MCP bring in outside systems.
- **Field Service**: setup by conversation. Orchestration skills read the company website and recommend,
  configuration skills build the core, feature skills create territories, work types, policies and the
  mobile app. Slack renders the plan as live list views.

## Sales Cloud in Claude

Claude Cowork is an agentic workspace that completes multi-step jobs. Sales Cloud in Claude connects it
to Salesforce through the Headless 360 for Sales plugin and MCP server, with the user's own permissions.
The server exposes four stable tools (discover, describe, dispatch, dispatch read-only) instead of
thousands of features. Seller skills: account tiering, pipeline review, call prep, call follow-up and
account plan, where the plan is reviewed before it syncs to Salesforce.

## Agentforce Builder

- The new builder lives in **Agentforce Studio**. It adds more determinism (a graph-based Atlas reasoning
  engine), **Agent Script** (natural language plus programmatic expressions), a built-in assistant, a
  file-based Explorer and a Preview with tracing.
- **Canvas** is a document-style, low-code editor; **Script** is the code view with syntax highlighting
  and validation. They stay in sync.
- **Preview** has two modes: Simulate (no actions run, no data changes) and Live Test (real actions in the
  org).
- **Versions**: edit a draft and Save, then Commit Version (a locked snapshot), then Activate. Only one
  version is live at a time.
- A template or the agent description decides which subagents and actions a new agent starts with.
- Observability: Agentforce Analytics (every session event) and Agentforce Optimization (intents, quality
  scores, knowledge gaps).

## Setup with Agentforce and AgentExchange

- **Setup with Agentforce** helps admins do Setup tasks faster, such as troubleshooting why a user cannot
  open a record. Strategy and decisions stay with the admin.
- **AgentExchange** unifies AgentExchange, AppExchange and the Slack Marketplace: a persistent navigation
  bar, semantic search, recommendations inside Agentforce Builder, and **Private Offers** with unified
  billing through Salesforce.

## Quick Start: Assemble a Service Agent with Agentforce Builder

Built in a time-limited Agentforce Builder Playground for the invented resort company in the sample data.
What the exercise shows:

- An agent is created from a plain-language description, with a dedicated agent user for its access.
- A custom **subagent** groups the actions for one job (here, booking resort activities).
- **Actions** come from flows (custom actions) or from the Asset Library (existing actions). Inputs can
  be required; outputs can be shown in the conversation.
- **Reasoning instructions** reference actions directly (`{!@actions.Name}`), so the agent knows the
  order: identify the customer first, then look up details, sessions and bookings.
- Edits in Canvas and Script stay in sync; the version is committed and activated.
- Going live on a website takes three more pieces: the Embedded Service deployment, an Omni-Channel flow
  that routes conversations to the agent, and the Embedded Messaging component on the Experience Cloud
  site.

Lessons from doing it with a browser agent: the Canvas editor accepts pasted text and turns
`{!@actions.Name}` into resource chips; the `@` key opens the resource picker; the Script view is a code
editor with auto-closing brackets, so typing references there works as long as nothing is selected.

## Programmatic Instructions in Agentforce

The module's theme is **determinism**: business rules and data decide the agent's path, the LLM handles
conversation and reasoning inside that path. It extends the service agent from the quick start so that
it rewards loyal customers with resort credit.

- **Give the agent the data**: return one more field from the flow behind an action (save it as a new
  flow version), grant the agent user field-level read access (custom fields are not visible by
  default), and store the value in an agent **variable**. Variables are global to the agent, not to a
  subagent. An action's output is captured in Script with
  `set @variables.LifetimeValue = @outputs.contact.data.Lifetime_Value__c`.
- **Conditional instructions**: `if` blocks inside `instructions: ->` are resolved before the LLM is
  called, so the model only receives the text of the branch that applies (Platinum, Gold or nothing).
  Other agents send the whole prompt every turn and rely on prompt engineering.
- **Action filters**: `available when @variables.isCreditIssued == False and @variables.LifetimeValue >= 25000`
  hides the action from the LLM until the conditions hold. No prompt can talk the model into an action
  it cannot see. A follow-up `set @variables.isCreditIssued = True` closes the action after one use.
- **Defaults and scope**: set default values explicitly so conditions are predictable and readable.
  Variables reset every session, so a production rule ("one credit per stay") belongs in data, for
  example a flow that checks existing credit records.
- **Debugging**: Preview shows the trace of subagents and actions and a Variables tab with each value
  before and after a step.
- The agent user also needs object and field permissions for any record the agent creates (here Read
  and Create on the credit object, Edit on its amount and contact fields).

Tried in the playground: the Platinum test customer received one credit; asking for a second one did
not call the action again.

## Use Employee Agents to Get Work Done

Employee agents work inside the Salesforce UI, in the Agentforce panel, next to the record the user has
open. The org ships several agents with different scopes, and the user picks one in the panel:

- a **guest agent** for reservations: look up a reservation, check room availability, move a guest to
  another room, draft a confirmation email (the user still decides whether to send it);
- a **customer service agent** for cases: create a case from a plain-language description, reassign
  it to a team queue, change its status;
- a **general agent** for experience bookings: list a guest's bookings, cancel one, find the next
  session with enough capacity and book it.

Takeaways: the agent acts on the record in context ("cancel the booking tied to this session"), every
change lands in normal Salesforce records that the user can open and check, and the panel shows a
record card after each action. If a record page does not refresh after an agent update, reopen the
record.
