// Telegram's webhook: checks the secret header, drops repeats, hands the message to the worker and answers at once.
// Telegram waits for this answer and retries on failure, so the slow agent call happens in the worker (D-73).
import { DynamoDBClient } from '@aws-sdk/client-dynamodb';
import { DynamoDBDocumentClient, PutCommand } from '@aws-sdk/lib-dynamodb';
import { InvocationType, InvokeCommand, LambdaClient } from '@aws-sdk/client-lambda';
import type { LambdaFunctionURLEvent, LambdaFunctionURLResult } from 'aws-lambda';
import { readWebhookSecret } from './secrets';
import { isSameSecret, readUpdate } from './rules';

const db = DynamoDBDocumentClient.from(new DynamoDBClient({}));
const lambda = new LambdaClient({});
const TABLE = process.env.TABLE_NAME as string;
const WORKER = process.env.WORKER_FUNCTION as string;

export async function handler(event: LambdaFunctionURLEvent): Promise<LambdaFunctionURLResult> {
    const expected = await readWebhookSecret();
    if (event.requestContext.http.method !== 'POST' || !expected || !isSameSecret(event.headers['x-telegram-bot-api-secret-token'], expected)) {
        return { statusCode: 401 };
    }

    let update: unknown;
    try {
        const body = event.isBase64Encoded ? Buffer.from(event.body ?? '', 'base64').toString('utf8') : event.body;
        update = JSON.parse(body ?? '');
    } catch {
        return { statusCode: 200 };
    }
    const message = readUpdate(update);
    if (!message) {
        return { statusCode: 200 };
    }

    // Telegram may deliver an update twice; the first delivery wins, for a day.
    try {
        await db.send(
            new PutCommand({
                TableName: TABLE,
                Item: { pk: `UPDATE#${message.updateId}`, expiresAt: Math.floor(Date.now() / 1000) + 86400 },
                ConditionExpression: 'attribute_not_exists(pk)'
            })
        );
    } catch (error) {
        if ((error as Error).name === 'ConditionalCheckFailedException') {
            return { statusCode: 200 };
        }
        throw error;
    }

    await lambda.send(
        new InvokeCommand({
            FunctionName: WORKER,
            InvocationType: InvocationType.Event,
            Payload: Buffer.from(JSON.stringify(message))
        })
    );
    console.log(JSON.stringify({ updateId: message.updateId, queued: true }));
    return { statusCode: 200 };
}
