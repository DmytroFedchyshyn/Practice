#!/usr/bin/env bash
# Agent tests (D-86): fills specs/Partner_Service_Agent-testSpec.template.yaml with the active agent version, Olena
# Hrytsenko's contact and account, and today's delivery calendar (the gateway's own function, so the format is the
# same) and the days it gives; then creates or overwrites the test in the org and runs it. Writes to the org: the test
# definition, and a test run whose actions are live (orders are only priced, nothing is placed).
#
#   tools/agent-tests.sh                # render, create or overwrite, run; results also in reports/agent-tests/
#   tools/agent-tests.sh --render-only  # only write the filled spec to reports/agent-tests/, to read it
set -euo pipefail
cd "$(dirname "$0")/.."

ORG=agentforce-dev
AGENT=Partner_Service_Agent
TEST=Partner_Service_Agent_Tests
TEMPLATE=specs/$AGENT-testSpec.template.yaml
OUT=reports/agent-tests
SPEC=$OUT/$AGENT-testSpec.yaml
mkdir -p "$OUT"

query() { sf data query -o "$ORG" -q "$1" --json | jq -r "$2"; }

version=$(query "SELECT VersionNumber FROM BotVersion WHERE BotDefinition.DeveloperName = '$AGENT' AND Status = 'Active'" '.result.records[0].VersionNumber')
read -r contact account < <(query "SELECT Id, AccountId FROM Contact WHERE Email = 'olena.hrytsenko@borealis.example.com'" '.result.records[0] | "\(.Id) \(.AccountId)"')
[[ "$version" =~ ^[0-9]+$ && -n "$contact" && -n "$account" ]] || { echo "No active $AGENT version or no test contact." >&2; exit 1; }

# Today's calendar from the gateway, and the days the tests name: Tuesday of next week, and the first Thursday and
# Friday after today, as DD.MM.YYYY (UTC, like the calendar and the ERP).
days=$(cd messenger-gateway && npx tsx -e '
import { deliveryCalendar } from "./lambda/core/rules";
const now = new Date();
const today = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate());
const dayOf = (offset: number) => new Date(today + offset * 86_400_000);
const show = (d: Date) => d.toISOString().slice(0, 10).split("-").reverse().join(".");
const firstAfterToday = (weekday: number) => { for (let i = 1; i <= 7; i++) if (dayOf(i).getUTCDay() === weekday) return dayOf(i); return dayOf(0); };
const nextMonday = (7 - new Date(today).getUTCDay()) % 7 + 1;
console.log(JSON.stringify({
    DELIVERY_CALENDAR: deliveryCalendar(now),
    NEXT_WEEK_TUESDAY: show(dayOf(nextMonday + 1)),
    NEXT_THURSDAY: show(firstAfterToday(4)),
    NEXT_FRIDAY: show(firstAfterToday(5))
}));')

AGENT_VERSION=$version PARTNER_CONTACT_ID=$contact PARTNER_ACCOUNT_ID=$account DAYS=$days \
    python3 -c '
import json, os, re, sys
values = {"AGENT_VERSION": os.environ["AGENT_VERSION"], "PARTNER_CONTACT_ID": os.environ["PARTNER_CONTACT_ID"],
          "PARTNER_ACCOUNT_ID": os.environ["PARTNER_ACCOUNT_ID"], **json.loads(os.environ["DAYS"])}
text = open(sys.argv[1], encoding="utf-8").read()
missing = sorted(set(re.findall(r"\{\{(\w+)\}\}", text)) - set(values))
if missing:
    sys.exit("Unknown placeholders: " + ", ".join(missing))
open(sys.argv[2], "w", encoding="utf-8").write(re.sub(r"\{\{(\w+)\}\}", lambda m: values[m.group(1)], text))
' "$TEMPLATE" "$SPEC"
echo "Spec for $AGENT v$version written to $SPEC."
[[ "${1:-}" == "--render-only" ]] && exit 0

sf agent test create -o "$ORG" --spec "$SPEC" --api-name "$TEST" --test-runner testing-center --force-overwrite
# The CLI also writes the test's metadata to force-app/main/default with the org's IDs in it: not for the repository.
rm -rf force-app/main
job=$(sf agent test run -o "$ORG" --api-name "$TEST" --test-runner testing-center --wait 30 --json | jq -r '.result.runId // .result.jobId // empty')
[[ -n "$job" ]] || { echo "The test run gave no job id." >&2; exit 1; }
sf agent test results -o "$ORG" --job-id "$job" --result-format human --output-dir "$OUT" | tail -8
sf agent test results -o "$ORG" --job-id "$job" --json > "$OUT/test-result-$job.json"

# What Testing Center cannot check: the first answer of a session greets by first name (D-79, D-85). The results hold
# no history, so the first answers are the test cases without conversationHistory in the spec, in the same order.
python3 - "$SPEC" "$OUT/test-result-$job.json" <<'PY'
import json, re, sys
chunks = open(sys.argv[1], encoding="utf-8").read().split("\n  - utterance: ")
cases = chunks[1:]
first = {i + 1 for i, case in enumerate(cases) if "conversationHistory:" not in case}
# A "# mustNotCall: <action>" comment sits just above its test case, so at the end of the chunk before it.
must_not = {i + 1: re.findall(r"# mustNotCall: (\w+)", chunks[i].split("\n  - ")[-1] if i else chunks[0].split("testCases:")[-1]) for i in range(len(cases))}
results = json.load(open(sys.argv[2], encoding="utf-8"))["result"]["testCases"]
failed = 0
for case in results:
    expectations = [r for r in case["testResults"] if r.get("result") in ("PASS", "FAILURE")]
    failures = [r["name"] for r in expectations if r["result"] == "FAILURE"]
    answer = (case.get("generatedData") or {}).get("outcome") or ""
    if case["testNumber"] in first and not re.match(r"\s*Олено\b", answer):
        failures.append("greeting")
    called = str((case.get("generatedData") or {}).get("actionsSequence") or "")
    failures += [f"called {action}" for action in must_not.get(case["testNumber"], []) if action in called]
    if failures:
        failed += 1
        print(f"FAIL #{case['testNumber']} {case['inputs']['utterance'][:60]!r}: {', '.join(failures)} | {answer[:80]!r}")
print(f"{len(results) - failed} of {len(results)} test cases pass, with the greeting and the actions that must not run.")
sys.exit(1 if failed else 0)
PY
