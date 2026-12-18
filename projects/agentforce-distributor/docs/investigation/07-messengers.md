# The agent in messengers

Research for the next phase, 2026-12-18. Goal: try how the Partner Service Agent (a Service agent for external
partners) works in Slack, Microsoft Teams, Telegram and WhatsApp, and what each integration really takes.

## What the org has (read-only checks)

- No messaging channel yet (`MessagingChannel` metadata: none).
- Permission set licences: Messaging User 0/6, Partner Messaging User 0/5, Enhanced Chat User 1/11, Slack Service
  User 0/1, Agentforce Service Agent User 3/200. User licences: Einstein Agent 3/201, External Einstein Agent 0/201.
- Objects for Messaging exist (`MessagingSession`, `MessagingEndUser`, `ConversationChannelDefinition` for Bring Your
  Own Channel), and `MessagingChannel.MessageType` lists Slack, WhatsApp, Facebook, Line, AppleBusinessChat,
  GoogleChat, MsCopilot, Custom and more. A picklist value is not proof that the org is provisioned for the channel.

## Ways in, per messenger

| Messenger | Salesforce's own way | What it needs | Fit for a partner-facing Service agent | Risk in this org |
|---|---|---|---|---|
| Slack | Agentforce in Slack: connect the org to a Slack workspace (Setup → Agents → Connections), install the agent in Slack admin | A Slack workspace (free), the Slack connector, an admin in both. Slack help: agents for Slack are built as **Employee** agents | Low: Slack is for employees; partners are not in the distributor's workspace. A small Employee agent reusing the same actions fits ("sales rep asks about a partner's credit") | Low to medium: Trailhead uses a Developer Edition, with its own special org |
| Microsoft Teams | Salesforce for Teams / Agentforce IT Service in Teams, through Salesforce GO and Entra ID | A Microsoft 365 tenant with Teams and Entra admin rights, approval in the Teams admin center | Low: Teams is for employees as well | High: needs a Microsoft 365 tenant; free developer tenants are hard to get now |
| Telegram | None | A bot (BotFather, the owner), a webhook service (AWS, like the mock ERP), the **Agent API** (External Client App with client credentials and a run-as user) | High: partners write from their phones; but the partner must be identified, a Telegram chat id says nothing about which account it belongs to | Medium: the Agent API is documented for Service agents (not for type "Agentforce (Default)"); all pieces are ours |
| WhatsApp | Enhanced Messaging channel, routed by Omni-Channel to the agent | Digital Engagement provisioning, a Meta Business account and a verified phone number | High in real life | High: community answers say Developer Editions often lack the Enhanced Messaging backend even when Setup lets you build it |
| Any (enterprise way) | Bring Your Own Channel + Interaction Service API: a partner middleware brings a messenger in as a Messaging channel, Salesforce routes to the agent or a person | Messaging provisioning, a middleware | High, and it keeps history in `MessagingSession` and hand-over to people | Medium to high: heavier, provisioning unknown |

## What decides the order

- **Telegram through the Agent API** is the one we can build end to end ourselves, and it teaches the pattern behind
  every "agent in channel X" product: a webhook, a session per chat, context variables, and identifying the user.
- **Slack** is the native path Salesforce sells most; it is worth seeing, with an Employee agent.
- **WhatsApp and Teams** depend on things outside our control (provisioning, a Microsoft 365 tenant, Meta
  verification): check feasibility before building.

## Open points to check in the build

- Can an Agent API session set `partner_account_id`, and how is a Telegram user tied to a partner account safely
  (a one-time code shown in Salesforce, or a linking table)? Never trust a name or number typed in the chat (AGT-09).
- Agent API limits in a Developer Edition, and the 150 LLM requests an hour.
- Slack: whether a Service agent can be installed at all, or only an Employee agent.
- Telegram has no data processing agreement: send no personal data beyond what the partner typed (knowledge base:
  `general/apps-script-calendar-to-telegram.md`).

## Sources

- Slack: [Set up and manage Agentforce in Slack](https://slack.com/help/articles/36218109305875),
  [Deploy Agentforce agents in Slack](https://developer.salesforce.com/blogs/2025/04/deploy-agentforce-agents-in-slack),
  [Trailhead: connect your Agentforce org with Slack](https://trailhead.salesforce.com/content/learn/modules/quick-start-connect-your-agentforce-org-with-slack/prepare-your-agentforce-and-slack-orgs)
- Teams: [Trailhead: integrate Agentforce IT Service with Microsoft Teams](https://trailhead.salesforce.com/content/learn/modules/microsoft-teams-integration-for-agentforce-it-service/integrate-agentforce-it-service-with-microsoft-teams)
- Agent API: [Get Started with the Agent API](https://developer.salesforce.com/docs/ai/agentforce/guide/agent-api-get-started.html),
  [Agent API examples](https://developer.salesforce.com/docs/ai/agentforce/guide/agent-api-examples.html)
- Bring Your Own Channel: [Interaction Service API](https://developer.salesforce.com/docs/service/interaction-service-api/overview),
  [Support Agentforce Service Agents](https://developer.salesforce.com/docs/service/messaging-byoc-ccaas/guide/create-agentforce-service-agent.html)
- WhatsApp: [Trailblazer Community thread](https://trailhead.salesforce.com/trailblazer-community/feed/0D5KX00000jAN180AG),
  [Salesforce Enhanced Messaging overview (third party)](https://www.eesel.ai/blog/salesforce-enhanced-messaging)
