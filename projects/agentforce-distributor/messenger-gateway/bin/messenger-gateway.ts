#!/usr/bin/env node
// CDK app of the messenger gateway. Deployed to the owner's second AWS account (CLI profile `portfolio-old`).
import { App } from 'aws-cdk-lib';
import { MessengerGatewayStack } from '../lib/messenger-gateway-stack';

const app = new App();
new MessengerGatewayStack(app, 'DistributorMessengerGateway', {
    env: { region: 'eu-central-1' },
    description: 'Messenger gateway to the Partner Service Agent through the Agent API (practice project)'
});
