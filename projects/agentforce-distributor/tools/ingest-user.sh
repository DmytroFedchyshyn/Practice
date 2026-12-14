#!/usr/bin/env bash
# Creates the ERP feed's integration user from config/ingest-user-def.json (API only, Salesforce Integration licence,
# permission set licences API Integration and Data Cloud, permission set Distributor_ERP_Ingest). The username is read from INGEST_USER in the environment or .env, so it never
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
        # sf org create user works only with scratch orgs, so the user and its permission set assignment are created
        # as records. The values come from config/ingest-user-def.json.
        org="${TARGET_ORG:-agentforce-dev}"
        q() { sf data query -o "$org" -q "$1" --json 2>/dev/null | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const r=JSON.parse(s).result.records;if(!r.length){console.error("Not found");process.exit(2)}console.log(r[0].Id)})'; }
        field() { node -e 'console.log(JSON.parse(require("fs").readFileSync("config/ingest-user-def.json"))[process.argv[1]])' "$1"; }
        profile=$(q "SELECT Id FROM Profile WHERE Name = '$(field profileName)'")
        sf data create record -o "$org" -s User -v "Username='$user' LastName='$(field LastName)' FirstName='$(field FirstName)' Alias=$(field Alias) Email=$(field Email) ProfileId=$profile TimeZoneSidKey=$(field TimeZoneSidKey) LocaleSidKey=$(field LocaleSidKey) LanguageLocaleKey=$(field LanguageLocaleKey) EmailEncodingKey=$(field EmailEncodingKey)" >/dev/null
        userId=$(q "SELECT Id FROM User WHERE Username = '$user'")
        # Licences first: the Data Cloud permissions in the permission set need the Data Cloud licence.
        for psl in $(node -e 'console.log((JSON.parse(require("fs").readFileSync("config/ingest-user-def.json")).permissionSetLicenses||[]).join(" "))'); do
            sf data create record -o "$org" -s PermissionSetLicenseAssign -v "AssigneeId=$userId PermissionSetLicenseId=$(q "SELECT Id FROM PermissionSetLicense WHERE DeveloperName = '$psl'")" >/dev/null
        done
        for permset in $(node -e 'console.log(JSON.parse(require("fs").readFileSync("config/ingest-user-def.json")).permsets.join(" "))'); do
            sf data create record -o "$org" -s PermissionSetAssignment -v "AssigneeId=$userId PermissionSetId=$(q "SELECT Id FROM PermissionSet WHERE Name = '$permset'")" >/dev/null
        done
        echo "Created the integration user with: $(node -e 'console.log(JSON.parse(require("fs").readFileSync("config/ingest-user-def.json")).permsets.join(", "))')"
        ;;
    *) sed -n '2,6p' "$0"; exit 2 ;;
esac
