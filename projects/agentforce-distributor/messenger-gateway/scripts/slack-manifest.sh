#!/usr/bin/env bash
# Prints the Slack app manifest for the gateway (D-84), with the events URL from the CDK outputs. Paste it at
# api.slack.com/apps > Create New App > From a manifest (JSON). The URL holds no secret, but it stays out of Git.
set -euo pipefail
cd "$(dirname "$0")/.."
base=$(jq -r '.DistributorMessengerGateway.IngressUrl' cdk.out/outputs.json)
jq -n --arg url "${base%/}/slack" '{
  display_information: { name: "Distributor Partner Service", description: "The distributor'"'"'s partner service agent (practice)." },
  features: {
    app_home: { home_tab_enabled: false, messages_tab_enabled: true, messages_tab_read_only_enabled: false },
    bot_user: { display_name: "Distributor Partner Service", always_online: true }
  },
  oauth_config: { scopes: { bot: ["chat:write", "im:history"] } },
  settings: {
    event_subscriptions: { request_url: $url, bot_events: ["message.im"] },
    org_deploy_enabled: false,
    socket_mode_enabled: false,
    token_rotation_enabled: false
  }
}'
