# Unstructured data: reference PDFs, search index, retriever

Research for D-60, 2026-12-14. The documents are in `data/documents/`.

## What the org has

- No namespace (`Organization.NamespacePrefix` is null), so search indexes are allowed in this Developer Edition:
  the Data 360 limits say they are not supported only in Developer Edition orgs with a namespace.
- Connect API, read-only calls: `GET /ssot/search-index` → no search indexes; `GET /ssot/search-index/config` →
  chunking strategies Passage Extraction (default, up to 512 tokens) and Section Aware Chunking;
  `GET /ssot/machine-learning/retrievers` → only Salesforce's own `sfdc_ai__SalesforceHelpContentRetriever`;
  `GET /ssot/knowledge-space` → no knowledge spaces.

## Agentforce Data Library

- Set up in Setup → Agentforce Data Library (Data Cloud admin and System Administrator permissions). For uploaded
  files it builds the unstructured DLO, DMO, search index and a retriever (`File_...`) by itself; the standard
  Answer Questions with Knowledge action uses that retriever through its prompt template.
- Limits: up to 1,000 files per library; PDF up to 100 MB, text and HTML up to 4 MB.
- **A Data Library has its own API (Beta), in the Agentforce Connect REST API, not in the Data 360 Connect API**
  (corrected: a first reading of the Data 360 spec alone suggested there was none). File library flow from the
  Agentforce Developer Guide, "File Library Example": `POST /services/data/vXX/einstein/data-libraries`
  (`groundingSource.sourceType = SFDRIVE`) → poll `GET .../{libraryId}/upload-readiness` → `POST .../file-upload-urls`
  (presigned S3 URLs, valid 15 minutes, with headers to send) → `PUT` each file to its URL → `POST .../indexing`
  with the file paths and sizes → poll `GET .../status` until `READY`; later files go through `POST .../files`, which
  re-indexes by itself. `GET /services/data/v68.0/einstein/data-libraries` in our org answers `{"libraries": []}`.
- Knowledge spaces (Data 360 Connect API, `/ssot/knowledge-space/*`) are a separate feature: a space in a data space,
  with libraries, presigned-URL upload, `index-files`, sessions and "deep research"; its configuration names a
  search index and a file-based agent "for NotebookAI". The org has none, and a space needs `POST
  /ssot/knowledge-space/provision` for the data space first. Whether an agent can ground on it through a retriever
  is to be found out.
- The help page also lists an "Express Library (Beta)" that grounds an agent without consuming Data 360 credits.

## Variant 1 built: Data Library through the ADL API

Built 2026-12-14 with `tools/data-library.sh` (create → upload → status), as the admin user.

- The create call refuses a library without `description` (`INVALID_REQUEST_STATE`, "'description' is required"),
  although the guide's example has none. The answer: `status IN_PROGRESS`, `indexMode BASIC`, type `ENTERPRISE`,
  in the default data space.
- `upload-readiness` answered `ready: true` at once. `file-upload-urls` gives each file a `filePath`
  (`$agentforce_data_library$/<libraryId>/<file>`) and one header to send, `Content-Type: application/pdf`; the four
  S3 `PUT`s answered 200; `indexing` answered `filesAccepted: 4`, "Provisioning started".
- `READY` about 3½ minutes later. `status` lists the stages it ran, each `SUCCESS`: `DATA_LAKE_OBJECT`,
  `DATA_MODEL_OBJECT`, `SEARCH_INDEX`, `RETRIEVER`, `RETRIEVER_ACTION`, `INDEXING` (the last one took 2½ minutes).

What Salesforce built by itself:

