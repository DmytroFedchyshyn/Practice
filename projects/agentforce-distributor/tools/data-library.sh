#!/usr/bin/env bash
# Builds the Agentforce Data Library "Distributor Reference Documents" from the PDFs in data/documents through the
# Agentforce Connect REST API (ADL API, Beta), with the CLI's org login (D-60). Every step except "show" and "status"
# writes to the org: run only after the owner's yes.
#
#   tools/data-library.sh show      # read-only: the org's data libraries
#   tools/data-library.sh create    # POST einstein/data-libraries (file library, SFDRIVE)
#   tools/data-library.sh upload    # wait for upload readiness, upload every PDF to its presigned URL, start indexing
#   tools/data-library.sh status    # read-only: indexing status of the library
#
# Options: TARGET_ORG (default agentforce-dev), API_VERSION (default 68.0).
set -euo pipefail
cd "$(dirname "$0")/.."

ORG="${TARGET_ORG:-agentforce-dev}"
BASE="/services/data/v${API_VERSION:-68.0}/einstein/data-libraries"
DEV_NAME=Distributor_Reference_Documents
LABEL="Distributor Reference Documents"
DESCRIPTION="Return and warranty terms and product spec sheets of the invented distributor."
DOCS=data/documents

# sf prints update warnings before the JSON body; keep only the body.
call() { sf api request rest "$@" -o "$ORG" 2>/dev/null | sed -n '/^[{[]/,$p'; }

library_id() {
    call "$BASE" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const l=(JSON.parse(s).libraries||[]).find(x=>x.developerName===process.argv[1]);if(!l){console.error("No library "+process.argv[1]+"; run the create step first.");process.exit(2)}console.log(l.libraryId||l.id)})' "$DEV_NAME"
}

case "${1:-}" in
    show) call "$BASE" ;;
    create)
        body=$(mktemp); trap 'rm -f "$body"' EXIT
        printf '{"masterLabel":"%s","developerName":"%s","description":"%s","groundingSource":{"sourceType":"SFDRIVE"}}' \
            "$LABEL" "$DEV_NAME" "$DESCRIPTION" > "$body"
        call "$BASE" -X POST -b "@$body"
        ;;
    upload)
        id=$(library_id)
        echo "== Upload readiness (waits up to 2 minutes)"
        call "$BASE/$id/upload-readiness?waitMaxTime=120000"
        tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
        names=$(cd "$DOCS" && ls -1 *.pdf)
        node -e 'console.log(JSON.stringify({files:process.argv.slice(1).map(f=>({fileName:f}))}))' $names > "$tmp/urls-request.json"
        call "$BASE/$id/file-upload-urls" -X POST -b "@$tmp/urls-request.json" > "$tmp/urls.json"
        indexed='[]'
        for name in $names; do
            # The presigned URL, its headers and the S3 path for this file; the URL is never printed.
            node -e '
                const r=JSON.parse(require("fs").readFileSync(process.argv[1]));
                const u=(r.uploadUrls||[]).find(x=>x.fileName===process.argv[2]||(x.filePath||"").endsWith(process.argv[2]));
                if(!u){console.error("No upload URL for "+process.argv[2]+": "+JSON.stringify(r).slice(0,300));process.exit(2)}
                require("fs").writeFileSync(process.argv[3], u.uploadUrl);
                require("fs").writeFileSync(process.argv[4], Object.entries(u.headers||{}).map(([k,v])=>k+": "+v).join("\n")+"\n");
                console.log(u.filePath);' "$tmp/urls.json" "$name" "$tmp/url" "$tmp/headers" > "$tmp/path"
            headers=(); while IFS= read -r h; do [[ -n "$h" ]] && headers+=(-H "$h"); done < "$tmp/headers"
            code=$(curl -sS -o /dev/null -w '%{http_code}' -X PUT "$(cat "$tmp/url")" ${headers[@]+"${headers[@]}"} --data-binary "@$DOCS/$name")
            echo "$name: HTTP $code"
            [[ "$code" == 200 ]] || exit 1
            size=$(stat -f%z "$DOCS/$name" 2>/dev/null || stat -c%s "$DOCS/$name")
            indexed=$(node -e 'const a=JSON.parse(process.argv[1]);a.push({filePath:process.argv[2],fileSize:+process.argv[3]});console.log(JSON.stringify(a))' "$indexed" "$(cat "$tmp/path")" "$size")
        done
        echo "{\"uploadedFiles\":$indexed}" > "$tmp/index.json"
        echo "== Indexing"
        call "$BASE/$id/indexing" -X POST -b "@$tmp/index.json"
        ;;
    status) call "$BASE/$(library_id)/status" ;;
    *) sed -n '2,11p' "$0"; exit 2 ;;
esac
