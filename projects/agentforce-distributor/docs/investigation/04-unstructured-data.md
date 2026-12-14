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

## The same documents as pieces

- An unstructured DLO from uploaded files: `POST /ssot/data-streams` with DLO category `Directory_Table`,
  `advancedAttributes.objectType = UNSTRUCTURED_DATA`, `driveLibraryId = fileUploads$dc_file_upload`, an
  `importDirectory` and `fileName` pattern (`*.pdf`), refresh `TOTAL_REPLACE` with frequency `None`; with
  `dataModelObjectConfig` the call creates the unstructured DMO and its mapping too.
- The files must already be in that Data Cloud drive. The Connect API spec has no endpoint that uploads them; the
  upload is a UI step (Data Cloud file upload), after which the rest runs through the CLI.
- Then `POST /ssot/search-index` (chunking and embedding settings) and `POST /ssot/machine-learning/retrievers`.

## Sources

- Data 360 Connect API spec, `cdp-connect-api-Swagger.yaml` (paths `/ssot/data-streams`, `/ssot/search-index`,
  `/ssot/machine-learning/retrievers`, `/ssot/knowledge-space/*`)
- Agentforce Developer Guide: File Library Example (ADL API, Beta)
- Salesforce Help: Setting Up Data Libraries; Use Uploaded Files; Data 360 Limits and Guidelines; Search Index
  Reference; Agentforce: Setup & Troubleshoot Agentforce Data Libraries & Answer Question with Knowledge
