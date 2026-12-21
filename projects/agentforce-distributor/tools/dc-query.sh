#!/usr/bin/env bash
# Runs one Data Cloud SQL query as the CLI's user and prints the rows as a table. Used throughout phases 3 and 4 to
# compare a DMO or an insight with the CRM, and to check a policy (an object the user may not read "does not exist").
#
#   tools/dc-query.sh "SELECT product_code__c, available__c FROM ERP_Stock_By_Product__cio" [target org]
#
# Read-only: POST /ssot/query-sql (Data 360 Connect API).
set -euo pipefail
[[ $# -ge 1 ]] || { echo "usage: tools/dc-query.sh \"<sql>\" [target org]" >&2; exit 2; }
SQL=$1
ORG=${2:-agentforce-dev}
BODY=$(mktemp)
trap 'rm -f "$BODY"' EXIT
python3 -c 'import json,sys;json.dump({"sql":sys.argv[1]},open(sys.argv[2],"w"))' "$SQL" "$BODY"

sf api request rest "/services/data/v68.0/ssot/query-sql" --method POST --body "@$BODY" -o "$ORG" 2>/dev/null |
    python3 -c '
import json, sys
text = sys.stdin.read()
start = min([i for i in (text.find("{"), text.find("[")) if i >= 0] or [0])
data = json.loads(text[start:])
if isinstance(data, list) or "data" not in data:
    print(json.dumps(data, indent=2)[:2000]); sys.exit(1)
cols = [c["name"] for c in data["metadata"]]
rows = [[str(v) for v in (r if isinstance(r, list) else r.get("row", r))] for r in data["data"]]
width = [max([len(c)] + [len(r[i]) for r in rows]) for i, c in enumerate(cols)]
print("  ".join(c.ljust(w) for c, w in zip(cols, width)))
for r in rows:
    print("  ".join(v.ljust(w) for v, w in zip(r, width)))
print(f"({len(rows)} rows)")
'
