#!/usr/bin/env bash
# Points the Telegram bot at the gateway's /telegram path with the secret header the adapter checks. Reads the bot
# token and the webhook secret from SSM and the URL from the CDK outputs; shows none of the secrets.
#
#   scripts/telegram-webhook.sh          # register
#   scripts/telegram-webhook.sh --info   # what Telegram has registered (no secret in the answer)
set -euo pipefail
cd "$(dirname "$0")/.."
PROFILE=portfolio-old
REGION=eu-central-1
PREFIX=/distributor/messenger-gateway/telegram/

param() { aws ssm get-parameter --profile "$PROFILE" --region "$REGION" --name "$PREFIX$1" --with-decryption --query Parameter.Value --output text; }
token=$(param bot-token)

if [[ "${1:-}" == "--info" ]]; then
    curl -s "https://api.telegram.org/bot$token/getWebhookInfo" | jq '{url: .result.url, pending: .result.pending_update_count, last_error: .result.last_error_message, allowed: .result.allowed_updates}'
    exit 0
fi

base=$(jq -r '.DistributorMessengerGateway.IngressUrl' cdk.out/outputs.json)
secret=$(param webhook-secret)
curl -s "https://api.telegram.org/bot$token/setWebhook" \
    --data-urlencode "url=${base%/}/telegram" \
    --data-urlencode "secret_token=$secret" \
    --data-urlencode 'allowed_updates=["message"]' \
    --data-urlencode 'drop_pending_updates=true' | jq '{ok, description}'
