# The messenger gateway inside Salesforce Messaging (Bring Your Own Channel)

Research for the next step after D-75, 2026-12-18. Question: can our own messenger gateway (Telegram today) become a
Salesforce Messaging channel through **Bring Your Own Channel** and the **Interaction Service API**, so that the same
Partner Service Agent answers in it, hands over to a person in the Service Console, and keeps the history in
`MessagingSession`? Read-only work: docs, describes and queries; nothing in the org or in AWS was changed.

## Verdict

**Likely yes, not proven.** Everything that can be checked without changing the org points to Bring Your Own Channel
for Messaging being provisioned in this Developer Edition: the *Partner Messaging User* licence (0/5), the *SCRT2
Integration User* (`sfdc_scrt2`) and *Contact Center Bring Your Own Channel User* permission sets, and the metadata
types and objects the setup writes (`ConversationChannelDefinition`, `ConversationVendorInfo`, `MessagingChannel`,
`CustomMsgChannel`). The help lists Developer Edition among the supported editions. What only a first build can show:
whether Messaging Settings offers our own channel definition and activates the channel (the backend the community
reports missing in some Developer Editions for WhatsApp), and whether the Interaction Service accepts our token.

It is not "Salesforce Messaging for free": in production the reps need the Digital Engagement or Agentforce Contact
Center Digital add-on **with Partner Messaging**; the Developer Edition simply has it provisioned.

## What the org has (read-only checks, 2026-12-18)

| Check | Result |
|---|---|
| Organization type | Developer Edition |
| Permission set licences | Partner Messaging User 0/5, Messaging User 0/6, Enhanced Chat User 1/11, Service User 1/2, Agentforce Service Agent User 3/200 |
| Permission sets | `sfdc_scrt2` (SCRT2 Integration User) present; `ContactCenterBringYourOwnChannelUser` present, on the Partner Messaging User licence |
| Metadata types offered | `ConversationChannelDefinition`, `ConversationVendorInfo`, `MessagingChannel`, `EmbeddedServiceConfig`, `ServiceChannel`, `ServicePresenceStatus`, `QueueRoutingConfig`, `PlatformEventChannel`, `PlatformEventChannelMember`, `EventRelayConfig` |
| Metadata in the org | none of `MessagingChannel`, `ConversationChannelDefinition`, `ConversationVendorInfo`, `EventRelayConfig`, `PlatformEventChannel`, `ServicePresenceStatus`, `QueueRoutingConfig`; no custom platform event yet |
| Objects | `MessagingEndUser` (`ContactId`, `AccountId` updatable; `MessagingPlatformKey`, `MessagingExternalUserKey`), `MessagingSession` (`EndUserContactId`, `EndUserAccountId`, `ConversationId`), `CustomMsgChannel` (BYOC event settings per channel); no `MessagingEndUser` records |
| Omni-Channel | service channels `sfdc_livemessage` and `sfdc_phone` exist; no presence status, no routing configuration; one user has Service Cloud User |
| Platform event limits | 50,000 published an hour, **10,000 delivered a day** (`DailyDeliveredPlatformEvents`) |

## 1. What Bring Your Own Channel is

Two products with one API:

| | Bring Your Own Channel for Messaging (now **Partner Messaging**) | Bring Your Own Channel for CCaaS (now **Partner Contact Center Messaging**) |
|---|---|---|
| For | a messaging service brought into Service Cloud Messaging | a third-party contact centre whose messaging and voice run in Salesforce |
| Routing | Salesforce only (`RoutingOwner = Salesforce`): Omni-Channel flow or queue | Salesforce or the partner (Route, AgentWork and RoutingResult APIs) |
| Consent | Salesforce only | Salesforce or partner |
| Third-party bots | not supported (Agentforce and Einstein Bots are) | supported (conversation history for bots) |
| Fit here | **this one**: we have no contact centre, Salesforce routes | no |

A third name, **Bring Your Own Bot**, is for running a partner's bot; not needed, the bot is our Agentforce agent.