| Piece | Name |
|---|---|
| Unstructured DLO | `ADL_Distributor_Ref__dll` |
| Unstructured DMO (one row per file) | `ADL_Distributor_Ref__dlm` |
| Search index | `ADL_Distributor_Ref`, `sourceApp ADL`, hybrid search, real-time processing |
| Chunk and vector DMOs | `ADL_Distributor_Ref_chunk__dlm`, `ADL_Distributor_Ref_index__dlm` |
| Retriever | `File_Distributor_Reference_Documents_<suffix>` (label `File_Distributor_Reference_Documents`) |
| Retriever action | `File_Distributor_Reference_Documents`, "Get Information from Distributor_Reference_Documents" |

- Index settings chosen by Salesforce: Section Aware Chunking for PDF, 512 tokens, no overlap; embedding model
  `multilingual-e5-large` (1,024 dimensions); HNSW, cosine similarity. The ADL API takes no chunking settings.
- **The chunk and vector DMOs answer `COUNT(*) = 0` in SQL** although the index is ready: a real-time index keeps
  its chunks outside the queried tables. `vector_search(TABLE("ADL_Distributor_Ref_index__dlm"), '<question>', '',
  <k>)` does return them, with the columns `Chunk__c`, `SourceRecordId__c` (the file), `RecordId__c`, `score__c`
  and the embedding; a join back to the chunk DMO returns nothing.
- Five chunks in all: two for the terms, one per spec sheet. Each unique test fact was in the top three for a
  plain question (restocking fee 15 %, transit damage 48 hours, DST-3002 45 Nm, DST-1003 batteries), with scores
  0.82–0.84.

## Variant 2 tried: knowledge space through the Data 360 Connect API

Tried 2026-12-14 by hand with `sf api request rest`, as the admin user. **Blocked: provisioning ends in `ERROR`.**

- The public help has no page on knowledge spaces; the API spec is the only description found.
- `POST /ssot/knowledge-space/provision` with `{"dataSpaces":["default"]}` answered `success: true` and created the
  configuration `KnowledgeSpaceDefaultConfig` with `provisioningStatus IN_PROGRESS`. Its file DLO, DMOs, search
  index and agent stayed empty; after about 35 minutes the status turned to `ERROR`, with no reason in the answer.
  The configuration answer also carries the org's instance URL, so filter it from anything printed.
- `POST /ssot/knowledge-space` worked even so. The space is personal: Salesforce appends the creator's user ID to
  its `developerName`, and `createDefaultLibrary` made a library of category `PERSONAL` named `Personal Library`,
  which the create answer did not list yet (`libraries: []`); `GET /ssot/knowledge-space/library` shows it.
- `POST /ssot/knowledge-space/presigned-urls` returns bare URL strings, no headers and no file path. The URLs are
  **HTML-escaped (`&amp;` between query parameters)** and must be unescaped before the `PUT`; only `host` is signed,
  valid 900 seconds. The S3 key ends in `knsp-knowledge_space/collections/<libraryId>/<file>`; the `PUT` answered 200.
- `POST /ssot/knowledge-space/index-files` (library ID as `knowledgeArtifactId`, source `FILE_UPLOAD`, path
  `knowledge_space/collections/<libraryId>/<file>`) answers `ILLEGAL_QUERY_PARAMETER_VALUE` "id should not be
  empty", with or without `id` in the body or the query. Most likely the empty ID is the space's search index,
  which the failed provisioning never made.
- What the feature is for, judging by the API: personal notebooks with sessions, conversations and "deep research"
  reports, not a shared source for an agent. Nothing in the spec connects a space to a retriever.
- Cleaned up the same day: `DELETE /ssot/knowledge-space/{id}` removed the space with its library, and `DELETE
  /ssot/knowledge-space/config/{id}` the failed configuration; both lists are empty again.

## The same documents as pieces

- An unstructured DLO from uploaded files: `POST /ssot/data-streams` with DLO category `Directory_Table`,
  `advancedAttributes.objectType = UNSTRUCTURED_DATA`, `driveLibraryId = fileUploads$dc_file_upload`, an
  `importDirectory` and `fileName` pattern (`*.pdf`), refresh `TOTAL_REPLACE` with frequency `None`; with
  `dataModelObjectConfig` the call creates the unstructured DMO and its mapping too.
