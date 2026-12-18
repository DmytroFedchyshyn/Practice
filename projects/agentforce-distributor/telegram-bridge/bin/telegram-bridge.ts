#!/usr/bin/env node
// CDK app of the Telegram bridge. Deployed to the owner's second AWS account (CLI profile `portfolio-old`).
import { App } from 'aws-cdk-lib';
import { TelegramBridgeStack } from '../lib/telegram-bridge-stack';

const app = new App();
new TelegramBridgeStack(app, 'DistributorTelegramBridge', {
    env: { region: 'eu-central-1' },
    description: 'Telegram bridge to the Partner Service Agent through the Agent API (practice project)'
});
