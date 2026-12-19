// The gateway's one public entry (D-75): every messenger's webhook calls its own path. The adapter checks the request
// really comes from that messenger and turns it into the gateway's message shape; the message goes into a FIFO queue
// grouped by user, and the answer goes back at once, since messengers retry slow webhooks and the agent takes time.
import { SendMessageCommand, SQSClient } from '@aws-sdk/client-sqs';
import type { LambdaFunctionURLEvent, LambdaFunctionURLResult } from 'aws-lambda';
import { adaptersByPath } from './channels';

const sqs = new SQSClient({});
const QUEUE_URL = process.env.QUEUE_URL as string;

export async function handler(event: LambdaFunctionURLEvent): Promise<LambdaFunctionURLResult> {
    const adapter = adaptersByPath[event.rawPath];
    if (!adapter) {
        return { statusCode: 404 };
    }
    const request = {
        method: event.requestContext.http.method,
        headers: event.headers,
        query: event.queryStringParameters ?? {},
        body: event.isBase64Encoded ? Buffer.from(event.body ?? '', 'base64').toString('utf8') : event.body ?? ''
    };
    const handshake = adapter.handshake ? await adapter.handshake(request) : undefined;
    if (handshake) {
        return { statusCode: handshake.statusCode, headers: { 'content-type': 'text/plain' }, body: handshake.body ?? '' };
    }
    if (!(await adapter.verify(request))) {
        return { statusCode: 401 };
    }

    for (const message of adapter.parse(request)) {
        await sqs.send(
            new SendMessageCommand({
                QueueUrl: QUEUE_URL,
                MessageBody: JSON.stringify(message),
                // One user's messages are answered in order; other users are not held up.
                MessageGroupId: message.userHash,
                // The queue drops a repeat of the same message for five minutes.
                MessageDeduplicationId: `${message.channel}:${message.messageId}`
            })
        );
        console.log(JSON.stringify({ channel: message.channel, queued: true }));
    }
    return { statusCode: 200 };
}