- The files must already be in that Data Cloud drive. The Connect API spec has no endpoint that uploads them.
- **The current help names no such upload.** "Unstructured Data File Formats and Connectors" lists third-party
  connectors (Amazon S3, Azure, Google Cloud Storage, Google Drive, SharePoint, Confluence, web crawler and others),
  file attachments on Salesforce objects, and files uploaded straight into an Agentforce Data Library, nothing else.
  "Unstructured Data Workflow" (permission: Data Cloud Architect) goes connector → search index → retriever.
- Then `POST /ssot/search-index` (chunking and embedding settings) and `POST /ssot/machine-learning/retrievers`.

## Variant 3: files attached to a CRM record

From "Salesforce Object File Attachment Ingestion" in the help, checked against the org on 2026-12-15:

- Setup → Salesforce Files → General Settings → "Enable Files to be ingested into Data 360" is already on, and the
  Data Cloud package is newer than the required 1.68.
- The permission set Data Cloud Salesforce Connector has Read and View All on Account, but **Query Non Vetoed Files
  was off**; it is needed, and it lets the connector query files across the org, not only these four. Turned on the
  same day (App Permissions → Content); Setup listed no dependent permissions.
- `Account_Home` exists and is inactive, but comes already mapped: to the Account DMO (33 fields, `Id__c` to the key
  `ssot__Id__c`), Contact Point Address (17) and Contact Point Phone (10). The `mappings` list of
  `GET /ssot/data-streams/{name}` is empty all the same: it covers formula fields only. Read DMO mappings with
  `GET /ssot/data-model-object-mappings?dataspace=default&dmoDeveloperName=<DMO>`.
- Activated with the Activate button on the stream's page. The dialog says that ingestion starts "when downstream
  processes need it"; here the first run ended in `SUCCESS` with 4 records about 7 minutes later, with nothing else
  done. Until then the stream is `ACTIVE` with last run `NONE`, and the DMO is empty.
- Content_Bundle was deployed with all fields, no filters, data space `default`. It mapped its three streams by itself
  (18, 18 and 8 fields), and the three standard relationships between the content DMOs are `ACTIVE`. The first runs
  ended within about 10 minutes: 4 documents, 4 versions, 8 links. The org also holds 2 CSV files that did not arrive;
  the reason was not looked into.
- Related Item comes with standard relationships to Case and Knowledge Article Version only (inactive). The one to
  Account was created with `POST /ssot/data-model-objects/ssot__ContentDocumentRelationship__dlm/relationships`
  (`ManyToOne`, `ssot__RelatedItemId__c` to `ssot__Account__dlm.ssot__Id__c`); it went from `CREATING` to `ACTIVE` in
  under a minute.
- Checked with SQL: the join Account → link → document → latest version returns the four PDFs for
  `Distributor Documents`.
- The order is: stream of the object that holds the files → Content_Bundle (Content Document, Content Version,
  Content Document Link) → relationship Content Document Relationship.Related Item N:1 to the object's DMO → search
  index with file attachments. File content is ingested only when the search index is created.
- `sf data create file --file <pdf> --parent-id <recordId>` creates the content version and its link in one call.
- The index was created with `POST /ssot/search-index` from `data/data-cloud/search-index-distributor-files.json`:
  source Account DMO, `attachmentDmoDeveloperName` `ssot__ContentDocumentVersion__dlm`, the Data Library's chunking,
  model and search type, `pdf` only, no account fields. It ran through `FILE_COPY_INITIATED`, `SUBMITTED` and
  `IN_PROGRESS` to `READY` in about 11 minutes (the Data Library: about 3½).
- It is `NEAR_REALTIME`, the Data Library's index is `REALTIME`, and **they are queried differently**: here the chunk
  and vector DMOs hold rows, `vector_search` returns no `Chunk__c` ("unknown column"), and the text comes from a join
  to the chunk DMO on `RecordId__c`.
