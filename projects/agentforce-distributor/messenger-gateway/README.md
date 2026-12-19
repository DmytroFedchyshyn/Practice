# Messenger gateway

The Partner Service Agent in messengers, Telegram first (D-73, D-74, D-75, [research](../docs/investigation/07-messengers.md)).
One gateway serves every messenger: a thin adapter per messenger, one conversation core, one Salesforce connection.

```
Telegram ─┐                                                       ┌─ link REST (who the user is)
WhatsApp ─┼─▶ IngressFunction ─▶ FIFO queue ─▶ ConversationFunction ─┤
  …      ─┘   /<channel>: adapter  (per user,   commands, codes,     └─ Agent API (one session per user)
              checks and reshapes   dead letters) sessions            as the API-only gateway user
```

## Adding a messenger

1. `lambda/channels/<name>.ts`: an adapter (`verify`, `parse`, `send`, `showTyping`, and `handshake` when the messenger checks the webhook URL first), see `core/channel.ts`. Telegram, WhatsApp and Slack are the examples.
2. One entry in `lambda/channels/index.ts` (path and name) and the name in `ChannelName`.
3. One picklist value in `Messenger_Link__c.Channel__c`. Nothing else in Salesforce changes.
4. Its secrets under `/distributor/messenger-gateway/<name>/`, and its webhook pointed at `<IngressUrl>/<name>`.

## How a user is identified

A manager opens the partner's contact and runs **Issue Messenger Code**. The contact sends the eight-character code
from a messenger within 30 minutes; the gateway redeems it with the channel and the SHA-256 of channel and user id,
and from then on every agent session of that user starts with the contact and the contact's account from the link
(D-78), the channel, the messenger's language and a delivery calendar of today and the next two weeks (D-85).
WhatsApp sends no language, so +380 numbers get Ukrainian. The gateway's own messages follow the messenger's language,
and come in Ukrainian and English together when it sends none (Slack); the "linked" message names the contact by first
name. Salesforce stores only hashes. Five wrong codes an hour per user are allowed; codes are read only from users who are not linked.

Commands in any messenger: `/start`, `/help`, `/new` (a new conversation), `/unlink`. In Slack, whose slash belongs to its own commands, the same words work without it: `new`, `unlink`, `help`, `start`.

## Settings (SSM Parameter Store, `/distributor/messenger-gateway/`)

| Name | What | Who sets it |
|---|---|---|
| `salesforce/client-id`, `salesforce/client-secret` | consumer key and secret of `Distributor_Messenger_Gateway` | the owner, from the clipboard |
| `salesforce/my-domain-url`, `salesforce/agent-id` | My Domain URL, the agent's `BotDefinition` id | `scripts/put-secret.sh <name> <value>` |
| `telegram/bot-token` | from BotFather | the owner, from the clipboard |
| `telegram/webhook-secret` | random | `scripts/put-secret.sh telegram/webhook-secret --generate` |
| `whatsapp/app-secret` | Meta app secret (App settings → Basic), checks `X-Hub-Signature-256` | the owner, from the clipboard |
| `whatsapp/access-token` | WhatsApp access token (WhatsApp → API Setup; a system user token for longer use) | the owner, from the clipboard |
| `whatsapp/verify-token` | random, answered to Meta's `hub.challenge` | `scripts/put-secret.sh whatsapp/verify-token --generate` |
| `whatsapp/phone-number-id`, `whatsapp/app-id`, `whatsapp/business-account-id` | Meta ids, not secret | `scripts/put-secret.sh <name> <value>` |
| `slack/signing-secret` | Slack app → Basic Information → Signing Secret; checks `X-Slack-Signature` | the owner, from the clipboard |
| `slack/bot-token` | Slack app → OAuth & Permissions → Bot User OAuth Token (`xoxb-…`) | the owner, from the clipboard |

None of them is in Git, in the CDK template or in a log. The public entry may read only the webhook secrets; logs hold
a channel, an outcome and a duration per message, never a text or a user id.

## Commands

Run from this folder with Node 22 or later.

```bash
npm install
npm run build && npm test
npm run synth
npm run deploy -- --outputs-file cdk.out/outputs.json   # only after the owner's yes
scripts/telegram-webhook.sh            # point the Telegram bot at <IngressUrl>/telegram
scripts/telegram-webhook.sh --info
scripts/telegram-commands.sh           # the bot's "/" menu: /new, /unlink, /help, in English and Ukrainian
scripts/whatsapp-webhook.sh            # register <IngressUrl>/whatsapp in the Meta app and subscribe the account
scripts/whatsapp-webhook.sh --info
scripts/slack-manifest.sh              # the Slack app manifest with <IngressUrl>/slack, to paste at api.slack.com/apps
npm run destroy
```

## Costs

Lambda, SQS, DynamoDB and the function URL stay in the free tier at this volume. Each agent answer uses the org's
Agentforce credits as any agent conversation does.
