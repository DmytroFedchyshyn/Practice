#!/usr/bin/env bash
# Points the Meta app's WhatsApp webhook at the gateway's /whatsapp path (D-82), with the verify token the adapter
# checks, and subscribes the WhatsApp Business Account to the app. Reads ids and secrets from SSM and the URL from the
# CDK outputs; shows none of the secrets. Meta calls the URL with hub.challenge at once, so deploy the stack first.
#
#   scripts/whatsapp-webhook.sh          # register the webhook and subscribe the account
#   scripts/whatsapp-webhook.sh --info   # what the app has registered (callback URL host and fields only)
#
# If Meta refuses the API call, the same can be done in the App Dashboard: WhatsApp > Configuration > Webhook, with the
# callback URL ending in /whatsapp, and the field "messages" subscribed.
set -euo pipefail
cd "$(dirname "$0")/.."
PROFILE=portfolio-old
REGION=eu-central-1
PREFIX=/distributor/messenger-gateway/whatsapp/
GRAPH=https://graph.facebook.com/v23.0

param() { aws ssm get-parameter --profile "$PROFILE" --region "$REGION" --name "$PREFIX$1" --with-decryption --query Parameter.Value --output text; }
app_id=$(param app-id)
app_token="$app_id|$(param app-secret)"

if [[ "${1:-}" == "--info" ]]; then
    curl -s -G "$GRAPH/$app_id/subscriptions" --data-urlencode "access_token=$app_token" \
        | jq '[.data[]? | {object, active, callback_host: (.callback_url | split("/")[2] | split(".")[0][0:6] + "…"), fields: [.fields[]?.name]}]'
    exit 0
fi

base=$(jq -r '.DistributorMessengerGateway.IngressUrl' cdk.out/outputs.json)
curl -s -X POST "$GRAPH/$app_id/subscriptions" \
    --data-urlencode "access_token=$app_token" \
    --data-urlencode 'object=whatsapp_business_account' \
    --data-urlencode "callback_url=${base%/}/whatsapp" \
    --data-urlencode "verify_token=$(param verify-token)" \
    --data-urlencode 'fields=messages' | jq '{success, error: .error.message}'
curl -s -X POST "$GRAPH/$(param business-account-id)/subscribed_apps" \
    --data-urlencode "access_token=$(param access-token)" | jq '{success, error: .error.message}'
