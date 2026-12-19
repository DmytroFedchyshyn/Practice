#!/usr/bin/env bash
# Sets the Telegram bot's command menu (the "/" button) in English and, for Ukrainian Telegram apps, in Ukrainian.
# The commands are the gateway's own: /new, /unlink, /help. Reads the bot token from SSM and shows it nowhere.
#
#   scripts/telegram-commands.sh          # set the menu
#   scripts/telegram-commands.sh --info   # what Telegram shows now, in both languages
set -euo pipefail
cd "$(dirname "$0")/.."
PROFILE=portfolio-old
REGION=eu-central-1
PREFIX=/distributor/messenger-gateway/telegram/

token=$(aws ssm get-parameter --profile "$PROFILE" --region "$REGION" --name "${PREFIX}bot-token" --with-decryption --query Parameter.Value --output text)
api="https://api.telegram.org/bot$token"

if [[ "${1:-}" == "--info" ]]; then
    for lang in "" uk; do
        curl -s "$api/getMyCommands" --data-urlencode "language_code=$lang" | jq -c --arg lang "${lang:-default}" '{language: $lang, commands: [.result[] | "/\(.command) \(.description)"]}'
    done
    exit 0
fi

english='[{"command":"new","description":"Start a new conversation"},{"command":"unlink","description":"Unlink this chat"},{"command":"help","description":"What I can do"}]'
ukrainian='[{"command":"new","description":"Почати нову розмову"},{"command":"unlink","description":"Відв'"'"'язати цей чат"},{"command":"help","description":"Що я вмію"}]'
curl -s "$api/setMyCommands" --data-urlencode "commands=$english" | jq -c '{language: "default", ok, description}'
curl -s "$api/setMyCommands" --data-urlencode "commands=$ukrainian" --data-urlencode 'language_code=uk' | jq -c '{language: "uk", ok, description}'
