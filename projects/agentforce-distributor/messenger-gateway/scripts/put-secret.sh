#!/usr/bin/env bash
# Puts one gateway setting into SSM Parameter Store (account `portfolio-old`) without showing it (D-75).
#
#   scripts/put-secret.sh telegram/bot-token                 # from the clipboard (copy it first), stored encrypted
#   scripts/put-secret.sh salesforce/client-id               # likewise: the External Client App's consumer key
#   scripts/put-secret.sh salesforce/client-secret           # and its consumer secret
#   scripts/put-secret.sh telegram/webhook-secret --generate # a new random secret, never shown
#   scripts/put-secret.sh salesforce/agent-id 0Xx...         # a value that is not secret, on the command line
#
# Values never reach the terminal, Git or a log; the clipboard is cleared after reading.
set -euo pipefail
PROFILE=portfolio-old
REGION=eu-central-1
PREFIX=/distributor/messenger-gateway/
name="${1:?name, for example telegram/bot-token}"

case "$name" in
    salesforce/client-id|salesforce/client-secret|salesforce/my-domain-url|salesforce/agent-id) ;;
    */bot-token|*/webhook-secret) ;;
    *) echo "Unknown name: $name" >&2; exit 2 ;;
esac

if [[ "${2:-}" == "--generate" ]]; then
    value=$(openssl rand -hex 32)
elif [[ -n "${2:-}" ]]; then
    value="$2"
else
    value=$(pbpaste | tr -d '[:space:]')
    printf '' | pbcopy
fi
[[ -n "$value" ]] || { echo "Nothing to store: the clipboard is empty." >&2; exit 2; }

aws ssm put-parameter --profile "$PROFILE" --region "$REGION" --name "$PREFIX$name" --type SecureString \
    --overwrite --value "$value" --query Version --output text >/dev/null
unset value
echo "Stored $PREFIX$name (encrypted)."
