// Handles one Telegram message (D-73, D-74): commands, linking a chat with a one-time code, and the conversation with
// the agent through the Agent API, one session per chat, started with the partner account from the link.
import { randomUUID } from 'node:crypto';
import { DynamoDBClient } from '@aws-sdk/client-dynamodb';
import { DeleteCommand, DynamoDBDocumentClient, GetCommand, PutCommand, UpdateCommand } from '@aws-sdk/lib-dynamodb';
import { readSecrets, type Secrets } from './secrets';
import { endSession, linkResource, SalesforceError, sendMessage, startSession } from './salesforce';
import { sendText, showTyping } from './telegram';
import {
    agentText,
    asLinkCode,
    botText,
    canReuseSession,
    chatHash,
    commandOf,
    MAX_CODE_ATTEMPTS_PER_HOUR,
    type ChatState,
    type IncomingMessage
} from './rules';

const db = DynamoDBDocumentClient.from(new DynamoDBClient({}));
const TABLE = process.env.TABLE_NAME as string;

export async function handler(message: IncomingMessage): Promise<void> {
    const secrets = await readSecrets();
    const userHash = chatHash(message.chatId);
    const lang = message.languageCode;
    const reply = (text: string) => sendText(secrets.botToken, message.chatId, text);
    const started = Date.now();
    let outcome = 'answered';

    try {
        const command = commandOf(message.text);
        if (command === 'start' || command === 'help') {
            await reply(botText(command === 'start' ? 'welcome' : 'help', lang));
            outcome = command;
            return;
        }
        if (command === 'unlink') {
            await forgetSession(secrets, userHash);
            const answer = await linkResource(secrets, { action: 'unlink', userHash });
            await reply(botText('accountId' in answer ? 'unlinked' : 'notLinkedYet', lang));
            outcome = 'unlink';
            return;
        }
        if (command === 'new') {
            await forgetSession(secrets, userHash);
            await reply(botText('newSession', lang));
            outcome = 'new';
            return;
        }

        // A linked chat talks to the agent; only an unlinked chat's message is read as a code, so a word that looks
        // like one never relinks a chat (/unlink first to move a chat to another account).
        const link = await linkResource(secrets, { action: 'find', userHash });
        if (!('accountId' in link)) {
            const code = asLinkCode(message.text);
            if (code) {
                outcome = await redeem(secrets, userHash, code, reply, lang);
            } else {
                await reply(botText('notLinked', lang));
                outcome = 'not-linked';
            }
            return;
        }

        await showTyping(secrets.botToken, message.chatId);
        const answer = await converse(secrets, userHash, link.accountId, message.text);
        await reply(answer || botText('error', lang));
    } catch (error) {
        outcome = 'error';
        // Status and message only: the error never holds the chat's text or a secret.
        console.error(JSON.stringify({ message: 'Bridge failed', status: (error as SalesforceError).status, error: String(error).slice(0, 500) }));
        await reply(botText('error', lang)).catch(() => undefined);
    } finally {
        // One line per message, with no text and no chat id.
        console.log(JSON.stringify({ outcome, ms: Date.now() - started }));
    }
}

async function redeem(secrets: Secrets, userHash: string, code: string, reply: (t: string) => Promise<void>, lang?: string): Promise<string> {
    // At most MAX_CODE_ATTEMPTS_PER_HOUR failed codes per chat, so codes cannot be guessed.
    const key = { pk: `ATTEMPTS#${userHash}` };
    const { Item } = await db.send(new GetCommand({ TableName: TABLE, Key: key }));
    if ((Item?.failures ?? 0) >= MAX_CODE_ATTEMPTS_PER_HOUR) {
        await reply(botText('tooManyCodes', lang));
        return 'code-throttled';
    }
    const answer = await linkResource(secrets, { action: 'redeem', userHash, code });
    if ('accountId' in answer) {
        await db.send(new DeleteCommand({ TableName: TABLE, Key: key }));
        await forgetSession(secrets, userHash);
        await reply(botText('linked', lang));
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

/** Sends the text in the chat's session, starting one when there is none, it is stale, or the account changed. */
async function converse(secrets: Secrets, userHash: string, accountId: string, text: string): Promise<string> {
    const key = { pk: `CHAT#${userHash}` };
    const { Item } = await db.send(new GetCommand({ TableName: TABLE, Key: key }));
    let state = (Item ?? {}) as ChatState;

    for (let attempt = 0; attempt < 2; attempt++) {
        if (!canReuseSession(state, accountId, Date.now())) {
            if (state.sessionId) {
                await endSession(secrets, state.sessionId);
            }
            const session = await startSession(secrets, accountId, randomUUID());
            state = { sessionId: session.sessionId, accountId, sequenceId: 0 };
        }
        const sequenceId = (state.sequenceId ?? 0) + 1;
        try {
            const response = await sendMessage(secrets, state.sessionId as string, sequenceId, text);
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

async function forgetSession(secrets: Secrets, userHash: string): Promise<void> {
    const key = { pk: `CHAT#${userHash}` };
    const { Item } = await db.send(new GetCommand({ TableName: TABLE, Key: key }));
    if (Item?.sessionId) {
        await endSession(secrets, Item.sessionId as string);
    }
    await db.send(new DeleteCommand({ TableName: TABLE, Key: key }));
}
