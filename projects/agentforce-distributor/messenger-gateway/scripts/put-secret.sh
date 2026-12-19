#!/usr/bin/env bash
# Puts one gateway setting into SSM Parameter Store (account `portfolio-old`) without showing it (D-75).
#
#   scripts/put-secret.sh telegram/bot-token                 # from the clipboard, or pasted at a hidden prompt
#   scripts/put-secret.sh salesforce/client-id               # likewise: the External Client App's consumer key
#   scripts/put-secret.sh salesforce/client-secret           # and its consumer secret
#   scripts/put-secret.sh telegram/webhook-secret --generate # a new random secret, never shown
#   scripts/put-secret.sh salesforce/agent-id 0Xx...         # a value that is not secret, on the command line
#   scripts/put-secret.sh whatsapp/app-secret                # Meta app secret (App settings > Basic), from the clipboard
#   scripts/put-secret.sh whatsapp/access-token              # WhatsApp access token (API Setup), from the clipboard
#   scripts/put-secret.sh whatsapp/verify-token --generate   # the webhook verify token, never shown
#   scripts/put-secret.sh whatsapp/phone-number-id 1234...   # ids that are not secret, on the command line:
#   scripts/put-secret.sh whatsapp/app-id 1234...            #   phone number id, app id and
#   scripts/put-secret.sh whatsapp/business-account-id 12... #   WhatsApp Business Account id
#   scripts/put-secret.sh slack/signing-secret               # Slack app: Basic Information > Signing Secret
#   scripts/put-secret.sh slack/bot-token                    # Slack app: OAuth & Permissions > Bot User OAuth Token
#
# Values never show in the terminal, Git or a log; the clipboard is cleared after reading.
set -euo pipefail
PROFILE=portfolio-old
REGION=eu-central-1
PREFIX=/distributor/messenger-gateway/
name="${1:?name, for example telegram/bot-token}"

case "$name" in
    salesforce/client-id|salesforce/client-secret|salesforce/my-domain-url|salesforce/agent-id) ;;
    */bot-token|*/webhook-secret) ;;
    whatsapp/app-secret|whatsapp/access-token|whatsapp/verify-token|whatsapp/phone-number-id|whatsapp/app-id|whatsapp/business-account-id) ;;
    slack/signing-secret|slack/bot-token) ;;
    *) echo "Unknown name: $name" >&2; exit 2 ;;
esac

if [[ "${2:-}" == "--generate" ]]; then
    value=$(openssl rand -hex 32)
elif [[ -n "${2:-}" ]]; then
    value="$2"
else
    value=$(pbpaste | tr -d '[:space:]')
    printf '' | pbcopy
    # Nothing in the clipboard: ask for it, hidden like a password (paste with Cmd+V, then Enter).
    if [[ -z "$value" && -t 0 ]]; then
        read -rs -p "Paste the value for $name (hidden), then press Enter: " value
        echo
        value=$(printf '%s' "$value" | tr -d '[:space:]')
    fi
fi
[[ -n "$value" ]] || { echo "Nothing to store: the clipboard is empty and nothing was pasted." >&2; exit 2; }

# Refuse a value of the wrong kind, so a key copied for one name never lands under another. The message names the
# kind only, never the value.
case "$name" in
    slack/bot-token) pattern='^xoxb-[0-9A-Za-z-]{20,}$'; kind='a Slack bot token (starts with xoxb-)' ;;
    slack/signing-secret) pattern='^[a-f0-9]{32}$'; kind='a Slack signing secret (32 hex characters)' ;;
    */bot-token) pattern='^[0-9]{6,12}:[A-Za-z0-9_-]{30,40}$'; kind='a Telegram bot token (digits, a colon, then letters)' ;;
    salesforce/client-id) pattern='^3MVG[A-Za-z0-9._]{50,}$'; kind='a Salesforce consumer key (starts with 3MVG)' ;;
    salesforce/client-secret) pattern='^[A-Za-z0-9]{32,}$'; kind='a Salesforce consumer secret (letters and digits only)' ;;
    salesforce/my-domain-url) pattern='^https://[a-z0-9.-]+\.my\.salesforce\.com$'; kind='a My Domain URL' ;;
    whatsapp/app-secret) pattern='^[a-f0-9]{32}$'; kind='a Meta app secret (32 hex characters)' ;;
    whatsapp/access-token) pattern='^EA[A-Za-z0-9]{50,}$'; kind='a Meta access token (starts with EA)' ;;
    whatsapp/phone-number-id|whatsapp/app-id|whatsapp/business-account-id) pattern='^[0-9]{10,20}$'; kind='a Meta id (digits only)' ;;
    *) pattern='.' ; kind='' ;;
esac
if ! [[ "$value" =~ $pattern ]] || { [[ "$name" == salesforce/client-secret ]] && [[ "$value" == 3MVG* ]]; }; then
    unset value
    echo "Not stored: the clipboard does not hold $kind. Copy the right value and run the command again." >&2
    exit 2
fi

aws ssm put-parameter --profile "$PROFILE" --region "$REGION" --name "$PREFIX$name" --type SecureString \
    --overwrite --value "$value" --query Version --output text >/dev/null
unset value
echo "Stored $PREFIX$name (encrypted)."
