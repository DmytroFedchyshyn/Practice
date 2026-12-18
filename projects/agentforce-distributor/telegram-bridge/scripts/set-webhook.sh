#!/usr/bin/env bash
# Tells Telegram to send the bot's messages to the bridge's webhook, with the secret header the webhook checks.
# Reads the bot token and the webhook secret from SSM and the URL from the CDK outputs; shows none of the secrets.
#
#   scripts/set-webhook.sh          # register
#   scripts/set-webhook.sh --info   # what Telegram has registered (no secret in the answer)
set -euo pipefail
cd "$(dirname "$0")/.."
PROFILE=portfolio-old
REGION=eu-central-1
PREFIX=/distributor/telegram-bridge/

param() { aws ssm get-parameter --profile "$PROFILE" --region "$REGION" --name "$PREFIX$1" --with-decryption --query Parameter.Value --output text; }
token=$(param bot-token)

if [[ "${1:-}" == "--info" ]]; then
    curl -s "https://api.telegram.org/bot$token/getWebhookInfo" | jq '{url: .result.url, pending: .result.pending_update_count, last_error: .result.last_error_message, allowed: .result.allowed_updates}'
    exit 0
fi

url=$(jq -r '.DistributorTelegramBridge.WebhookUrl' cdk.out/outputs.json)
secret=$(param webhook-secret)
curl -s "https://api.telegram.org/bot$token/setWebhook" \
    --data-urlencode "url=$url" \
    --data-urlencode "secret_token=$secret" \
    --data-urlencode 'allowed_updates=["message"]' \
    --data-urlencode 'drop_pending_updates=true' | jq '{ok, description}'
