# Reference documents

Invented PDFs for the unstructured data step (D-60). The agent answers partner questions from them through a
retriever. The HTML in `src/` is the source; `tools/render-documents.sh` prints it to the PDFs here.

| File | Content | Agrees with |
|---|---|---|
| `return-and-warranty-terms.pdf` | Return rules, reasons and their conditions (48 hours for transit damage, 15 % restocking fee for excess stock), request statuses, warranty per product family | `ReturnPolicy` (30 days from delivery, delivered orders only, the next step per status) and the `Reason__c` values |
| `spec-sheet-power-tools.pdf` | DST-1001, DST-1002, DST-1003: specs, battery compatibility | the seeded products |
| `spec-sheet-hand-tools.pdf` | DST-2001, DST-2002, DST-2003: specs, torque wrench calibration | the seeded products |
| `spec-sheet-fasteners.pdf` | DST-3001, DST-3002: sizes, load ratings, installation torque | the seeded products |

Facts that exist only here, useful to test that an answer came from the documents: the 15 % restocking fee, the
48-hour limit for transit damage, the 24-month power tool warranty (12 months for batteries), the 45 Nm installation
torque of DST-3002, and that DST-1003 is sold without a battery.
