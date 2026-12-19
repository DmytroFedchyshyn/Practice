#!/usr/bin/env bash
# Sends ERP stock rows to the Data Cloud Ingestion API connection ERP Stock Feed, as the integration user, through the
# external client app Distributor_ERP_Feed with the OAuth 2.0 JWT bearer flow (D-58). Tokens are never printed.
#
#   tools/ingest-erp-stock.sh token                 # get both tokens, print only whether it worked
#   tools/ingest-erp-stock.sh test <payload.json>   # validate the rows against the schema; ingests nothing
#   tools/ingest-erp-stock.sh send <payload.json>   # upsert the rows (202 Accepted; processed in about 3 minutes)
#
# The same connection takes the ERP's contacts (D-83): OBJECT=erp_contact tools/ingest-erp-stock.sh send <payload.json>
#
# Needs in .env (never committed): INGEST_USER (username) and INGEST_CONSUMER_KEY (the app's consumer key); the
# private key is .secrets/erp-stock-feed.key. LOGIN_URL defaults to https://login.salesforce.com.
set -euo pipefail
cd "$(dirname "$0")/.."

SOURCE=ERP_Stock_Feed
OBJECT="${OBJECT:-erp_stock_level}"
KEY=.secrets/erp-stock-feed.key
LOGIN_URL="${LOGIN_URL:-https://login.salesforce.com}"

env_value() {
    local value="${!1:-}"
    if [[ -z "$value" && -f .env ]]; then value=$(sed -n "s/^$1=//p" .env | head -1); fi
    [[ -n "$value" ]] || { echo "Set $1 in the environment or in .env (see .env.example)." >&2; exit 2; }
    printf '%s' "$value"
}

b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }

# JSON field from standard input, without printing the rest.
json_field() { node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const j=JSON.parse(s);if(j[process.argv[1]]===undefined){console.error("Token request failed: "+(j.error||"")+" "+(j.error_description||j.message||""));process.exit(1)}console.log(j[process.argv[1]])})' "$1"; }

data_cloud_token() {
    local user consumer header claims unsigned signature sf_response sf_token sf_instance dc_response
    user=$(env_value INGEST_USER)
    consumer=$(env_value INGEST_CONSUMER_KEY)
    [[ -f "$KEY" ]] || { echo "Missing private key $KEY." >&2; exit 2; }

    header=$(printf '{"alg":"RS256"}' | b64url)
    claims=$(printf '{"iss":"%s","sub":"%s","aud":"%s","exp":%d}' "$consumer" "$user" "$LOGIN_URL" $(($(date +%s) + 180)) | b64url)
    unsigned="$header.$claims"
    signature=$(printf '%s' "$unsigned" | openssl dgst -sha256 -sign "$KEY" -binary | b64url)

    # Step 1: a Salesforce access token for the integration user.
    sf_response=$(curl -sS -X POST "$LOGIN_URL/services/oauth2/token" \
        --data-urlencode "grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer" \
        --data-urlencode "assertion=$unsigned.$signature")
    sf_token=$(json_field access_token <<<"$sf_response") || { echo "(step 1: Salesforce token)" >&2; exit 1; }
    sf_instance=$(json_field instance_url <<<"$sf_response")

    # Step 2: exchange it for a Data Cloud token at the org's /services/a360/token.
    dc_response=$(curl -sS -X POST "$sf_instance/services/a360/token" \
        --data-urlencode "grant_type=urn:salesforce:grant-type:external:cdp" \
        --data-urlencode "subject_token=$sf_token" \
        --data-urlencode "subject_token_type=urn:ietf:params:oauth:token-type:access_token")
    DC_TOKEN=$(json_field access_token <<<"$dc_response") || { echo "(step 2: Data Cloud token exchange)" >&2; exit 1; }
    DC_INSTANCE=$(json_field instance_url <<<"$dc_response")
    [[ "$DC_INSTANCE" == https://* ]] || DC_INSTANCE="https://$DC_INSTANCE"
}

post_rows() {
    local path="$1" payload="$2"
    [[ -f "$payload" ]] || { echo "No payload file $payload." >&2; exit 2; }
    data_cloud_token
    curl -sS -o /dev/stderr -w 'HTTP %{http_code}\n' -X POST "$DC_INSTANCE/api/v1/ingest/sources/$SOURCE/$OBJECT$path" \
        -H "Authorization: Bearer $DC_TOKEN" -H "Content-Type: application/json" --data-binary "@$payload"
}

case "${1:-}" in
    token) data_cloud_token && echo "Got a Salesforce token and a Data Cloud token." ;;
    test) post_rows /actions/test "${2:-}" ;;
    send) post_rows "" "${2:-}" ;;
    *) sed -n '2,11p' "$0"; exit 2 ;;
esac
