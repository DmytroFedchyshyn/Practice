#!/usr/bin/env bash
# Asks the prompt template Answer_From_Documents one or more questions as the CLI's user and prints its answers. Used in
# phase 3 to compare the documents variants (D-63) without the agent around the template.
#
#   tools/ask-template.sh "What is the restocking fee for excess stock?" "Яка вага болгарки DST-1002?"
#   ORG=other-alias tools/ask-template.sh "..."
#
# Each call is one LLM generation (Developer Edition: 150 an hour). Writes nothing.
set -euo pipefail
[[ $# -ge 1 ]] || { echo "usage: tools/ask-template.sh \"<question>\"..." >&2; exit 2; }
ORG=${ORG:-agentforce-dev}
TEMPLATE=${TEMPLATE:-Answer_From_Documents}
BODY=$(mktemp)
trap 'rm -f "$BODY"' EXIT

for question in "$@"; do
    python3 -c 'import json,sys;json.dump({"inputs":[{"Input:question":sys.argv[1]}]},open(sys.argv[2],"w"))' \
        "$question" "$BODY"
    echo
    echo "Q: $question"
    sf api request rest "/services/data/v68.0/actions/custom/generatePromptResponse/$TEMPLATE" --method POST \
        --body "@$BODY" -o "$ORG" 2>/dev/null |
        python3 -c '
import json, re, sys
text = sys.stdin.read()
m = re.search(r"^[\[{]", text, re.M)
data = json.loads(text[m.start():]) if m else []
first = data[0] if data else {}
print("A:", (first.get("outputValues") or {}).get("promptResponse") or json.dumps(first)[:700])
'
done
