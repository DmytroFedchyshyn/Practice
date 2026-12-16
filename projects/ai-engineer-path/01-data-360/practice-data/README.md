# Practice data: "Kava & Co" shop

Invented data for the phase 1 mini-project. Prices in EUR, dates in 2026.

| File | What it is | Where it goes |
| --- | --- | --- |
| `crm_contacts.csv` | 10 contacts "from the CRM" | Import into Contacts (Data Import Wizard), then the CRM connector |
| `shop_customers.csv` | 10 "online shop" customers | Data stream, Profile, key `customer_id`, Record Modified `last_modified` |
| `orders.csv` | 24 shop orders | Data stream, Engagement, key `order_id`, event date `order_date` |
| `faq/*.md` | Shop policies (returns, shipping, warranty) | Unstructured data for the search index (lesson 1.7) |

## Who exists in both systems (identity resolution, lesson 1.4)

| CRM | Shop | Difference | Rule that should merge them |
| --- | --- | --- | --- |
| Olena Kovalenko | S-1001 | different email, phone in another format | fuzzy first name + exact last name + normalized phone (check whether normalization understands a number without the country code) |
| Andrii Melnyk | S-1002 (Andriy) | email in upper case, different phone | normalized email |
| Iryna Shevchenko | S-1003 (Shevchenko-Bondar) | different last name, same email | email; reconciliation decides the last name |
| Taras Bondarenko | S-1004 | phone with spaces | email or normalized phone |
| Maria Petrenko | S-1005 | different email; family phone | fuzzy first name + last name + phone |
| Sofiia Tkachenko | S-1006 (Sofia) | different spelling of the first name | email |

**Trap:** Maria and Oleh Petrenko share an email and a phone in the CRM. A rule on "phone only" or "email only" merges them into one person. That is over-matching.

**Expected result:** 20 source profiles (10 + 10) → **14 Unified Individuals** (6 merged + 4 CRM-only + 4 shop-only). If you get 13, Maria and Oleh were most likely merged.

## Expected values to check (lesson 1.5)

LTV = sum of orders whose status is not `returned` (`processing` counts).

| Shop customer | LTV, EUR | Returns |
| --- | --- | --- |
| S-1009 Halyna Oliinyk | 1208 | 0 |
| S-1003 Iryna Shevchenko-Bondar | 1012 | 0 |
| S-1007 Nadiia Hrytsenko | 953 | 0 |
| S-1001 Olena Kovalenko | 697 | 1 |
| S-1006 Sofia Tkachenko | 201 | 0 |
| S-1002 Andriy Melnyk | 153 | 0 |
| S-1004 Taras Bondarenko | 129 | 1 |
| S-1010 Roman Boiko | 72 | 0 |
| S-1005 Maria Petrenko | 24 | 1 |
| S-1008 Viktor Kravets | 24 | 1 |

Segment "customers with returns" (lesson 1.6): 4 people. Segment VIP (LTV > 500): 4 people. Olena lands in both: a waterfall must keep her in VIP only.

## Test queries for the search index (lesson 1.7)

- "How many days do I have to return a grinder?" → 14 days, if it was not used.
- "Warranty on Barista Pro 2" → 2 years, 3 with registration.
- "Is shipping free?" → yes, from 100 EUR.
