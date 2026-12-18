// One stack for the whole mock ERP, so `cdk destroy` removes all of it (decision D-66).
import { CfnOutput, Duration, RemovalPolicy, Stack, type StackProps, Tags } from 'aws-cdk-lib';
import { CfnStage, HttpApi, HttpMethod } from 'aws-cdk-lib/aws-apigatewayv2';
import { HttpJwtAuthorizer } from 'aws-cdk-lib/aws-apigatewayv2-authorizers';
import { HttpLambdaIntegration } from 'aws-cdk-lib/aws-apigatewayv2-integrations';
import {
    FeaturePlan,
    OAuthScope,
    ResourceServerScope,
    UserPool,
    UserPoolResourceServer
} from 'aws-cdk-lib/aws-cognito';
import { AttributeType, BillingMode, Table } from 'aws-cdk-lib/aws-dynamodb';
import { Architecture, Runtime } from 'aws-cdk-lib/aws-lambda';
import { NodejsFunction } from 'aws-cdk-lib/aws-lambda-nodejs';
import { LogGroup, RetentionDays } from 'aws-cdk-lib/aws-logs';
import {
    AwsCustomResource,
    AwsCustomResourcePolicy,
    PhysicalResourceId
} from 'aws-cdk-lib/custom-resources';
import type { Construct } from 'constructs';
import * as path from 'node:path';
import { SEED_PARTNERS } from '../lambda/erp';

export interface ErpMockStackProps extends StackProps {
    /** Cognito domain prefix: unique per region across all AWS accounts. */
    domainPrefix: string;
}

export class ErpMockStack extends Stack {
    constructor(scope: Construct, id: string, props: ErpMockStackProps) {
        super(scope, id, props);
        Tags.of(this).add('project', 'agentforce-distributor');

        // --- Data: one table, one key. PARTNER#<code>, ORDER#<number>, IDEMPOTENCY#<key>.
        const table = new Table(this, 'ErpTable', {
            partitionKey: { name: 'pk', type: AttributeType.STRING },
            billingMode: BillingMode.PAY_PER_REQUEST,
            removalPolicy: RemovalPolicy.DESTROY
        });

        // Credit data for the three partners, written once when the stack is created.
        new AwsCustomResource(this, 'SeedPartners', {
            onCreate: {
                service: 'DynamoDB',
                action: 'batchWriteItem',
                parameters: {
                    RequestItems: {
                        [table.tableName]: SEED_PARTNERS.map((p) => ({
                            PutRequest: {
                                Item: {
                                    pk: { S: `PARTNER#${p.partnerCode}` },
                                    partnerCode: { S: p.partnerCode },
                                    creditLimit: { N: String(p.creditLimit) },
                                    openBalance: { N: String(p.openBalance) },
                                    availableCredit: { N: String(p.creditLimit - p.openBalance) },
                                    blocked: { BOOL: p.blocked }
                                }
                            }
                        }))
                    }
                },
                physicalResourceId: PhysicalResourceId.of('erp-seed-partners-v1')
            },
            policy: AwsCustomResourcePolicy.fromSdkCalls({ resources: [table.tableArn] }),
            installLatestAwsSdk: false
        });

        // --- Who may call: Cognito issues access tokens to Salesforce with the client credentials flow.
        const pool = new UserPool(this, 'ErpUserPool', {
            selfSignUpEnabled: false,
            featurePlan: FeaturePlan.LITE,
            removalPolicy: RemovalPolicy.DESTROY
        });
        const domain = pool.addDomain('ErpDomain', { cognitoDomain: { domainPrefix: props.domainPrefix } });

        const readScope = new ResourceServerScope({ scopeName: 'read', scopeDescription: 'Read credit and orders' });
        const writeScope = new ResourceServerScope({ scopeName: 'write', scopeDescription: 'Create sales orders' });
        const resourceServer = new UserPoolResourceServer(this, 'ErpResourceServer', {
            userPool: pool,
            identifier: 'erp',
            scopes: [readScope, writeScope]
        });

        const salesforceClient = pool.addClient('SalesforceClient', {
            userPoolClientName: 'salesforce',
            generateSecret: true,
            authFlows: {},
            oAuth: {
                flows: { clientCredentials: true },
                scopes: [
                    OAuthScope.resourceServer(resourceServer, readScope),
                    OAuthScope.resourceServer(resourceServer, writeScope)
                ]
            },
            accessTokenValidity: Duration.hours(1)
        });

        // --- The API: the gateway checks the token and the scope of each route before the Lambda runs.
        const logGroup = new LogGroup(this, 'ErpFunctionLogs', {
            retention: RetentionDays.ONE_WEEK,
            removalPolicy: RemovalPolicy.DESTROY
        });
        const fn = new NodejsFunction(this, 'ErpFunction', {
            entry: path.join(__dirname, '../lambda/handler.ts'),
            runtime: Runtime.NODEJS_22_X,
            architecture: Architecture.ARM_64,
            memorySize: 256,
            timeout: Duration.seconds(10),
            environment: { TABLE_NAME: table.tableName },
            logGroup,
            bundling: { minify: true, sourceMap: true }
        });
        table.grantReadWriteData(fn);

        const api = new HttpApi(this, 'ErpApi', { apiName: 'distributor-erp-mock' });
        // A low ceiling: the API is public behind the token, and a loop should not run up a bill.
        (api.defaultStage?.node.defaultChild as CfnStage).defaultRouteSettings = {
            throttlingBurstLimit: 10,
            throttlingRateLimit: 5
        };

        const authorizer = new HttpJwtAuthorizer(
            'CognitoAuthorizer',
            `https://cognito-idp.${this.region}.amazonaws.com/${pool.userPoolId}`,
            // Access tokens carry no `aud`; API Gateway then matches `client_id` against this list.
            { jwtAudience: [salesforceClient.userPoolClientId] }
        );
        const integration = new HttpLambdaIntegration('ErpIntegration', fn);
        const read = [`erp/${readScope.scopeName}`];
        const write = [`erp/${writeScope.scopeName}`];

        api.addRoutes({ path: '/partners/{partnerCode}/credit', methods: [HttpMethod.GET], integration, authorizer, authorizationScopes: read });
        api.addRoutes({ path: '/sales-orders', methods: [HttpMethod.POST], integration, authorizer, authorizationScopes: write });
        // Simulation writes nothing, so reading is enough.
        api.addRoutes({ path: '/sales-orders/simulate', methods: [HttpMethod.POST], integration, authorizer, authorizationScopes: read });
        api.addRoutes({ path: '/sales-orders/{orderNumber}', methods: [HttpMethod.GET], integration, authorizer, authorizationScopes: read });

        // --- What Salesforce needs. The client secret is not an output: read it in the console.
        new CfnOutput(this, 'ApiUrl', { value: api.apiEndpoint });
        new CfnOutput(this, 'TokenUrl', { value: `${domain.baseUrl()}/oauth2/token` });
        new CfnOutput(this, 'ClientId', { value: salesforceClient.userPoolClientId });
        new CfnOutput(this, 'UserPoolId', { value: pool.userPoolId });
        new CfnOutput(this, 'Scopes', { value: [...read, ...write].join(' ') });
    }
}
