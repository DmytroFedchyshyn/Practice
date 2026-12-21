#!/usr/bin/env bash
# Makes a partner portal user for an existing partner contact, the way the build's two partner users were made by
# hand (D-90): the account becomes a partner account, the contact gets a user on the profile Distributor Partner User,
# and the user gets the permission set licences and permission sets the portal and the agent need.
#
#   tools/partner-user.sh <contact e-mail> <.env variable> [target org]
#   tools/partner-user.sh iryna.savchuk@kestrel.example.com PARTNER_USER_2
#
# Writes to the org (a user, licence and permission set assignments, the account's IsPartner flag) and appends the new
# username to .env under the variable given; the username is never printed. Needs the profile, the permission sets and
# the site deployed first. The user gets no password and no welcome e-mail: sign in with Login As (see the pitfalls).
set -euo pipefail
cd "$(dirname "$0")/.."

[[ $# -ge 2 ]] || { echo "usage: tools/partner-user.sh <contact e-mail> <.env variable> [target org]" >&2; exit 2; }
EMAIL=$1
VAR=$2
ORG=${3:-agentforce-dev}
PROFILE="Distributor Partner User"
LICENCES=("Data Cloud" "Einstein Prompt Templates")
PERMSETS=(Distributor_Partner_Access Distributor_Partner_Data_Cloud)
PERMSET_LABELS=("Prompt Template User")

grep -q "^$VAR=" .env 2>/dev/null && { echo "$VAR is already in .env." >&2; exit 2; }

# One field of the first record of a query, or empty.
field() {
    sf data query -o "$ORG" -q "$1" --json 2>/dev/null |
        python3 -c "import json,sys;r=json.load(sys.stdin)['result']['records'];print(r[0]['$2'] if r else '')"
}

CONTACT=$(field "SELECT Id FROM Contact WHERE Email = '$EMAIL' LIMIT 1" Id)
[[ -n "$CONTACT" ]] || { echo "No contact with that e-mail." >&2; exit 1; }
ACCOUNT=$(field "SELECT AccountId FROM Contact WHERE Id = '$CONTACT'" AccountId)
[[ -n "$ACCOUNT" ]] || { echo "The contact has no account." >&2; exit 1; }

# A partner account's owner must have a role; the build gives the admin the role CEO.
OWNER=$(field "SELECT OwnerId FROM Account WHERE Id = '$ACCOUNT'" OwnerId)
OWNER_ROLE=$(field "SELECT UserRoleId FROM User WHERE Id = '$OWNER'" UserRoleId)
if [[ -z "$OWNER_ROLE" || "$OWNER_ROLE" == "None" ]]; then
    CEO=$(field "SELECT Id FROM UserRole WHERE DeveloperName = 'CEO'" Id)
    sf data update record -o "$ORG" -s User -i "$OWNER" -v "UserRoleId=$CEO" >/dev/null
    echo "The account owner got the role CEO."
fi

sf data update record -o "$ORG" -s Account -i "$ACCOUNT" -v "IsPartner=true" >/dev/null
echo "The account is a partner account."

PROFILE_ID=$(field "SELECT Id FROM Profile WHERE Name = '$PROFILE'" Id)
[[ -n "$PROFILE_ID" ]] || { echo "Profile '$PROFILE' is missing: deploy the build first." >&2; exit 1; }
FIRST=$(field "SELECT FirstName FROM Contact WHERE Id = '$CONTACT'" FirstName)
LAST=$(field "SELECT LastName FROM Contact WHERE Id = '$CONTACT'" LastName)
LOCAL=${EMAIL%@*}
SUFFIX=$(date +%s | tail -c 6)
USERNAME="$LOCAL.$SUFFIX@${EMAIL#*@}"
ALIAS=$(printf '%s%s' "${FIRST:0:1}" "${LAST:0:4}" | tr '[:upper:]' '[:lower:]')

sf data create record -o "$ORG" -s User -v "Username=$USERNAME Email=$EMAIL FirstName=$FIRST LastName=$LAST \
Alias=$ALIAS CommunityNickname=$LOCAL.$SUFFIX ContactId=$CONTACT ProfileId=$PROFILE_ID TimeZoneSidKey=Europe/Warsaw \
LocaleSidKey=en_US LanguageLocaleKey=en_US EmailEncodingKey=UTF-8" >/dev/null
echo "$VAR=$USERNAME" >> .env
USER_ID=$(field "SELECT Id FROM User WHERE Username = '$USERNAME'" Id)
echo "User created for $FIRST $LAST; username saved in .env as $VAR."

for licence in "${LICENCES[@]}"; do
    id=$(field "SELECT Id FROM PermissionSetLicense WHERE MasterLabel = '$licence'" Id)
    sf data create record -o "$ORG" -s PermissionSetLicenseAssign -v "AssigneeId=$USER_ID PermissionSetLicenseId=$id" >/dev/null
    echo "Licence: $licence"
done
for label in "${PERMSET_LABELS[@]}"; do
    PERMSETS+=("$(field "SELECT Name FROM PermissionSet WHERE Label = '$label'" Name)")
done
for name in "${PERMSETS[@]}"; do
    sf org assign permset -o "$ORG" --name "$name" --on-behalf-of "$USERNAME" >/dev/null
    echo "Permission set: $name"
done
