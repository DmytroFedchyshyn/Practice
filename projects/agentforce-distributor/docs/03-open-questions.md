# Open questions and risks

**Internal · Agentforce Distributor**
**Status:** living register, from the kit's template (`templates/open-questions.md`). **Checked against the
evidence on** 2026-11-24: the Salesforce documentation linked in each row and the project's own tests.

**How to read it.** One row per question; the ID never changes. Never fill an unknown with a plausible guess:
it goes here with an owner. A question that closes moves to *Closed*, with its answer and source.

## Open

| ID | Question | Owner | Raised | Detail |
|---|---|---|---|---|

| OQ-8 | Why the documents action finds nothing for a partner user | Developer (this project) | 2026-12-20 | `answer_from_terms` (prompt template `Answer_From_Documents` over the `Distributor Files` retriever) answers "the documents do not answer" for Olena, with Prompt Template User and the Einstein Prompt Templates licence, and also with read access to the `Distributor Documents` account; the same question works for the agent user. To find: what search-index retrieval checks for an external user ([research](investigation/11-portal.md#the-agent-on-the-portal-oq-7-at-run-time)) |

## Closed

| ID | Question | Answer | Closed |
|---|---|---|---|
| OQ-7 | Can a partner user run the agent's Data Cloud reads and ERP callouts | Yes, tested on the portal on 2026-12-20 as Olena Hrytsenko, with her Apex logs: Get Site Partner, Get Partner Profile, Get Partner Orders, Check Product Stock (Data Cloud SQL) and Get Credit Position (callout to `Distributor_ERP`) all ran as her. The licence needs one extra: `AccessGeniePlatform` from the Data Cloud permission set licence (D-90). Not yet: the documents action, see OQ-8 ([research](investigation/11-portal.md#the-agent-on-the-portal-oq-7-at-run-time)) | 2026-12-20 |
| OQ-1 | Agent identity on the site | A Service agent on an Experience Cloud site runs as the logged-in site user when it is deployed through Enhanced Chat v1 or v2 with **credential-based** user verification, on any template with the Embedded Messaging component; the Aura-only list belongs to token-based verification, which does not tell the agent the user is verified ([research](investigation/11-portal.md)) | 2026-12-20 |
| OQ-2 | Record collections as Flow action outputs | Yes: `List_Return_Requests` returns `returnRequests` as `list[object]` with `complex_data_type_name: "lightning__recordInfoType"`, and the agent read the records in the live test (2026-11-25) | 2026-11-25 |
| OQ-3 | Prompt template action target | `generatePromptResponse://Explain_Return_Request`, with inputs `"Input:requestNumber"` and `"Input:accountId"` and the output `promptResponse`, works in the live test (2026-11-25) | 2026-11-25 |
| OQ-4 | The technical design | Not needed: the practice profile does not ask for one (D-43); the build plan and the decisions log describe the build | 2026-11-24 |
| OQ-5 | Does the agent keep the prompt template for document questions, or call the retriever directly | The template stays (D-63) | 2026-12-16 |
| OQ-6 | How the calculated insights get recalculated | Scheduled Apex `RefreshCalculatedInsightsJob`, hourly, calls `ConnectApi.CdpCalculatedInsight.runCalculatedInsight`; the first scheduled run recalculated `ERP_Stock_By_Product__cio` ([research](investigation/05-calculated-insights.md)) | 2026-12-18 |
