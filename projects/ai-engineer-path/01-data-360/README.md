# Phase 1. Data 360 + Data 360 Consultant certification

Goal: pass the exam by the end of March 2027 and have the data of an invented shop ready in a Developer Edition org, so that an Agentforce agent can use it in phase 3.

## Exam (official guide)

60 questions (+ up to 5 unscored), 105 minutes, passing score 70%, US$200 (retake $100), no prerequisites, online or at a test centre. Guide version: Spring '26. Check the current guide before you register: [Data 360 Consultant Exam Guide](https://help.salesforce.com/s/articleView?id=005298940&type=1).

| Domain | Weight | Lessons |
| --- | --- | --- |
| Solution Positioning | 14% | 1.1 |
| Data 360 Setup and Administration | 13% | 1.8 |
| Data Source Connection and Ingestion | 18% | 1.2, 1.5 (transforms) |
| Harmonization and Unification | 17% | 1.3, 1.4 |
| Data Enhancements, Sharing, and Analysis | 18% | 1.5, 1.7 |
| Data Activations and Utilization | 20% | 1.6 |

The heaviest domains: activations (20%), ingestion and enhancements (18% each).

## Lessons

| Step | Topic | Weeks | File |
| --- | --- | --- | --- |
| 1.1 | Why Data 360 | 1 | [lessons/1.1-why-data-360.md](lessons/1.1-why-data-360.md) |
| 1.2 | Data sources and ingestion | 2–3 | [lessons/1.2-ingestion.md](lessons/1.2-ingestion.md) |
| 1.3 | Data modeling: DLO → DMO | 3–4 | [lessons/1.3-data-modeling.md](lessons/1.3-data-modeling.md) |
| 1.4 | Identity resolution | 5 | [lessons/1.4-identity-resolution.md](lessons/1.4-identity-resolution.md) |
| 1.5 | Transforms, insights, enrichments, reports | 6–7 | [lessons/1.5-transforms-insights.md](lessons/1.5-transforms-insights.md) |
| 1.6 | Segments, activations, data actions, flows | 8–9 | [lessons/1.6-segments-activations.md](lessons/1.6-segments-activations.md) |
| 1.7 | AI: unstructured data, search index, Agentforce | 10 | [lessons/1.7-ai-and-unstructured.md](lessons/1.7-ai-and-unstructured.md) |
| 1.8 | Setup, permissions, data spaces, governance | 11 | [lessons/1.8-setup-governance.md](lessons/1.8-setup-governance.md) |
| 1.9 | Exam preparation | 12–13 | [lessons/1.9-exam-prep.md](lessons/1.9-exam-prep.md) |

Also: [glossary.md](glossary.md) (terms), [progress.md](progress.md) (tracker).

## Phase mini-project

"Kava & Co", an invented coffee equipment shop. Data is in [practice-data/](practice-data/README.md):

1. `crm_contacts.csv` is imported into Contacts (the "CRM").
2. `shop_customers.csv` and `orders.csv` are loaded as separate sources (the "online shop").
3. Some people exist in both systems with different spellings: identity resolution must merge them into one profile.
4. `faq/` holds documents for the search index, so the agent can answer from them later.

Each lesson adds one layer. At the end you have: unified profiles, an LTV insight, a "customers with returns" segment and an FAQ search index.

## Official trail

[Prepare for your Salesforce Data 360 Consultant Certification](https://trailhead.salesforce.com/content/learn/trails/prepare-for-your-salesforce-data-360-consultant-exam) (~14 hours). Its modules are listed per lesson under "Official materials".
