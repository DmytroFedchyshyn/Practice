// One stack for the messenger gateway (D-73, D-75), next to the mock ERP in the owner's second AWS account.
//
//   messenger ──▶ IngressFunction (public URL, /<channel>) ──▶ FIFO queue (per user) ──▶ ConversationFunction ──▶ Salesforce
//                 checks the messenger, answers at once                               commands, codes, Agent API
import { CfnOutput, Duration, RemovalPolicy, Stack, type StackProps, Tags } from 'aws-cdk-lib';
import { AttributeType, BillingMode, Table } from 'aws-cdk-lib/aws-dynamodb';
import { PolicyStatement } from 'aws-cdk-lib/aws-iam';
import { Architecture, FunctionUrlAuthType, Runtime } from 'aws-cdk-lib/aws-lambda';
import { SqsEventSource } from 'aws-cdk-lib/aws-lambda-event-sources';
import { NodejsFunction } from 'aws-cdk-lib/aws-lambda-nodejs';
import { LogGroup, RetentionDays } from 'aws-cdk-lib/aws-logs';
import { Queue } from 'aws-cdk-lib/aws-sqs';
import type { Construct } from 'constructs';
import * as path from 'node:path';
import { PREFIX } from '../lambda/core/secrets';

export class MessengerGatewayStack extends Stack {
    constructor(scope: Construct, id: string, props?: StackProps) {
        super(scope, id, props);
        Tags.of(this).add('project', 'agentforce-distributor');

        // CHAT#<channel>#<hash> session state, ATTEMPTS#<channel>#<hash> failed codes; old items expire.
        const table = new Table(this, 'GatewayTable', {
            partitionKey: { name: 'pk', type: AttributeType.STRING },
            billingMode: BillingMode.PAY_PER_REQUEST,
            timeToLiveAttribute: 'expiresAt',
            removalPolicy: RemovalPolicy.DESTROY
        });

        // A message that failed twice is kept for two weeks to look at, not retried for ever.
        const deadLetters = new Queue(this, 'DeadLetters', {
            fifo: true,
            retentionPeriod: Duration.days(14),
            removalPolicy: RemovalPolicy.DESTROY
        });
        const queue = new Queue(this, 'Inbound', {
            fifo: true,
            // At least the conversation function's timeout, so a message is not handed out twice while it runs.
            visibilityTimeout: Duration.minutes(6),
            deadLetterQueue: { queue: deadLetters, maxReceiveCount: 2 },
            removalPolicy: RemovalPolicy.DESTROY
        });

        const common = {
            runtime: Runtime.NODEJS_22_X,
            architecture: Architecture.ARM_64,
            memorySize: 256,
            bundling: { minify: true, sourceMap: true }
        };
        const parameter = (name: string) => `arn:aws:ssm:${this.region}:${this.account}:parameter${PREFIX}${name}`;

        const conversation = new NodejsFunction(this, 'ConversationFunction', {
            ...common,
            entry: path.join(__dirname, '../lambda/conversation.ts'),
            // The Agent API may take up to 120 seconds for one answer.
            timeout: Duration.minutes(3),
            environment: { TABLE_NAME: table.tableName },
            logGroup: new LogGroup(this, 'ConversationLogs', { retention: RetentionDays.ONE_WEEK, removalPolicy: RemovalPolicy.DESTROY })
        });
        table.grantReadWriteData(conversation);
        conversation.addToRolePolicy(new PolicyStatement({ actions: ['ssm:GetParameters'], resources: [parameter('*')] }));
        conversation.addEventSource(new SqsEventSource(queue, { batchSize: 1, reportBatchItemFailures: true }));

        const ingress = new NodejsFunction(this, 'IngressFunction', {
            ...common,
            entry: path.join(__dirname, '../lambda/ingress.ts'),
            timeout: Duration.seconds(10),
            environment: { QUEUE_URL: queue.queueUrl },
            logGroup: new LogGroup(this, 'IngressLogs', { retention: RetentionDays.ONE_WEEK, removalPolicy: RemovalPolicy.DESTROY })
        });
        queue.grantSendMessages(ingress);
        // The public entry may read each channel's webhook secret and nothing else.
        ingress.addToRolePolicy(
            new PolicyStatement({
                actions: ['ssm:GetParameters'],
                resources: [
                    parameter('*/webhook-secret'),
                    parameter('whatsapp/app-secret'),
                    parameter('whatsapp/verify-token'),
                    parameter('slack/signing-secret')
                ]
            })
        );

        // Public URL for the messengers; each adapter checks its messenger's secret or signature.
        const url = ingress.addFunctionUrl({ authType: FunctionUrlAuthType.NONE });

        new CfnOutput(this, 'IngressUrl', { value: url.url });
        new CfnOutput(this, 'ParameterPrefix', { value: PREFIX });
        new CfnOutput(this, 'DeadLetterQueue', { value: deadLetters.queueName });
    }
}