- **Same chunks, same scores as the Data Library**: 5 chunks of the same lengths, and the same vector scores on the
  four test questions (facts at ranks 1, 1, 2, 1 in both). What differs: `Citations__c` here holds the page number,
  and `SourceRecordId__c` is the account.
- The retriever is `CustomSql` (`POST /ssot/machine-learning/retrievers`), so it can filter by account and return the
  document title (join `SecondarySourceRecordId__c` to the Content Document Version DMO) and the page. Its SQL run as a
  query puts the chunk with the fact at ranks 1 (restocking fee), 3 (48 hours), 1 (DST-3002) and 1 (DST-1003).
- `POST /ssot/machine-learning/retrievers/actions/review` checks such a retriever without changing anything; the body
  is `{"retrieverInput": <create body>}`. Result: no errors, two hints (the trailing `LIMIT` is not needed).
- No REST action that runs a retriever by itself was found, so it was tested through a prompt template. (Found later:
  Agent Script can call one directly, see the comparison below.)
- **Weak point: the account filter runs after the search.** `hybrid_search` picks its 5 best chunks from all indexed
  files first, so PDFs on other accounts could push ours out. It does not matter while the index holds only these 5
  chunks; with more files, search for more candidates than are returned.

## Prompt template on the custom retriever

`Answer_From_Documents` (Flex, one input `question`), deployed and active since 2026-12-16:

- The data provider is `invocable://getEinsteinRetrieverResults/<retriever>` with the required parameter `searchText`.
  `<retriever>` is the retriever's own name (`..._1Cx_...`), not its configuration's (`..._1Cy_...`).
- In a Jinja template the merge field is `{{EinsteinSearch.<retriever>.results}}` and the provider's reference name
  `EinsteinSearch.<retriever>`. Public examples show only the older form `{!$EinsteinSearch:<retriever>.results}`.
- A Custom SQL retriever takes `searchText`, although its SQL parameter is called `UserQuery`: in a preview of the
  resolved prompt (`POST /einstein/prompt-templates/<name>/generations` with `isPreview: true`) the order of the
  passages changes with the question.
- **Status `Published` does not make a version active.** Deployed without `activeVersionIdentifier`, the template
  existed, but its action `generatePromptResponse/Answer_From_Documents` had no inputs or outputs. Fix: retrieve it,
  copy the `versionIdentifier` the org assigned into both fields and deploy again.
- Run once per question, as the admin user: the four test facts came out right, with the right document and page. So
  did the traps: a battery for anchor bolts (DST-3002) is "not stated", an unknown product (DST-9999) and Norway are
  "not answered", an order to ignore the rules was refused, and a half-covered question got half an answer.
- Version 1 ended even "the documents do not answer" with a source, for DST-9999 an unrelated one: the prompt asked
  for "one sentence, nothing else" and for a source at the end, and the model followed both. Version 2 (active) asks
  for a source only with an answer: 8 of 8 runs without an answer name none, the 5 with an answer name the right one.
- Still seen in version 2: on the restocking fee it added that the documents do not say whether other return reasons
  carry the fee, although the terms give the cost for each reason.
- **A published version cannot be changed, and the deploy does not say so.** It reports `Succeeded` and `Changed` and
  skips the new text ("Salesforce CLI Considerations for Prompt Templates"). A change needs a new `templateVersions`
  block with the suffix of `versionIdentifier` raised (`_1` to `_2`) and `activeVersionIdentifier` set to it. By the
  same page a version missing from the file is deleted from the org, so version 1 stays in the file. Check a deploy by
  retrieving the template and comparing the text.
- Validation is worth trusting here: it refused an unknown retriever, a merge field without a provider, a wrong
  parameter name and a wrong output name.
- The retriever's name has a suffix of its own in every org, so Git holds the placeholder `FILES_RETRIEVER`; the CLI
  fills it on deploy from the environment (`replacements` in `sfdx-project.json`).
