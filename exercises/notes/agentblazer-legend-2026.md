# Path to Agentblazer Legend 2026

A running log of the Trailhead trails *Become an Agentblazer Champion 2026* and *Become an Agentblazer
Innovator 2026*: what each module teaches, in a few lines. It is study notes and raw material for a future article, not a walkthrough: hands-on challenge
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
| *Innovator trail* | | |
| Agent Behavior Basics | Module, 2 units | Done |
| Agent Behavior Evaluation | Module, 2 units | Done |
| Threat Modeling for AI Agents | Module, 2 units | Done |
| Agentforce Deployment | Quick Look, 5 units | Done |
| Casey, Your Help Agent | Module, 2 units, hands-on | Done (2026-12-04) |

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

# Agentblazer Innovator 2026

## Agent Behavior Basics

Automation went from **scripted** flows (phone trees that dead-end when the user leaves the script) to
**assistive** copilots (the human still drives) to **autonomous, goal-driven** agents that pick their own
tools and steps. The designer no longer scripts outputs but shapes the conditions they come from: role,
goals and guardrails, instructions, data and user input.

- **The four-way contract**: user intent (what outcome the user wants), the spec (system prompt, persona,
  policy), the data (grounding, so the agent does not invent) and the model (enough reasoning to solve the
  problem without escalating too early). When one drifts, the experience breaks.
- **Principles**: design from intent, not from phrasing; make decisions explainable and always offer the
  next best option; reason over real-time data ("where is my order?" depends on the order status). Data
  must be AI-ready: unified, consistent, deduplicated, governed and reviewed by humans.
- **System failure** (code or UI breaks) versus **intent failure** (the agent follows its instructions and
  still does not solve the problem; asking to cancel and getting the cancellation policy).
- **Three pillars of trusted behavior**: *Clarity* (cite the source, say what the agent cannot do, narrate
  the steps; this lowers user anxiety), *Context awareness* (remember earlier turns, adapt to role and
  channel, answer at the right depth), *Respect* (escalate on strongly negative sentiment or when the task
  needs human permissions, use only authorized data, say "I don't know").

## Agent Behavior Evaluation

A technically correct answer can still be a failed experience ("I have no access to inventory, see the
dashboard"). Agent quality heuristics measure perceived success, not only whether the code ran.

| Tier | Meaning | Heuristics |
|---|---|---|
| P0 System Failure | Crash, timeout, dangerous hallucination | Factual and Reliable |
| P1 User Intent Not Met | Works, but misses the goal | Effective, Responsive, Memory and UI Context, Trusted, Teachable, Decisive |
| P2 Limited Value | Accurate, but wordy or leaves work to the user | Conversational, Consistent, Approachable, Helpful |

Technical QA usually catches P0; P1 and P2 are where users give up. Triage of a conversation log: start
from the user's goal, quote turns as evidence, mark each heuristic Pass, Fail or N/A, and score the whole
conversation by the **most severe** failure, never by an average. Then record the root failure, the
cascading failures, the value lost and the corrective actions. Politeness is not a pass, and an early
success does not excuse a later failure.

## Threat Modeling for AI Agents

Classic AI risks change what a model says; agent risks change what happens, because output drives actions.
Ten risks adapted from OWASP's agentic AI guidance, among them memory poisoning, tool misuse (abusing
allowed tools), privilege compromise (broader access than intended), cascading hallucinations,
repudiation (logs broken or flooded) and overwhelming the human in the loop with approvals. Threat actors
differ by motive: hacktivists (exposure), cybercriminals (money, data), nation states (long-term, quiet).

STRIDE finds technical threats, but missing approvals, silent failures and unclear hand-offs only show up
in the business workflow. The workflow method: map the process, mark where the agent touches **people**,
**data** and **systems** (apps, APIs, databases), ask what could go wrong at each touchpoint, then decide
to *fix*, *monitor* or *accept* each risk. The example: an agent reports "all steps completed" while the
compliance report never reached the regulator, so every consequential action needs delivery confirmation
and an alert on failure.

## Agentforce Deployment

The agent development lifecycle is plan, build, test, **deploy** (connect the agent to the channels where
users meet it) and observe. A deployment strategy has a rollout plan (start with a pilot group) plus change
management and governance.

- A **connection** ties one agent to one channel: channel-specific response formats, Omni-Channel flows and
  channel instructions. One agent can have many connections. Service agents connect to telephony, Enhanced
  Chat, Messaging and email; employee agents to Lightning, mobile, Slack and web chat.
- **Messaging**: a service channel on Messaging Session, a routing configuration and a queue; an
  **inbound** flow routes new conversations to the agent, an **outbound** flow escalates to the queue. The
  Escalation subagent triggers it when the customer asks for a person, sentiment turns negative or the
  request is out of scope; escalation is tried once per session. The agent must be committed and active
  before it appears as a routing target.
- **Website**: an Enhanced Web Chat channel, a pre-chat form whose fields map to inbound flow variables,
  the Embedded Messaging component on an Experience Cloud site, and the site domain in the **CORS
  allowlist** (without it the chat window silently fails to load).
- **Voice**: a telephony connection, a voice persona (speed, similarity, stability, pronunciation
  dictionary, key terms), voice flows, and a PSTN channel whose number must be *Live*; one number serves one
  channel.
- **Production**: a dedicated agent user (an integration user whose permissions limit the agent), retrieve
  and deploy the metadata with the Salesforce CLI together with its Apex, flows, prompt templates and
  permission sets, then activate the agent, assign the permission sets, check flow versions and publish
  the web deployment in the target org.

## Casey, Your Help Agent

Help Agent is a guided setup in Salesforce Go that stands up a customer-facing agent in a few steps. It
enables Data 360 and Agentforce, assigns licenses, creates a dedicated agent user, an Agentforce Data
Library, Omni-Channel routing for hand-off and Enhanced Chat.

- **Grounding**: one source per Help Agent: Salesforce Knowledge, uploaded files (PDF, HTML, TXT),
  website content (synced daily) or connected apps. Only public-facing content, since the agent quotes it
  to customers. Wait until the source shows *Ready* before moving on.
- **Channels**: web chat (a script snippet locked to the domain you enter), a starter help portal, WhatsApp,
  SMS and voice, in any combination. Adding a channel republishes the active agent version.
- The agent cites its sources by default and, asked something outside its grounding, says it does not know
  instead of inventing.
- It is a regular Agentforce agent: it opens in Agentforce Builder for custom actions, flows, Apex and an
  escalation path to service reps.

Tried in a playground: grounded on the sample resort FAQ, deployed to a help portal and to the existing
Experience Cloud site; check-out and pet questions came back with a cited source, an off-topic question was
declined.
