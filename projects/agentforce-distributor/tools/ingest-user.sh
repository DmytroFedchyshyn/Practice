#!/usr/bin/env bash
# Creates the ERP feed's integration user from config/ingest-user-def.json (API only, Salesforce Integration licence,
# permission set Distributor_ERP_Ingest). The username is read from INGEST_USER in the environment or .env, so it never
# reaches the repository (D-58). Writes to the org: run only after the owner's yes.
#
#   tools/ingest-user.sh create
set -euo pipefail
cd "$(dirname "$0")/.."

user="${INGEST_USER:-}"
if [[ -z "$user" && -f .env ]]; then user=$(sed -n 's/^INGEST_USER=//p' .env | head -1); fi
[[ -n "$user" ]] || { echo "Set INGEST_USER in the environment or in .env (see .env.example)." >&2; exit 2; }

case "${1:-}" in
    create)
        def=$(mktemp); trap 'rm -f "$def"' EXIT
        sed "s|\"INGEST_USER\"|\"$user\"|" config/ingest-user-def.json > "$def"
        sf org create user --definition-file "$def" --target-org "${TARGET_ORG:-agentforce-dev}" --set-alias erp-feed-user
        ;;
    *) sed -n '2,6p' "$0"; exit 2 ;;
esac
