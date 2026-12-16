# Data 360 glossary

| Term | In plain words | Lesson |
| --- | --- | --- |
| Data 360 | Formerly Data Cloud. A platform that brings customer data from every system into one profile | 1.1 |
| Credits | The consumption "currency": every operation spends credits | 1.1 |
| Data stream | A "pipe" from a source into the data lake | 1.2 |
| Connector | A ready-made link to a source (CRM, S3, Snowflake, Ingestion API) | 1.2 |
| Profile / Engagement / Other | Stream categories: who the person is / what they did and when / reference data | 1.2 |
| Ingestion API | An API through which an external system pushes data itself (streaming or bulk) | 1.2 |
| Fully Qualified Key (FQK) | Key + source qualifier, so equal IDs from different systems do not collide | 1.2 |
| Zero-copy | Working with data in Snowflake/Databricks/BigQuery/Redshift without copying it | 1.2 |
| Data federation | Zero-copy inbound: Data 360 reads external tables | 1.2 |
| Data sharing | Zero-copy outbound: Data 360 exposes its data to other systems | 1.2 |
| DSO | Data Source Object: data as it arrives | 1.3 |
| DLO | Data Lake Object: stored data in the source's shape (`__dll`) | 1.3 |
| DMO | Data Model Object: the harmonized model (`__dlm`) | 1.3 |
| Customer 360 Data Model | The standard DMO schema (Individual, Contact Point, Sales Order...) | 1.3 |
| Individual | The "person" DMO, the centre of the model | 1.3 |
| Contact Point | A way to reach someone: email, phone, address | 1.3 |
| Party Identification | An external identifier (loyalty number, shop customer ID) | 1.3 |
| Identity resolution | Merging one person's records from different sources | 1.4 |
| Ruleset | A set of identity resolution rules | 1.4 |
| Match rule | "Is this the same person?" (exact, normalized, fuzzy) | 1.4 |
| Reconciliation rule | "Which value wins?" (last updated, most frequent, source priority) | 1.4 |
| Unified Individual | The merged profile of a person | 1.4 |
| Unified Link | The bridge between a unified profile and its source records | 1.4 |
| Consolidation rate | How strongly source records were merged | 1.4 |
| Data transform | Reshaping data between DLOs (batch or streaming) | 1.5 |
| Calculated insight (CI) | A scheduled SQL metric (LTV, order count) | 1.5 |
| Streaming insight | A near real-time metric over a time window | 1.5 |
| LTV (Lifetime Value) | Total a customer has spent over the whole relationship; a classic calculated insight | 1.5 |
| Measure / Dimension | The number you compute / the slice you compute it by | 1.5 |
| Enrichment | Data 360 data on a CRM record: copy fields or related lists | 1.5 |
| Segment | An audience defined by rules | 1.6 |
| Waterfall segment | Several segments with priority; a person lands in only one | 1.6 |
| Activation | Sending a segment to an external system | 1.6 |
| Activation target | Where it goes (Marketing Cloud, ad platforms, S3) | 1.6 |
| Data action | A reaction to a data change: Platform Event, webhook, Marketing Cloud | 1.6 |
| UDMO | A DMO for unstructured data (documents) | 1.7 |
| Chunk | A piece of a document used for search | 1.7 |
| Search index | An index for search: vector, hybrid, enriched | 1.7 |
| Retriever | The component that searches the index for prompts and agents | 1.7 |
| Data graph | A precomputed JSON view of a profile with its related data | 1.7 |
| Einstein Studio | Where models live: click-built predictive models, BYOM, retrievers | 1.7 |
| BYOM | Bring Your Own Model: your model from SageMaker, Vertex AI, Databricks | 1.7 |
| Data space | A logical partition of data (brand, region); DMO access goes through it | 1.8 |
| Data kit | A package of Data 360 configuration to move between orgs | 1.8 |
| Data Cloud One | Several orgs sharing one Data 360 | 1.8 |
| Consent | A customer's permission to be contacted; activations must respect it | 1.8 |
