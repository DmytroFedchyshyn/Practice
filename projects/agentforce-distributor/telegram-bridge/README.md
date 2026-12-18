# Telegram bridge

The Partner Service Agent in Telegram (D-73, D-74, [research](../docs/investigation/07-messengers.md)). Telegram has
no Salesforce channel, so a bridge on AWS carries each message to the Agentforce Agent API and the answer back.

```
Telegram ──webhook──▶ WebhookFunction ──async──▶ WorkerFunction ──▶ Salesforce: link REST, Agent API
            (checks the secret header,             (commands, codes,     (client credentials as the
             drops repeats, answers at once)        one session a chat)   API-only bridge user)
```

## How a partner is identified

A chat id says nothing about who writes. A manager opens the partner's account and runs **Issue Telegram Code**; the
partner sends the eight-character code to `@dst_partner_practice_bot` within 30 minutes. The bridge redeems it with
the SHA-256 of the chat id (`MessengerLinkResource`), and from then on every agent session of that chat starts with
`partner_account_id` from the link. Salesforce stores only hashes of the code and of the chat id. Five wrong codes
an hour per chat are allowed; codes are read only from chats that are not linked.

Commands: `/start`, `/help`, `/new` (a new conversation), `/unlink`.

## Settings (SSM Parameter Store, `/distributor/telegram-bridge/`)

| Name | What | Who sets it |
|---|---|---|
| `bot-token` | from BotFather | the owner, from the clipboard: `scripts/put-secret.sh bot-token` |
| `sf-client-id`, `sf-client-secret` | consumer key and secret of `Distributor_Telegram_Bridge` | the owner, from the clipboard |
| `webhook-secret` | random | `scripts/put-secret.sh webhook-secret --generate` |
| `sf-my-domain-url`, `sf-agent-id` | My Domain URL, the agent's `BotDefinition` id | `scripts/put-secret.sh <name> <value>` |

None of them is in Git, in the CDK template or in a log; the worker logs only an outcome and a duration per message.

## Commands

Run from this folder with Node 22 or later.

```bash
npm install
npm run build && npm test
npm run synth
npm run deploy -- --outputs-file cdk.out/outputs.json   # only after the owner's yes
scripts/set-webhook.sh            # register the webhook with Telegram
scripts/set-webhook.sh --info     # what Telegram has registered
npm run destroy
```

## Costs

Lambda, DynamoDB and the function URL stay in the free tier at this volume. Each agent answer uses the org's
Agentforce credits as any agent conversation does.
