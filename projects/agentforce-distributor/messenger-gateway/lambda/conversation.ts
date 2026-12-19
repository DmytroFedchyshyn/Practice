// The gateway's core (D-73, D-74, D-75): one message from the queue, whatever the messenger. Commands, linking a user to
// a partner account with a one-time code, and the conversation with the agent through the Agent API, one session per
// user, started with the partner account from the link. The adapter is used only to answer.
import { randomUUID } from 'node:crypto';
import { DynamoDBClient } from '@aws-sdk/client-dynamodb';
import { DeleteCommand, DynamoDBDocumentClient, GetCommand, PutCommand, UpdateCommand } from '@aws-sdk/lib-dynamodb';
import type { SQSBatchResponse, SQSEvent } from 'aws-lambda';
import { adaptersByName } from './channels';
import type { ChannelName, InboundMessage } from './core/channel';
import { readSalesforce, type SalesforceSettings } from './core/secrets';
import { endSession, isLinked, linkResource, SalesforceError, sendMessage, startSession } from './core/salesforce';
import { agentText, asLinkCode, botText, canReuseSession, commandOf, MAX_CODE_ATTEMPTS_PER_HOUR, type ChatState, type Partner } from './core/rules';

const db = DynamoDBDocumentClient.from(new DynamoDBClient({}));
const TABLE = process.env.TABLE_NAME as string;

export async function handler(event: SQSEvent): Promise<SQSBatchResponse> {
    // The queue hands over one message at a time (batch size 1); a failure is retried once, then dead-lettered.
    const failures: SQSBatchResponse['batchItemFailures'] = [];
    for (const record of event.Records) {
        try {
            await handle(JSON.parse(record.body) as InboundMessage);
        } catch (error) {
            console.error(JSON.stringify({ message: 'Message failed', error: String(error).slice(0, 500) }));
            failures.push({ itemIdentifier: record.messageId });
        }
    }
    return { batchItemFailures: failures };
}

async function handle(message: InboundMessage): Promise<void> {
    const adapter = adaptersByName[message.channel];
    const salesforce = await readSalesforce();
    const { channel, userHash, languageCode: lang } = message;
    const reply = (text: string) => adapter.send(message.replyTo, text);
    const started = Date.now();
    let outcome = 'answered';

    try {
        const command = commandOf(message.text);
        if (command === 'start' || command === 'help') {
            await reply(botText(command === 'start' ? 'welcome' : 'help', lang, null, channel === 'Slack' ? '' : '/'));
            outcome = command;
            return;
        }
        if (command === 'unlink') {
            await forgetSession(salesforce, channel, userHash);
            const answer = await linkResource(salesforce, { action: 'unlink', channel, userHash });
            await reply(botText(isLinked(answer) ? 'unlinked' : 'notLinkedYet', lang));
            outcome = 'unlink';
            return;
        }
        if (command === 'new') {
            await forgetSession(salesforce, channel, userHash);
            await reply(botText('newSession', lang));
            outcome = 'new';
            return;
        }

        // A linked user talks to the agent; only an unlinked user's message is read as a code, so a word that looks
        // like one never relinks anybody (/unlink first to move to another contact).
        const link = await linkResource(salesforce, { action: 'find', channel, userHash });
        if (!isLinked(link)) {
            const code = asLinkCode(message.text);
            if (code) {
                outcome = await redeem(salesforce, channel, userHash, code, reply, lang);
            } else {
                await reply(botText('notLinked', lang));
                outcome = 'not-linked';
            }
            return;
        }

        await adapter.showTyping(message);
        const answer = await converse(salesforce, channel, userHash, { contactId: link.contactId, accountId: link.accountId }, message.text, lang);
        await reply(answer || botText('error', lang));
    } catch (error) {
        outcome = 'error';
        // Status and message only: the error never holds the user's text or a secret.
        console.error(JSON.stringify({ message: 'Gateway failed', status: (error as SalesforceError).status, error: String(error).slice(0, 500) }));
        await reply(botText('error', lang)).catch(() => undefined);
    } finally {
        // One line per message, with no text and no user id.
        console.log(JSON.stringify({ channel, outcome, ms: Date.now() - started }));
    }
}

const chatKey = (channel: ChannelName, userHash: string) => ({ pk: `CHAT#${channel}#${userHash}` });

async function redeem(
    salesforce: SalesforceSettings,
    channel: ChannelName,
    userHash: string,
    code: string,
    reply: (t: string) => Promise<void>,
    lang?: string
): Promise<string> {
    // At most MAX_CODE_ATTEMPTS_PER_HOUR failed codes per user, so codes cannot be guessed.
    const key = { pk: `ATTEMPTS#${channel}#${userHash}` };
    const { Item } = await db.send(new GetCommand({ TableName: TABLE, Key: key }));
    if ((Item?.failures ?? 0) >= MAX_CODE_ATTEMPTS_PER_HOUR) {
        await reply(botText('tooManyCodes', lang));
        return 'code-throttled';
    }
    const answer = await linkResource(salesforce, { action: 'redeem', channel, userHash, code });
    if (isLinked(answer)) {
        await db.send(new DeleteCommand({ TableName: TABLE, Key: key }));
        await forgetSession(salesforce, channel, userHash);
        await reply(botText('linked', lang, answer.firstName));
        return 'linked';
    }
    await db.send(
        new UpdateCommand({
            TableName: TABLE,
            Key: key,
            UpdateExpression: 'ADD failures :one SET expiresAt = if_not_exists(expiresAt, :expires)',
            ExpressionAttributeValues: { ':one': 1, ':expires': Math.floor(Date.now() / 1000) + 3600 }
        })
    );
    await reply(botText('badCode', lang));
    return 'bad-code';
}

/** Sends the text in the user's session, starting one when there is none, it is stale, or the contact or account changed. */
async function converse(salesforce: SalesforceSettings, channel: ChannelName, userHash: string, partner: Partner, text: string, languageCode?: string): Promise<string> {
    const key = chatKey(channel, userHash);
    const { Item } = await db.send(new GetCommand({ TableName: TABLE, Key: key }));
    let state = (Item ?? {}) as ChatState;

    for (let attempt = 0; attempt < 2; attempt++) {
        if (!canReuseSession(state, partner, Date.now())) {
            if (state.sessionId) {
                await endSession(salesforce, state.sessionId);
            }
            const session = await startSession(salesforce, partner, channel, randomUUID(), languageCode);
            state = { sessionId: session.sessionId, contactId: partner.contactId, accountId: partner.accountId, sequenceId: 0 };
        }
        const sequenceId = (state.sequenceId ?? 0) + 1;
        try {
            const response = await sendMessage(salesforce, state.sessionId as string, sequenceId, text);
            await db.send(
                new PutCommand({
                    TableName: TABLE,
                    Item: { ...key, ...state, sequenceId, lastActivity: Date.now(), expiresAt: Math.floor(Date.now() / 1000) + 7 * 86400 }
                })
            );
            return agentText(response);
        } catch (error) {
            // A session the platform has already closed: start a new one once.
            const status = (error as SalesforceError).status;
            if (attempt === 0 && (status === 404 || status === 410)) {
                state = {};
                continue;
            }
            throw error;
        }
    }
    return '';
}

async function forgetSession(salesforce: SalesforceSettings, channel: ChannelName, userHash: string): Promise<void> {
    const key = chatKey(channel, userHash);
    const { Item } = await db.send(new GetCommand({ TableName: TABLE, Key: key }));
    if (Item?.sessionId) {
        await endSession(salesforce, Item.sessionId as string);
    }
    await db.send(new DeleteCommand({ TableName: TABLE, Key: key }));
}
