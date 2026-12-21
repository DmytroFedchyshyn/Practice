#!/usr/bin/env bash
# Shows, for each partner user, how many records of each partner account they can read: the account, its orders,
# return requests and contacts. Each partner user should read all of their own account and none of the others (phase 4,
# D-97). Reads UserRecordAccess; writes nothing.
#
#   tools/check-partner-isolation.sh [target org]
#
# The partner usernames come from PARTNER_USER and PARTNER_USER_2 in .env and are not printed.
set -euo pipefail
cd "$(dirname "$0")/.."
ORG=${1:-agentforce-dev}
USERS=$(grep -E '^PARTNER_USER(_2)?=' .env | cut -d= -f2-)
[[ -n "$USERS" ]] || { echo "Set PARTNER_USER and PARTNER_USER_2 in .env." >&2; exit 2; }

ORG="$ORG" USERS="$USERS" python3 - <<'EOF'
import json, os, subprocess

ORG = os.environ["ORG"]

def q(soql):
    out = subprocess.run(["sf", "data", "query", "-o", ORG, "-q", soql, "--json"],
                         capture_output=True, text=True).stdout
    return json.loads(out)["result"]["records"]

accounts = q("SELECT Id, Name FROM Account WHERE IsPartner = true OR Name IN "
             "('Borealis Hardware', 'Kestrel Supply Co', 'Marlow and Finch Trading') ORDER BY Name")
groups = {}
for a in accounts:
    short = a["Name"].split()[0]
    groups[f"{short} account"] = [a["Id"]]
    groups[f"{short} orders"] = [r["Id"] for r in q(f"SELECT Id FROM Order WHERE AccountId = '{a['Id']}' LIMIT 200")]
    groups[f"{short} returns"] = [r["Id"] for r in q(f"SELECT Id FROM Return_Request__c WHERE Account__c = '{a['Id']}' LIMIT 200")]
    groups[f"{short} contacts"] = [r["Id"] for r in q(f"SELECT Id FROM Contact WHERE AccountId = '{a['Id']}' LIMIT 200")]

for username in os.environ["USERS"].split():
    user = q(f"SELECT Id, Name, Contact.Account.Name FROM User WHERE Username = '{username}'")[0]
    print(f"{user['Name']} ({user['Contact']['Account']['Name']})")
    for label, ids in groups.items():
        if not ids:
            print(f"   {label}: none")
            continue
        seen = 0
        for i in range(0, len(ids), 200):
            chunk = "','".join(ids[i:i + 200])
            seen += sum(1 for r in q("SELECT RecordId, HasReadAccess FROM UserRecordAccess "
                                     f"WHERE UserId = '{user['Id']}' AND RecordId IN ('{chunk}')")
                        if r["HasReadAccess"])
        print(f"   {label}: {seen}/{len(ids)}")
EOF
