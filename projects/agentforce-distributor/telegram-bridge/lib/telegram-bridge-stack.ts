// One stack for the Telegram bridge (D-73), next to the mock ERP in the owner's second AWS account.
import { CfnOutput, Duration, RemovalPolicy, Stack, type StackProps, Tags } from 'aws-cdk-lib';
import { AttributeType, BillingMode, Table } from 'aws-cdk-lib/aws-dynamodb';
import { PolicyStatement } from 'aws-cdk-lib/aws-iam';
import { Architecture, FunctionUrlAuthType, Runtime } from 'aws-cdk-lib/aws-lambda';
import { NodejsFunction } from 'aws-cdk-lib/aws-lambda-nodejs';
import { LogGroup, RetentionDays } from 'aws-cdk-lib/aws-logs';
import type { Construct } from 'constructs';
import * as path from 'node:path';
import { PREFIX } from '../lambda/secrets';

export class TelegramBridgeStack extends Stack {
    constructor(scope: Construct, id: string, props?: StackProps) {
        super(scope, id, props);
        Tags.of(this).add('project', 'agentforce-distributor');

        // CHAT#<hash> session state, UPDATE#<id> seen updates, ATTEMPTS#<hash> failed codes; old items expire.
        const table = new Table(this, 'BridgeTable', {
            partitionKey: { name: 'pk', type: AttributeType.STRING },
            billingMode: BillingMode.PAY_PER_REQUEST,
            timeToLiveAttribute: 'expiresAt',
            removalPolicy: RemovalPolicy.DESTROY
        });

        const readSecrets = new PolicyStatement({
            actions: ['ssm:GetParameters'],
            resources: [`arn:aws:ssm:${this.region}:${this.account}:parameter${PREFIX}*`]
        });

        const common = {
            runtime: Runtime.NODEJS_22_X,
            architecture: Architecture.ARM_64,
            memorySize: 256,
            environment: { TABLE_NAME: table.tableName },
            bundling: { minify: true, sourceMap: true }
        };

        const worker = new NodejsFunction(this, 'WorkerFunction', {
            ...common,
            entry: path.join(__dirname, '../lambda/worker.ts'),
            // The Agent API may take up to 120 seconds for one answer.
            timeout: Duration.minutes(3),
            // One retry at most: a second answer to the same message is worse than none.
            retryAttempts: 0,
            logGroup: new LogGroup(this, 'WorkerLogs', { retention: RetentionDays.ONE_WEEK, removalPolicy: RemovalPolicy.DESTROY })
        });
        table.grantReadWriteData(worker);
        worker.addToRolePolicy(readSecrets);

        const webhook = new NodejsFunction(this, 'WebhookFunction', {
            ...common,
            entry: path.join(__dirname, '../lambda/webhook.ts'),
            timeout: Duration.seconds(10),
            environment: { ...common.environment, WORKER_FUNCTION: worker.functionName },
            logGroup: new LogGroup(this, 'WebhookLogs', { retention: RetentionDays.ONE_WEEK, removalPolicy: RemovalPolicy.DESTROY })
        });
        table.grantReadWriteData(webhook);
        webhook.addToRolePolicy(
            new PolicyStatement({
                actions: ['ssm:GetParameter'],
                resources: [`arn:aws:ssm:${this.region}:${this.account}:parameter${PREFIX}webhook-secret`]
            })
        );
        worker.grantInvoke(webhook);

        // Public URL for Telegram; the function itself checks Telegram's secret header.
        const url = webhook.addFunctionUrl({ authType: FunctionUrlAuthType.NONE });

        new CfnOutput(this, 'WebhookUrl', { value: url.url });
        new CfnOutput(this, 'ParameterPrefix', { value: PREFIX });
    }
}
