# Progress: phase 1 (Data 360)

Exam planned: end of March 2027 (add the date after you register).

- [x] 1.1 Why Data 360 (2026-12-16)
- [x] 1.2 Data sources and ingestion (theory 2026-12-16; practice in the org pending)
- [x] 1.3 Data modeling: DLO → DMO (theory 2026-12-16; practice pending)
- [x] 1.4 Identity resolution (theory 2026-12-16; practice pending)
- [x] 1.5 Transforms, insights, enrichments, reports (theory 2026-12-16; practice pending)
- [ ] 1.6 Segments, activations, data actions, flows
- [ ] 1.7 AI: unstructured data, search index, Agentforce
- [ ] 1.8 Setup, permissions, data spaces, governance
- [ ] 1.9 Exam preparation

## Mini-project "Kava & Co"

- [ ] Data 360 provisioned in Developer Edition (Setup Home → Get Started)
- [ ] CRM contacts imported
- [ ] Data streams: shop_customers, orders
- [ ] Mapping to DMOs (Individual, Contact Point Email/Phone, Sales Order)
- [ ] Identity resolution ruleset and unified profiles
- [ ] Calculated insight: LTV
- [ ] Segment "customers with returns"
- [ ] FAQ search index + retriever

## Weak spots

- 1.1: the four stages Connect → Harmonize → Unify → Act; use the word "grounding" for why agents need Data 360; identity resolution is non-destructive (no merge, no delete).
- 1.2: choosing the ingestion method per scenario (Web/Mobile SDK for site events; storage connector when files already sit in S3/GCS/Azure; Ingestion API streaming vs bulk); zero-copy federation (read in) vs sharing (give out); FQK = key + key qualifier, not a composite key.
- 1.3: mapping does NOT merge people (20 Individual records, 14 after identity resolution); DSO = as arrived, DLO = stored in source shape, DMO = shared model.
- 1.4: name the mechanism (reconciliation rule) before the choice; debugging zero consolidation (run finished? contact points mapped and related to Individual? data formats? rules too strict? same data space?); phone-only rule = over-matching of families/offices, not "fewer merges"; reconciliation rules never change the NUMBER of profiles (only match rules do), they only pick field values.
- 1.5: a dimension can be the customer itself ("LTV per customer per month" = 2 dimensions); streaming transform is chosen because the change is simple and per record, not only because it is fast.

## Practice tests

| Date | Source | Score | Weakest domain |
| --- | --- | --- | --- |
