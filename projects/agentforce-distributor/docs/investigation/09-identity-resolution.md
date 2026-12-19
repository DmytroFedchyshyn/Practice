# Identity resolution

Research for D-83, 2026-12-19.

## What the org had

- No identity resolution ruleset. Developer Edition allows **2 rulesets per org** and never runs them on a schedule:
  every run is started by hand (Run Ruleset) (Developer Edition Limits and Guidelines for Data 360).
- `Contact_Home`, the CRM Contact stream, existed with its mappings to Individual (21 fields), Contact Point Email
  and Contact Point Phone, but `INACTIVE` and never run, so Individual was empty. Contact Point Phone held the 4
  account phones of `Account_Home`.
- CRM: 6 contacts, two per partner, with e-mail and no phone.

## Second source: ERP contacts

- Object `erp_contact` added to the ERP connection's schema (`02-schema.json`; `schema-test` first, then `PUT`):
  `contact_key` (primary key), `partner_code`, `first_name`, `last_name`, `job_title`, `email`, `phone`,
  `updated_at`. The connection keeps its label "ERP Stock Feed" although it now carries contacts too.
- Stream from `05-data-stream-contact.json`, category **Profile**, modified field `updated_at`; Data Cloud appended a
  suffix to its name. Mappings `06`–`08`: `contact_key` is the Individual's Id, Party Id and external record Id, and the
  Id and Party Id of both contact points, as the CRM mapping does with the contact Id.
- `tools/ingestion-api-setup.sh` and `tools/ingest-erp-stock.sh` take `OBJECT=erp_contact`.
- **The first send was lost:** rows sent about two minutes after the stream was created, while its mappings were
  still `CREATING`, were accepted (202) and never reached the DLO; after 9 minutes it was empty. The same payload sent
  again reached the DLO and the DMOs within 4 minutes: 8 Individuals, 8 e-mails, 12 phones with the account phones.
  Wait until a new stream and its mappings are ready before the first send.

## The invented ERP export (`erp-contacts-2026-12-19.json`)

| ERP contact | Against the CRM | Expected |
|---|---|---|
| Olena Hrytsenko | e-mail in another case | merged |
| Taras Melnyk | same e-mail | merged |
| Petro and Halyna Shevchuk | one office mailbox and phone, one surname | **not** merged: over-matching test |
| Irina Savchuk | Iryna in the CRM, e-mail in capitals | merged by normalized e-mail and fuzzy first name |
| Andrii Bondar | another e-mail, no phone in the CRM | stays apart: the data, not the rules |
| Sofia Kovalenko | Sofiia in the CRM, same e-mail | merged |
| Oksana Lysenko | not in the CRM | a profile of her own |

6 CRM and 8 ERP records should give **10 unified profiles**.

## Activating `Contact_Home`

- `POST /ssot/data-streams/Contact_Home/actions/run` answered "Data Stream status must be ACTIVE";
  `PATCH /ssot/data-streams/Contact_Home` with `isEnabled` answered "Unrecognized field". Activation is a UI step:
  Data Streams page, select the inactive stream, **Activate** (Salesforce Help, Activate Data Stream Sync for Data 360).
  A known issue says the Activate button can be missing for streams created by Easy Setup.
- Done 2026-12-19 in the UI (Data Cloud → Data Streams, tick `Contact_Home`, **Activate**). A dialog "Activate 1 data
  stream" ran a permission check for CRM streams, showed `Contact_Home` as Ready, and needed a second **Activate**.
  The stream then read `ACTIVE`; `.../actions/run` queued it, it stayed `PENDING` about 3 minutes and ended `SUCCESS`.
- **Before the ruleset:** 14 Individuals (6 `Contact`, 8 ERP), 14 Contact Point Emails, 18 Contact Point Phones (8
  ERP, 4 account phones, and 6 for the CRM contacts, whose phone fields are empty).

## Ruleset `Partner People` (2026-12-19)

- Created in the UI (Data Cloud → Identity Resolution → New → Create New Ruleset): data space `default`, primary
  object Individual, ruleset ID `PPL1`. Its output objects are `UnifiedssotIndividualPpl1__dlm` and the unified link
  and contact point objects with the same suffix. "Run jobs automatically" is on, which Developer Edition ignores.
  `GET /ssot/identity-resolutions/{id}` gives the whole configuration, kept without ids in
  `data/data-cloud/identity-resolution-partner-people.json`.
