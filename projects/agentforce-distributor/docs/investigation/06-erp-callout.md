# The agent calls the ERP

Research for phase 3b and D-66, 2026-12-18.

## Goal

So far the invented ERP only pushes stock into Data Cloud (Ingestion API, D-58). Real ERP integrations also go the
other way: Salesforce calls the ERP while a user waits. Here the agent calls a mock ERP API on AWS, in the shape an
SAP-style system offers: a partner's credit position and a sales order. This is the outbound half the project lacks.

## What the org and the machine have

- The org (API 68.0) has one Named Credential and one External Credential, both `Callout_Probe`, with Custom
  authentication and no header: the earlier callout experiment behind agent version 4 (`docs/environments.md`), never
  activated and not in the repository. They are left alone.
- No External Services, one Remote Site Setting (`ApexDevNet`, the org's default). Callouts through a Named Credential
  need no Remote Site Setting.
- The stack goes to the owner's second AWS account (CLI profile `portfolio-old`, region `eu-central-1`, CDK bootstrap
  version 33 present), not to the account that hosts the owner's sites. CDK runs through `npx` from `erp-mock/`.
- The owner's other AWS work (knowledge base) already uses CDK, Cognito resource servers with scopes, access tokens
  checked by `aws-jwt-verify`, and one Lambda with a Hono router.

## How the pieces fit

```
Agent action (Apex) ──callout:Distributor_ERP/...──▶ API Gateway (HTTP API) ──▶ Lambda (mock ERP) ──▶ DynamoDB
        │                                                   ▲
        └── Named Credential ── External Credential ────────┘ access token (OAuth 2.0 client credentials)
                                  └── token from Cognito: client id + secret, scope erp/read or erp/write
```

- **Named Credential** holds the URL; **External Credential** holds how to authenticate. The secret is entered on the
  External Credential's principal in Setup (or through the Connect API) and never sits in metadata or Git.
- A **named principal** gives every caller the same ERP identity, as an integration account does. Users reach it only
  through a permission set with External Credential Principal Access; the agent user needs it too.
- Protocol: OAuth 2.0, Client Credentials with client secret. Salesforce offers the secret in the request body
  (`ClientCredentialsClientSecret`) or as a Basic header (`ClientCredentialsClientSecretBasic`). Which one Cognito
  takes is checked in the build.
- Salesforce caches the access token until it expires, so few token requests reach Cognito.

## Costs

- API Gateway, Lambda and DynamoDB on demand: within the free tier at this volume.
- Cognito M2M has **no free tier**: each token request is billed; the app-client charge was removed in November 2025.
  USD 0.00225 per token request in `eu-central-1` (AWS Pricing API, 2026-12-18); with cached one-hour tokens this is
  a few cents for the whole practice.
- Everything sits in one CDK stack, so `cdk destroy` removes it.

## Expected traps, to be checked in the build

- **Callout after a write in the same transaction** fails with "You have uncommitted work pending". An action that
  calls the ERP must not write in Salesforce before the callout.
- **Missing principal access** is the most common reason a correctly built credential fails; the agent user is a
  separate user and needs it as well.
- **Scope**: Cognito returns a token only for scopes the app client may use; the External Credential must ask for them.
- **Creating an order twice**: the agent or the user may repeat a request. The order call sends an idempotency key
  so the ERP returns the first order instead of a second one.
- **Timeouts**: an agent turn waits for the callout; the mock answers fast, but the Apex sets a timeout and maps a
  failure to an error code (AGT-04).
- **Tests**: callouts are mocked with `HttpCalloutMock` (TST-12); Apex tests make no real callouts.

## Choices for the owner

1. Which ERP operations: credit position (read), create a sales order (write), or both.
2. Authentication: Cognito OAuth client credentials (realistic, a few cents) or an API Gateway API key (free, simpler,
   less like SAP).
3. How the AWS side is built: CDK in TypeScript, or AWS CLI scripts.
4. Where the mock ERP keeps data: DynamoDB, or fixed data inside the Lambda.

## Sources

- Salesforce: [Get Started with Named Credentials](https://developer.salesforce.com/docs/platform/named-credentials/guide),
  [ExternalCredential (Tooling API)](https://developer.salesforce.com/docs/platform/api-tooling/references/tooling-objects/tooling-externalcredential.html),
  [Populate External Credential Principals](https://developer.salesforce.com/docs/platform/named-credentials/guide/nc-populate-external-credentials.html)
- AWS: [Cognito removes the M2M app client price dimension](https://aws.amazon.com/about-aws/whats-new/2025/11/amazon-cognito-removes-machine-machine-app-client-price-dimension),
  [Monitoring and managing Cognito costs](https://docs.aws.amazon.com/cognito/latest/developerguide/tracking-cost.html),
  [Scopes, M2M, and resource servers](https://docs.aws.amazon.com/cognito/latest/developerguide/cognito-user-pools-define-resource-servers.html)
