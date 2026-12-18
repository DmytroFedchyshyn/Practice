#!/usr/bin/env node
// CDK app of the mock ERP. Deployed to the owner's second AWS account (CLI profile `portfolio-old`), never to the
// account that hosts the owner's sites.
import { App } from 'aws-cdk-lib';
import { ErpMockStack } from '../lib/erp-mock-stack';

const app = new App();
new ErpMockStack(app, 'DistributorErpMock', {
    env: { region: 'eu-central-1' },
    domainPrefix: app.node.tryGetContext('domainPrefix') ?? 'dst-erp-mock-practice',
    description: 'Mock ERP for the Agentforce Distributor practice project (invented data)'
});