Requirements (Partner Messaging developer guide, *Get Started*): Digital Engagement with the Partner Messaging add-on,
the `sfdc_scrt2` permission set, an External Client App for OAuth. Two ways in: a partner's managed package from
AppExchange, or **our own integration** (`connectedAppType = Customer`, no `ConversationVendorInfo`), which is ours.

Sources: [Get Started with BYOC for Messaging](https://developer.salesforce.com/docs/service/messaging-partner/guide/introduction.html),
[Create Your Own Messaging Provider Integration](https://developer.salesforce.com/docs/service/messaging-partner/guide/create-your-own-integration.html),
[Supported editions](https://help.salesforce.com/s/articleView?id=service.messaging_editions.htm&type=5),
[Compare capabilities](https://help.salesforce.com/s/articleView?id=service.byoc_compare_capabilities.htm&type=5).

### Setup pieces of our own integration

1. External Client App, local: OAuth scopes `interaction_api` (and `refresh_token`, `offline_access`), **JWT bearer
   flow** with an uploaded certificate, permitted users "admin approved users are pre-authorized", a profile or
   permission set allowed.
2. A custom **high-volume platform event** with two fields, `EventType` (Text) and `Payload` (Long Text Area); the
   `sfdc_scrt2` permission set gets Read and Create on it. Salesforce publishes every outbound entry to it.
3. A `ConversationChannelDefinition` record (Tooling or Metadata API) naming the event and its fields,
   `connectedAppType = Customer`, capabilities (custom parameters, typing indicator, progress indicator, implicit
   consent, which is required).
4. Messaging Settings → New Channel → our definition's tile; Omni-Channel routing: Omni-Channel flow plus fallback
   queue; link the External Client App ("Manage Conversation Channel Definition"); Activate.
5. Reps: Partner Messaging licence, a **clone** of *Contact Center Bring Your Own Channel User* (the standard set causes
   transfer problems), presence statuses, a Messaging Session page with the Enhanced Conversation component.

Sources: [Create the Interaction Service OAuth App](https://developer.salesforce.com/docs/service/messaging-partner/guide/create-connected-app.html),
[Create and Configure the Custom Platform Event](https://developer.salesforce.com/docs/service/messaging-partner/guide/create-platform-event.html),
[Create the Conversation Channel Definition Record](https://developer.salesforce.com/docs/service/messaging-partner/guide/create-conversationchanneldefinition-record.html),
[Create a BYOC for Messaging Channel](https://help.salesforce.com/s/articleView?id=service.partner_messaging_install.htm&type=5),
[Prepare your reps](https://help.salesforce.com/s/articleView?id=service.partner_messaging_prepare_users.htm&type=5),
[Prepare your org](https://help.salesforce.com/s/articleView?id=service.partner_messaging_prepare_org.htm&type=5).

## 2. How the Interaction Service API works

### Authentication

- **OAuth 2.0 JWT bearer** against `/services/oauth2/token`: `iss` = consumer key, `sub` = a Salesforce username, `aud`
  = login URL, signed RS256 with the private key whose certificate is on the External Client App. The access token has
  the form `{orgId}!{token}`.
- The middleware's identity is therefore **a named user** (`sub`), pre-authorized through the app's policies. The docs
  use the System Administrator profile in their example; whether a minimum-access API-only user with a permission set
  works is not stated. Client credentials (what the gateway uses now) is not documented for this API.
- Every call sends headers `Authorization: Bearer …`, `OrgId` (15 characters), `RequestId` (a UUID) and
  `AuthorizationContext` = the developer name of the `ConversationChannelDefinition`.
- Base URL: the org's SCRT2 host, `https://<my-domain>.my.salesforce-scrt.com/api/v1/…` (demo connector README;
  the OpenAPI file only says `/api/`). Rate limit 2,000 requests a second.

Sources: [Generate an Access Token](https://developer.salesforce.com/docs/service/interaction-service-api/guide/authorization.html),
[Rate limits](https://developer.salesforce.com/docs/service/interaction-service-api/guide/rate-limits.html),
[byo-demo-connector](https://github.com/salesforce-misc/byo-demo-connector) (README, `src/server/util.mjs`),
[interaction-service-apis](https://github.com/salesforce-misc/interaction-service-apis) (`inbound-interaction-api.yaml`).

### Inbound: the user's message into Salesforce

`POST /api/v1/interactions`, `multipart/form-data` with a `json` part (and an `attachments` part for a file):

```json
{
  "to": "<MessagingChannel.ChannelAddressIdentifier>",
  "from": "<end user client identifier, up to 240 characters>",
  "routingAttributes": { "<channel variable name>": "<value>" },
  "interactions": [{
    "timestamp": 1734500000000,
    "interactionType": "EntryInteraction",
    "payload": {
      "id": "<uuid>",
      "entryType": "Message",
      "abstractMessage": {
        "messageType": "StaticContentMessage",
        "id": "<same uuid>",
        "staticContent": { "formatType": "Text", "text": "Where is my order?" }
      }
    }
  }]
}
```

- `to` + `from` identify the conversation. The first message creates the conversation, a `MessagingSession` and a
  `MessagingEndUser`; later ones join it. The answer returns `conversationIdentifier` and the session id.
- Other entry types: `TypingStartedIndicator`, `TypingStoppedIndicator`, `MessageDeliveryFailed`.
- Files: `AttachmentInteraction`, one file per call, up to 25 MB, common image, audio, video and PDF types; the upload
  is asynchronous and its result comes as a `MessageUpdated` event.
- `routingAttributes` feed custom parameters that the channel maps to Omni-Channel flow variables (value up to the
  parameter's maximum length, at most 1,500), sent with the user's first message.
- Other endpoints: `/v1/conversation` (start a conversation proactively), `/v1/messagingSession` (End or Inactivate a
  session, API 65.0+), `/v1/capabilities` (register what the channel can render), `/v1/acknowledgement`,
  `/v1/conversationEntry`, `/v1/participant`.

Sources: [Send Inbound Message Interactions](https://developer.salesforce.com/docs/service/interaction-service-api/references/interaction-service-reference/api-interaction-api.html),
[Message Interaction](https://developer.salesforce.com/docs/service/interaction-service-api/references/interaction-service-reference/interaction-type-message.html),
[File Attachment Interaction](https://developer.salesforce.com/docs/service/interaction-service-api/references/interaction-service-reference/interaction-type-file-attachment.html),
[Establish a Conversation](https://developer.salesforce.com/docs/service/interaction-service-api/references/interaction-service-reference/api-conversation.html),
[End or Inactivate a Messaging Session](https://developer.salesforce.com/docs/service/interaction-service-api/references/interaction-service-reference/api-messagingsession.html),
[Add Support for Custom Parameters](https://developer.salesforce.com/docs/service/messaging-partner/guide/add-custom-objects.html).

### Outbound: replies back to the middleware

**No webhook.** Salesforce publishes each outbound entry to our custom platform event (`EventType`, `Payload` JSON);
the docs tell the middleware to subscribe with the **Pub/Sub API** (gRPC, a long-lived stream). Payloads carry
`recipient.subject` (our `from`), `conversationIdentifier`, `channelAddressIdentifier` and the entry:

- `Message`: text from a rep (`sender.role = Agent`) or from the AI agent (`sender.role = Chatbot`), with attachments as
  download links and citations for the agent's sources;
- `TypingStartedIndicator` / `TypingStoppedIndicator` (if the admin turns on the typing setting);
- progress indicators of an Agentforce agent (if turned on and registered with `/v1/capabilities`);
- `ParticipantChanged` (rep joined or left; usable for clean-up), `MessageUpdated` (file upload result), read and
  delivery acknowledgements.

Every outbound event counts against the high-volume platform event allocation (here 10,000 deliveries a day), so the
typing and progress settings cost events; settings take up to an hour to apply.

Ways for our serverless gateway to receive the event (the first is the documented one):

| Way | How | Fit |
|---|---|---|
| Pub/Sub API | a gRPC subscriber that stays connected | needs an always-on process (Fargate or a small instance); Lambda is a poor fit |
| **Event Relay** | Salesforce relays the event to an Amazon EventBridge partner bus; a rule invokes a Lambda | serverless, AWS-native, events kept as metadata (`PlatformEventChannel`, member, `EventRelayConfig`); not named in the BYOC docs; counts against the same delivery allocation |
| Apex trigger on the event | a trigger enqueues a callout to the gateway | not documented for BYOC; adds Apex limits and latency |

Event Relay in Developer Edition: the metadata type is offered in this org; a third-party AWS article says it works in
Developer Edition; I found no Salesforce page that says so.

Sources: [Outbound Event Reference](https://developer.salesforce.com/docs/service/messaging-partner/references/outbound-event-reference/outbound-event-reference.html),
[Considerations and Limitations](https://help.salesforce.com/s/articleView?id=service.partner_messaging_consideration_and_limitations.htm&type=5),
[Progress indicators](https://developer.salesforce.com/docs/service/messaging-partner/guide/progress-indicators.html),
[Event Relay](https://developer.salesforce.com/docs/platform/event-relay/overview),
[Streaming Salesforce events to AWS with Event Relay (AWS, third party)](https://builder.aws.com/content/3K1F18273rnBvUdHdGZ4NYuf2Eb/streaming-salesforce-events-to-aws-with-event-relay-and-eventbridge).

## 3. Connecting the Partner Service Agent

- **Inbound**: an Omni-Channel flow (input `recordId` = the MessagingSession id) with *Route Work*, service channel
  Messaging, route to **Agentforce Service Agent** → our agent; set as the channel's routing with a fallback queue.
- **Escalation to a person**: an outbound Omni-Channel flow routing to a queue (or rep), chosen on the agent's
  Connections tab. In Agent Script: a `connection messaging:` block (`outbound_route_type: "OmniChannelFlow"`,
  `outbound_route_name`, `escalation_message`) with `@utils.escalate`.
- **Context for the agent**: Agent Script linked variables have exactly these sources: `@MessagingSession.Id`,
  `.MessagingEndUserId`, `.EndUserLanguage`, `@MessagingEndUser.ContactId`, `@VoiceCall.Id`. So the agent can get the
  **contact** (`contact_id: linked string`, `source: @MessagingEndUser.ContactId`), not the account and not custom
  fields. The account must come from the contact in Apex: the actions take the contact and read its account, as
  `Messenger_Link__c` already does (D-78).
- Today `partner_account_id` is an external variable set by the Agent API. In a Messaging session nothing sets it; if
  the agent serves both the API and Messaging, the script must accept either (`contact_id` when present, otherwise
  `partner_account_id`). Not tested.
- Extras: proactive first message through `/v1/conversation`; metadata written to custom MessagingSession fields by a
  flow action (for example an escalation reason) for the rep.

Sources: [Set Up an Agentforce Service Agent for BYOC](https://help.salesforce.com/s/articleView?id=service.messaging_byoc_ccaas_ai_agent.htm&type=5),
[Support Agentforce Service Agents (Messaging)](https://developer.salesforce.com/docs/service/messaging-partner/guide/create-agentforce-service-agent.html),
[Support Agentforce Service Agents (CCaaS)](https://developer.salesforce.com/docs/service/messaging-byoc-ccaas/guide/create-agentforce-service-agent.html),
[Agent Script: Variables](https://developer.salesforce.com/docs/ai/agentforce/guide/ascript-ref-variables.html),
[Agent Script: Blocks (connection)](https://developer.salesforce.com/docs/ai/agentforce/guide/ascript-blocks.html).

## 4. Tying a MessagingEndUser to a Contact

Salesforce creates the `MessagingEndUser` from `from`; its `ContactId` (and `AccountId`) are ours to fill. Two ways:

1. **Lookup in Salesforce (preferred).** The gateway sends `from` = our user hash (`External_User_Hash__c`, already
   the SHA-256 of channel and user). The inbound Omni-Channel flow (or an invocable Apex action in it) finds the active
   `Messenger_Link__c` by that hash, writes `Contact__c` and its account to the `MessagingEndUser`, then routes to the
   agent. One source of truth, nothing extra from the middleware. To check: that `MessagingPlatformKey` (or
   `MessagingExternalUserKey`) really holds `from`.
2. **Custom parameter.** The gateway passes the contact id in `routingAttributes`; a flow variable writes it. Works
   only with the first message of a session and trusts the middleware with ids.

Linking itself stays in the gateway: only **linked** users' messages go to the Interaction Service; unlinked users
get the code flow as now (the code never reaches Messaging). `/unlink` and relinking change the link; the flow runs
again at the next session start, so `ContactId` follows. A contact without an account links nothing (D-78), and the
flow must route such a session to the fallback queue, not to the agent.

## 5. What changes in the gateway

```
Telegram ─▶ IngressFunction ─▶ FIFO queue ─▶ ConversationFunction ──▶ link REST (linked? redeem code)
          adapter: verify,      (per user)    commands, codes        └▶ Interaction Service  POST /api/v1/interactions
          parse                                                          (JWT bearer, named user)
                                                                                │
                              Salesforce Messaging: MessagingSession ─▶ Omni-Channel flow
                              (link → ContactId) ─▶ Partner Service Agent ─▶ escalation ─▶ queue ─▶ rep in console
                                                                                │
Telegram ◀─ adapter.send ◀── OutboundFunction ◀── EventBridge ◀── Event Relay ◀─ custom platform event
            showTyping        (hash → chat id)
```

| Part | Fate |
|---|---|
| Adapters (`verify`, `parse`, `send`, `showTyping`), webhook secret check, ingress, FIFO queue, dead letters | stay |
| Commands, code redemption, link REST, attempt limit | stay (only linked users go on to Messaging) |
| Agent API session handling (`startSession`, `sendMessage`, `endSession`, session rows in DynamoDB, retry on 404/410) | **goes**; `/new` becomes `/v1/messagingSession` End |
| Client credentials token | stays for the link REST; a second token by **JWT bearer** for the Interaction Service (private key in SSM) |
| New `core/interaction.ts` | token, multipart `/interactions`, typing, End session |
| New `OutboundFunction` | parses the event payload, maps `recipient.subject` (hash) to the reply address, calls `send` / `showTyping`; ignores its own and system entries |
| New in CDK | EventBridge partner bus rule, outbound Lambda, SSM parameters for the key, channel address and definition name |
| **Reply address** | today the chat id lives only in the queue. Outbound events arrive later with only the hash, so the gateway must store hash → chat id (DynamoDB, TTL) — or send an encrypted chat id as `from`. A decision for the owner (D-74 says only hashes) |

Salesforce side, in the repository: the platform event, the `ConversationChannelDefinition`, the inbound and outbound
Omni-Channel flows, the queue, presence status and routing configuration, the cloned rep permission set, the Event
Relay channel, member and config with a Named Credential (AWS account id as a placeholder), the agent's
`connection messaging:` block and linked variable, actions that take the contact. UI-only: the channel creation
wizard, linking the External Client App, activation.

Rough effort: Salesforce setup 1–2 days (much of it first-time clicking), gateway 2–3 days, tests and a live run
1 day. The Agent API path keeps working beside it until the switch.

## 6. Limits, costs and risks

- **Provisioning**: the main unknown (see the verdict). First cheap check: Setup → Messaging Settings → New Channel
  shows a tile for a custom definition after the definition exists.
- **Licences**: Partner Messaging User 5 here; each rep in the console needs one. In production: Digital Engagement or
  Agentforce Contact Center Digital *with Partner Messaging* per rep (Salesforce lists Contact Center Digital at about
  75 USD per user a month; the Partner Messaging price is not public).
- **Events**: 10,000 deliveries a day here; each agent or rep reply, typing indicator and progress indicator is one.
  Fine for a demo, a real cost driver in production.
- **Agentforce usage**: the agent's turns are billed as now (the org's Agentforce consumption); I found no separate
  per-conversation charge for Partner Messaging itself. WhatsApp and SMS message credits do not apply to it.
- **Developer Edition**: a custom platform event definition counts against a small allowance (5 per the platform event
  allocations); Event Relay availability is not confirmed by Salesforce; settings take up to an hour.
- **Telegram cannot do**: read receipts and delivery receipts for the bot's messages (the Bot API does not report
  them), the user's typing indicator (bots do not get it), authentication and payment components (not supported by
  BYOC either). Buttons can map to Telegram inline keyboards, Markdown to Telegram's own subset; files up to 20 MB
  through `getFile` (BYOC takes 25 MB).
- **Security**: the Interaction Service user is a named user with a private key in SSM; who that user is and how small
  its access can be is open. Personal data: transcripts now live in Salesforce (`ConversationEntry`), which is the
  point, but also means Telegram text is stored in the org; no Telegram id needs to reach Salesforce.
- **Docs drift**: names changed during 2026 (Partner Messaging, Partner Contact Center Messaging); some fields were
  removed in API 66.0. Pin the API version.

## Open questions

1. Does Messaging Settings let us create and activate a channel on our own definition in this org?
2. Which user can be the JWT `sub`: does an API-only user with a permission set work, or must it be an administrator?
   Does client credentials work with `interaction_api`?
3. Does `MessagingEndUser.MessagingPlatformKey` hold our `from`?
4. Is Event Relay available in this Developer Edition, and does it relay the BYOC event (it should: a custom
   high-volume event)? Fallback: Pub/Sub on a small always-on task.
5. Can one agent serve the Agent API and Messaging at once with `contact_id` linked and `partner_account_id` external?
6. Hash → chat id: a DynamoDB mapping or an encrypted `from`?
7. Does the agent's welcome message arrive as an outbound event before the user's first question is answered, and how
   should Telegram show it?

## Phase A result (2026-12-19)

Setup → Messaging Settings, looked at without saving anything: the *Messaging* switch is off; *New Channel* opens
"Add a Channel" with one native tile, **Enhanced Chat**, and a **Bring Your Own Channel** section ("Don't see the
Bring Your Own Channel messaging channel you need? … install the managed package … then return to this screen"). No
WhatsApp, SMS or Facebook tiles. So the BYOC part of the wizard is there, and a tile should appear once a
`ConversationChannelDefinition` exists in the org; the native social channels are not provisioned. Still unproven:
whether our own definition (not a managed package's) gets a tile, and whether the channel activates.

With *Messaging* switched on (2026-12-19, owner's yes; no terms dialog), the wizard lists five native tiles:
**WhatsApp**, Enhanced Chat, Facebook Messenger, Apple Messages for Business and LINE, and still the empty Bring Your
Own Channel section ("No Bring Your Own Channel managed packages are installed"). The WhatsApp step, looked at without
saving, is Meta's embedded sign-up: "Connect to WhatsApp" → Facebook login → choose a Meta Business Account and
Business Profile → verify the business phone number; it names Twilio and WhatsApp as non-Salesforce applications whose
terms the admin accepts. So native WhatsApp is offered in this Developer Edition; it needs a Meta Business Account and
a phone number of its own.

## Proposed phases

| Phase | What | Changes the org? |
|---|---|---|
| A | Owner looks at Messaging Settings → New Channel; confirm a definition tile can appear (no save) | no |
| B | Salesforce pieces by hand: platform event, definition (Tooling API), External Client App with JWT, channel routed to a queue, one rep online; send one message with `curl` and answer it from the console; outbound event read with a Pub/Sub test client on the laptop | yes |
| C | Route to the Partner Service Agent through an Omni-Channel flow, link lookup writes `ContactId`, agent reads `contact_id`; escalation flow to the queue | yes |
| D | Outbound to AWS: Event Relay → EventBridge → `OutboundFunction`; gateway's inbound core switched from the Agent API to the Interaction Service behind a setting | yes, and AWS |
| E | Everything into the repository as metadata, decisions logged, the Agent API path kept or removed | — |

Each phase needs the owner's yes before anything is deployed or changed.