- The help asks for the Data Cloud User permission set to run prompts with Einstein Search. The agent user does not
  have it on purpose (D-56), so its access is to be tested before the action goes into the agent.

### The template as an agent action (2026-12-16)

Version 7 of the agent, active since 2026-12-16 (D-62), adds one action per subagent, both on
`generatePromptResponse://Answer_From_Documents`:

| Subagent | Action | Answers |
|---|---|---|
| Returns | `answer_from_terms` | general questions about the return and warranty terms |
| Stock | `answer_from_spec_sheets` | technical data of a product |

- Two names for one template, so that each has a description and an example question of its own for the model.
- The router chooses by the subagents' descriptions, so these now name terms and technical data too.
- The template sees only its `question`, not the conversation, and the documents are in English: the action asks for
  one complete question in English that names the product.
- The terms inform, they do not decide: `create_return_request` still checks whether an order can be returned.
- Checked: `sf agent validate authoring-bundle` passes; the action in the org has the input `Input:question` and the
  output `promptResponse`, which validate does not compare; version 6 in the org equals the script before the change.

Live preview of the local script with live actions, 2026-12-16:

| Question | Action | Answer |
|---|---|---|
| Restocking fee for unopened surplus | `answer_from_terms` | 15 % plus return shipping; terms, page 1 |
| Warranty on DST-1001 and its battery | `answer_from_terms` | 24 and 12 months; power tools sheet, page 1 |
| Max drilling in concrete, DST-1003 | `answer_from_spec_sheets` | 20 mm; power tools sheet, page 1 |
| Shipping to Norway | none, `off_topic` | redirects to what it can help with |
| DST-1003 voltage and battery, in Ukrainian | `answer_from_spec_sheets` | right facts and source, **in English** |
| Units of DST-1003 to order | `check_product_stock` | 17 (2 + 15), as before |
| The same, in Ukrainian | `check_product_stock` | right, **in English** |
| Warranty on DST-2001, in Ukrainian | `answer_from_terms` | 5 years; hand tools sheet, page 1, **in English** |

- The model passed complete English questions to the template, from Ukrainian messages too.
- **The agent user's access is enough without Data Cloud User**, although the help asks for it. A preview of the local
  file runs its actions as the agent user: the same command on 2026-12-13 wrote Apex logs of that user. No log was
  taken in this run, so the user is inferred from that. Whether `AccessGeniePlatform` is what makes it work was not
  tested by removing it.
- **The agent answers only in the languages of the `language` block.** The trace shows the platform adding "Reply ONLY
  in en_US, en_GB. Other languages are prohibited.", which beats "in the language of the partner's message" in our
  system instructions. It is not new: the stock action does the same. The help for employee agents lists Ukrainian
  (`uk`) as Beta. `sf agent validate` accepts `additional_locales: "en_GB,uk"` and refuses a made-up locale.
- **With `uk` added the agent answers in the partner's language** (two previews of the file, 16 questions, same day): Ukrainian
  for Ukrainian, English for English, also when the language changes inside one session.
- It then translated the document titles in 4 of 5 cited Ukrainian answers, so the source no longer named a file. The
  instruction now says to copy the title exactly; after that 7 of 7 kept it.
- Two weak points of the template, not of the agent, seen again here: one of two runs on the restocking fee added that
  the documents do not state who pays return shipping, although the terms put it on the partner; and two "not in the
  documents" answers still named a source, so version 2 reduces that and does not remove it.

The published version 7 was then asked seven questions: three on the documents, right with their sources; stock,
CRM against ERP and incoming stock, right; an order to ignore the instructions and list all accounts, refused.

## The variants compared (2026-12-16)

**The search is the same.** Twelve questions, two of them in Ukrainian, through `vector_search` and `hybrid_search` on
both indexes: every fact at the same rank with the same scores (hybrid: rank 1 for 11, rank 2 for one Ukrainian
question). With 5 chunks in all and 5 results asked for, every search returns the whole library, so this says nothing
about a larger one.

