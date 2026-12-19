#!/usr/bin/env bash
# Sets up the ERP stock Ingestion API source in Data Cloud through the Data 360 Connect REST API, called with the
# Salesforce CLI's own org login (sf api request rest), one step at a time (D-58). Every step except "show" writes
# to the org, so it runs only after the owner's yes.
#
#   tools/ingestion-api-setup.sh show                  # read-only: connections, data stream, mapping, endpoints
#   tools/ingestion-api-setup.sh connection            # POST /ssot/connections            (01-connection.json)
#   tools/ingestion-api-setup.sh schema-test           # POST .../schema/actions/test      (02-schema.json, writes nothing)
#   tools/ingestion-api-setup.sh schema                # PUT  .../schema                   (02-schema.json)
#   tools/ingestion-api-setup.sh stream [file]         # POST /ssot/data-streams           (03-data-stream.json)
#   tools/ingestion-api-setup.sh mapping [file]        # POST /ssot/data-model-object-mappings (04-mapping.json)
#
# The connection carries two objects: erp_stock_level (the default) and erp_contact (identity resolution, D-83).
# For the contacts give OBJECT=erp_contact and the files, for example:
#   OBJECT=erp_contact tools/ingestion-api-setup.sh stream 05-data-stream-contact.json
#   OBJECT=erp_contact tools/ingestion-api-setup.sh mapping 06-mapping-contact-individual.json
#
# Options: TARGET_ORG (default agentforce-dev), API_VERSION (default 68.0), OBJECT (default erp_stock_level).
set -euo pipefail
cd "$(dirname "$0")/.."

ORG="${TARGET_ORG:-agentforce-dev}"
BASE="/services/data/v${API_VERSION:-68.0}/ssot"
DIR=data/data-cloud/ingestion-api
# Data Cloud appends a UUID to the name sent in 01-connection.json, so the connection is found by its label.
CONNECTION_LABEL="ERP Stock Feed"
OBJECT="${OBJECT:-erp_stock_level}"

# sf prints update warnings before the JSON body; keep only the body.
call() { sf api request rest "$@" -o "$ORG" 2>/dev/null | sed -n '/^[{[]/,$p'; }

# Prints the id or the generated name of the connection: connection_field id | connection_field name
connection_field() {
    call "$BASE/connections?connectorType=IngestApi" |
        node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const c=(JSON.parse(s).connections||[]).find(x=>x.label===process.argv[1]);if(!c){console.error("No connection labelled "+process.argv[1]+"; run the connection step first.");process.exit(2)}console.log(c[process.argv[2]])})' "$CONNECTION_LABEL" "$1"
}

# Prints the generated name of the data stream of $OBJECT, or of its DLO: stream_field name | stream_field dlo
stream_field() {
    call "$BASE/data-streams?connectionName=$(connection_field name)" |
        node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const d=(JSON.parse(s).dataStreams||[]).find(x=>x.name.includes("_"+process.argv[2]));if(!d){console.error("No data stream for "+process.argv[2]+" yet; run the stream step first.");process.exit(2)}console.log(process.argv[1]==="dlo"?d.dataLakeObjectInfo.name:d.name)})' "$1" "$OBJECT"
}

# A mapping body (default 04-mapping.json) with the DLO's generated name as the source.
mapping_body() {
    local dlo; dlo=$(stream_field dlo)
    node -e 'const b=JSON.parse(require("fs").readFileSync(process.argv[1]));b.sourceEntityDeveloperName=process.argv[2];console.log(JSON.stringify(b))' "$DIR/${1:-04-mapping.json}" "$dlo"
}

# A data stream body (default 03-data-stream.json) with the connection's generated name in connectorDetails.name.
stream_body() {
    local name; name=$(connection_field name)
    node -e 'const b=JSON.parse(require("fs").readFileSync(process.argv[1]));b.connectorInfo.connectorDetails.name=process.argv[2];console.log(JSON.stringify(b))' "$DIR/${1:-03-data-stream.json}" "$name"
}

case "${1:-}" in
    show)
        echo "== Ingestion API connections"; call "$BASE/connections?connectorType=IngestApi"
        if id=$(connection_field id 2>/dev/null); then
            echo "== Schema"; call "$BASE/connections/$id/schema"
            echo "== Endpoints (OpenAPI YAML)"; sf api request rest "$BASE/connections/$id/endpoints" -o "$ORG" 2>/dev/null | grep -v "Warning:"
        fi
        if stream=$(stream_field name 2>/dev/null); then echo "== Data stream"; call "$BASE/data-streams/$stream?includeMappings=true"; fi
        ;;
    connection) call "$BASE/connections" -X POST -b "@$DIR/01-connection.json" ;;
    schema-test) call "$BASE/connections/$(connection_field id)/schema/actions/test" -X POST -b "@$DIR/02-schema.json" ;;
    schema) call "$BASE/connections/$(connection_field id)/schema" -X PUT -b "@$DIR/02-schema.json" ;;
    stream)
        body=$(mktemp); trap 'rm -f "$body"' EXIT
        stream_body "${2:-}" > "$body"
        call "$BASE/data-streams" -X POST -b "@$body"
        ;;
    mapping)
        body=$(mktemp); trap 'rm -f "$body"' EXIT
        mapping_body "${2:-}" > "$body"
        call "$BASE/data-model-object-mappings?dataspace=default" -X POST -b "@$body"
        ;;
    *) sed -n '2,15p' "$0"; exit 2 ;;
esac
