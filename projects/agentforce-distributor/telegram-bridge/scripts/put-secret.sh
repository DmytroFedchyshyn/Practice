#!/usr/bin/env bash
# Puts one bridge setting into SSM Parameter Store (account `portfolio-old`) without showing it.
#
#   scripts/put-secret.sh bot-token           # from the clipboard (copy the token first), stored encrypted
#   scripts/put-secret.sh sf-client-secret    # likewise for the External Client App's consumer secret
#   scripts/put-secret.sh webhook-secret --generate   # a new random secret, never shown
#   scripts/put-secret.sh sf-agent-id 0Xx...  # a non-secret value given on the command line
#
# Values never reach the terminal, Git or a log; the clipboard is cleared after reading.
set -euo pipefail
PROFILE=portfolio-old
REGION=eu-central-1
PREFIX=/distributor/telegram-bridge/
name="${1:?name, for example bot-token}"

case "$name" in
    bot-token|webhook-secret|sf-client-id|sf-client-secret|sf-my-domain-url|sf-agent-id) ;;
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