- **Match rules:** the default rules "Fuzzy Name and Normalized Email" (first name fuzzy Medium Precision, last name
  exact, e-mail exact normalized) and "Fuzzy Name and Normalized Phone" (the same with the phone). The default phone
  rule compares `ssot__FormattedE164PhoneNumber__c`, which neither the CRM nor the ERP mapping filled at first, so it
  could not match anything (see "Making the phone rule work" below).
- **Reconciliation:** first and last name by Source Priority, `Contact_Home` before the ERP; everything else Last
  Updated, the default.
- **Runs:** publishing started a job by itself. It took about 25 minutes and was already running when the
  reconciliation was saved, so the unified Savchuk profile took the ERP's "Irina". A second run (Run Ruleset, about 10
  minutes) gave "Iryna" from the CRM: reconciliation saved during a run applies from the next run.
- **Result, 14 source records → 11 unified profiles (21 %):**

  | Expected | Result |
  |---|---|
  | Olena, Taras: merged | merged |
  | Iryna / Irina Savchuk: merged | merged, name from the CRM after the second run |
  | Petro and Halyna Shevchuk: apart | apart: the fuzzy first name kept the shared mailbox from merging them |
  | Andrii Bondar: apart | apart |
  | Sofiia / Sofia Kovalenko: merged | **apart**: fuzzy Medium Precision does not take "Sofia" for "Sofiia", although it takes "Irina" for "Iryna" |
  | Maksym, Oksana: their own | their own |

- **Decision on Sofiia / Sofia (owner):** left apart, match rules unchanged. Lowering the first name to fuzzy Low
  Precision would most likely merge them, but a looser name also makes a wrong merge of two people with one shared
  mailbox more likely; for B2B contacts a duplicate profile is the cheaper mistake. Recorded as a known limit in D-83.

## Making the phone rule work

- **Before:** CRM contacts had no phone at all (the seed did not set `Contact.Phone`), and both mappings wrote the
  phone only to `TelephoneNumber`. So the phone rule had nothing to compare, and even with E.164 filled it could only
  have compared ERP records with each other.
- **Change (2026-12-19):** `SeedData` gives every demo contact a phone, the same as the ERP's, except Andrii Bondar's,
  written `0161 496 0202` without the country code to test normalization. In the UI (Data Stream → Data Mapping →
  Review) the phone was mapped a second time, to **Formatted E164 Phone Number**: `Phone` in `Contact_Home` and `phone`
  in `erp_contact` (body `08` updated). One source field may feed several DMO fields; `Contact_Home` already mapped
  `Phone` to `TelephoneNumber` and `ForBusinessUse`. Then `Contact_Home` was run and the 8 ERP contacts resent.
- **Data Cloud copies the value as it is:** `FormattedE164PhoneNumber` held `+44 161 496 0202`, spaces included; the
  mapping does not turn a number into E.164.
- **Run 1, Andrii `0161 496 0202` in the CRM, `+44 161 496 0202` in the ERP:** still 11 profiles, Andrii apart.
- **Run 2, control:** Andrii's CRM phone set by hand to `+44 161 496 0202` (`sf data update record`), `Contact_Home`
  run, Run Ruleset again (started with `POST /ssot/identity-resolutions/{record id}/actions/run-now`; the ruleset ID
  `PPL1` is refused with ITEM_NOT_FOUND). Result: **10 profiles**, Andrii's CRM and ERP records merged although their
  e-mails differ.
- **Conclusion:** the phone rule works once E.164 is mapped, and "exact normalized" ignores spaces, but it does not add
  a missing country code: `0161 496 0202` and `+44 161 496 0202` are different numbers to it. A source with national
  numbers needs them turned into E.164 before Data Cloud (in the source or a data transform). Each run took about 20
  minutes.
- `SeedData` was then changed to write Andrii's full number, so a new seed keeps the merge.

## Sources

- Salesforce Help: Developer Edition Limits and Guidelines for Data 360; Activate Data Stream Sync for Data 360;
  Create a Salesforce CRM Data Stream
- Salesforce Data Cloud UI: New Ruleset wizard, Add Match Rules (default rules), Update Reconciliation Rule
- Trailhead: Explore Data Cloud Core Functionality, Unify Your Data (maps Phone to Formatted E164 Phone Number);
  Select Identity Resolution Match Rules (normalized matching for e-mail, phone and address)
- Knowledge base: `salesforce/sf-data-360-identity-resolution.md`, `salesforce/sf-data-360-data-model.md`
