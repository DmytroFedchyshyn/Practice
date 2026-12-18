# Mock ERP on AWS

An invented ERP that the Partner Service Agent calls in real time (decision D-66,
[research](../docs/investigation/06-erp-callout.md)). One CDK stack, `DistributorErpMock`, in `eu-central-1`, in the
owner's second AWS account (CLI profile `portfolio-old`).

## What it holds

- **Cognito** user pool with no users: a resource server `erp` with scopes `erp/read` and `erp/write`, and one app
  client `salesforce` for the OAuth 2.0 client credentials flow. Access tokens live one hour.
- **API Gateway HTTP API** with a JWT authorizer: it checks the token and the route's scope before the Lambda runs.
  Throttled to 5 requests a second, bursts of 10.
- **Lambda** (`lambda/handler.ts`, rules in `lambda/erp.ts`) and **DynamoDB** (one table, key `pk`).
- Credit data for the three seed partners, written when the stack is created: BOR-001 has room, KES-002 is close to
  its limit, MAR-003 is blocked.

## API

All amounts in EUR, prices as in the Salesforce partner price book.

| Route | Scope | Answers |
|---|---|---|
| `GET /partners/{partnerCode}/credit` | `erp/read` | 200 credit limit, open balance, available credit, blocked; 404 `PARTNER_NOT_FOUND` |
| `POST /sales-orders` | `erp/write` | 201 the order; 200 with `Idempotent-Replay: true` for a repeated `Idempotency-Key`; 400 `INVALID_REQUEST`, `UNKNOWN_PRODUCT`, `INVALID_IDEMPOTENCY_KEY`; 404 `PARTNER_NOT_FOUND`; 409 `PARTNER_BLOCKED`, `CREDIT_LIMIT_EXCEEDED`; 422 `IDEMPOTENCY_KEY_REUSED` |
| `POST /sales-orders/simulate` | `erp/read` | 200 priced lines, total, available credit before and after; the same 400, 404 and 409 answers as creating, and nothing written |
| `GET /sales-orders/{orderNumber}` | `erp/read` | 200 the order; 404 `ORDER_NOT_FOUND` |

`POST /sales-orders` body: `{ "partnerCode": "BOR-001", "customerReference": "PO-77", "lines": [{ "productCode":
"DST-1001", "quantity": 2 }] }`, header `Idempotency-Key`. The ERP prices the lines itself; prices sent by the caller
are ignored. Errors are `{ "error": { "code": "...", "message": "..." } }`.

## Commands

Run from this folder with Node 22 or later.

```bash
npm install
npm run build      # type check
npm test           # rules in lambda/erp.ts
npm run synth      # CloudFormation template into cdk.out, nothing in AWS
npm run deploy     # creates or updates the stack: only after the owner's yes
npm run destroy    # removes everything, data included
```

The client secret is never an output and never in Git: it is read in the AWS console (Cognito → User pools → the
pool → App clients → `salesforce`) and entered on the Salesforce External Credential's principal.

## Costs

API Gateway, Lambda and DynamoDB stay in the free tier at this volume. Cognito M2M token requests have no free tier:
USD 0.00225 per token in `eu-central-1` (AWS Pricing API, 2026-12-18); Salesforce caches the one-hour token.