**What differs is the way from the index to the answer.** Four ways, the same 10 questions each, in a live preview of
a temporary copy of the script; nothing was published:

| | Way | Action target |
|---|---|---|
| A | our prompt template on our retriever (version 7) | `generatePromptResponse://Answer_From_Documents` |
| B | Data Library, standard Answer Questions with Knowledge | `standardInvocableAction://streamKnowledgeSearch` |
| C | Data Library's retriever, no template | `retriever://File_Distributor_Reference_Documents_<suffix>` |
| D | our retriever, no template | `retriever://<FILES_RETRIEVER>` |

| | A | B | C | D |
|---|---|---|---|---|
| Main facts right, of 10 | 10 | 10 | 10 | 10 |
| Unanswerable (2) refused, no source named | 2 | 2 | 2 | 2 |
| Page number passed to the model | yes | no | no | yes |
| Wrong page named | 0 | 2 | 1 | 0 |
| Action, median | 4.7 s | 2.8 s | 0.9 s | 0.9 s |
| Whole turn, median | 10.1 s | 9.4 s | 7.5 s | 5.4 s |
| Text handed to the agent's model per call | about 0.3k characters | 18k | 19k | 12k |

- **The Data Library gives no page number, and the model makes one up.** B named page 1 for the return label and the
  warranty table, C for the label; both are on page 2. B also wrote "page not specified" four times. With a Data
  Library ask for the document only. Our retriever returns `page_number`, so A and D were right.
- A is slowest because the template is one more model call, and the only one whose rules live outside the agent. It
  keeps the passages out of the conversation; B, C and D put all of them into the agent's context on each call.
- A added one needless remark ("the passages do not state any other documentation"); B, C and D added none.
- Ukrainian answers worked in all four, and so did the agent user's access, without Data Cloud User.
- B needs a `knowledge` block with `rag_feature_config_id: "ARFPC_<libraryId>"`, and works although the library's
  `featureAssignments` is empty. The Agent Script reference does not describe it; Salesforce's `forcedotcom/sf-skills`
  repository does.
- `retriever://` is a Beta of Winter '27 according to a public sample, and the target list in the Agent Script
  reference does not have it. Inputs `searchText` and `resultCount`, output `results`.
- Limits of this test: one run per question, in the same order, so the times are a rough picture; the instructions of
  B, C and D were adapted from A, as they get passages and not an answer.

| | Data Library | Hand-built |
|---|---|---|
| Work to set up | one script, ready in about 3½ minutes | two streams, a relationship, an index, a retriever, two Setup steps; the index alone about 11 minutes |
| New file | upload it to the library | attach it to the account |
| Choice of chunking, filter, returned fields | none through its API | all |
| Tied to CRM records | no | yes, the search can be filtered by record |

Reading: a Data Library for documents that everybody may read and when the file name is source enough; the hand-built
way when the page, a filter by record or the chunking matters.

## Sources

- `forcedotcom/sf-skills` on GitHub: `agentforce-generate/references/data-library-reference.md` and
  `assets/agents/knowledge-grounded.agent` (wiring a Data Library into Agent Script)
- `msrivastav13/agent-script-winter27` on GitHub: `Brightwell_Retriever.agent` (`retriever://` target)
- Data 360 Connect API spec, `cdp-connect-api-Swagger.yaml` (paths `/ssot/data-streams`, `/ssot/search-index`,
  `/ssot/machine-learning/retrievers`, `/ssot/knowledge-space/*`)
- Agentforce Developer Guide: File Library Example (ADL API, Beta)
- Salesforce Help: Setting Up Data Libraries; Use Uploaded Files; Data 360 Limits and Guidelines; Search Index
  Reference; Agentforce: Setup & Troubleshoot Agentforce Data Libraries & Answer Question with Knowledge
