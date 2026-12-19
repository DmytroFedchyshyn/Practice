// WhatsApp adapter (D-82), through Meta's WhatsApp Cloud API: answers Meta's webhook handshake, checks the
// X-Hub-Signature-256 of every notification with the app secret, reads text messages, and answers through the Graph
// API. Status notifications (sent, delivered, read) and anything that is not text are ignored.
import { createHmac } from 'node:crypto';
import type { ChannelAdapter, HttpAnswer, HttpRequest, InboundMessage } from '../core/channel';
import { userHash } from '../core/channel';
import { isSameSecret, splitText } from '../core/rules';
import { readFolder } from '../core/secrets';

/** WhatsApp refuses texts over 4096 characters; leave room. */
export const MAX_TEXT = 4000;
/** Pinned on purpose: the docs show several versions. */
export const GRAPH_API = 'https://graph.facebook.com/v23.0';

// The public entry reads only the app secret and the verify token; only the conversation function reads the rest.
const ingressSecrets = async () => readFolder('whatsapp', ['app-secret', 'verify-token']);
const senderSettings = async () => readFolder('whatsapp', ['access-token', 'phone-number-id']);

/** sha256=<hex HMAC-SHA256 of the raw body, keyed with the app secret>, compared in constant time. */
export function hasValidSignature(body: string, header: string | undefined, appSecret: string): boolean {
    if (!appSecret || !header?.startsWith('sha256=')) {
        return false;
    }
    const expected = createHmac('sha256', appSecret).update(body, 'utf8').digest('hex');
    return isSameSecret(header.slice('sha256='.length), expected);
}

/** Meta's GET with hub.mode=subscribe: the challenge back for the right verify token, 403 for a wrong one. */
export function answerHandshake(query: Record<string, string | undefined>, verifyToken: string): HttpAnswer | undefined {
    if (query['hub.mode'] === undefined && query['hub.challenge'] === undefined) {
        return undefined;
    }
    const valid = query['hub.mode'] === 'subscribe' && Boolean(verifyToken) && isSameSecret(query['hub.verify_token'], verifyToken);
    return valid ? { statusCode: 200, body: query['hub.challenge'] ?? '' } : { statusCode: 403 };
}

/**
 * A primary language code guessed from the country code of the sender's number, since WhatsApp sends no locale:
 * only for numbers whose language is clear enough; otherwise none, and the bot answers in English.
 */
export function languageFromNumber(number: string): string | undefined {
    return number.startsWith('380') ? 'uk' : undefined;
}

/** Text messages of one notification; one POST may carry several entries, changes and messages. */
export function parseNotification(notification: unknown): InboundMessage[] {
    const n = notification as Record<string, any>;
    if (n?.object !== 'whatsapp_business_account' || !Array.isArray(n.entry)) {
        return [];
    }
    const messages: InboundMessage[] = [];
    for (const entry of n.entry) {
        for (const change of Array.isArray(entry?.changes) ? entry.changes : []) {
            const value = change?.value;
            if (change?.field !== 'messages' || !Array.isArray(value?.messages)) {
                continue;
            }
            for (const message of value.messages) {
                const from = typeof message?.from === 'string' ? message.from : undefined;
                const text = message?.type === 'text' ? message.text?.body : undefined;
                if (!from || !/^[0-9]{6,20}$/.test(from) || typeof message.id !== 'string' || typeof text !== 'string' || text.trim() === '') {
                    continue;
                }
                messages.push({
                    channel: 'WhatsApp',
                    messageId: message.id,
                    replyTo: from,
                    userHash: userHash('WhatsApp', from),
                    text: text.slice(0, 2000),
                    languageCode: languageFromNumber(from)
                });
            }
        }
    }
    return messages;
}

async function graphCall(body: Record<string, unknown>): Promise<void> {
    const settings = await senderSettings();
    const response = await fetch(`${GRAPH_API}/${settings['phone-number-id']}/messages`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${settings['access-token']}` },
        body: JSON.stringify({ messaging_product: 'whatsapp', ...body }),
        signal: AbortSignal.timeout(10_000)
    });
    if (!response.ok) {
        const answer = (await response.json().catch(() => ({}))) as { error?: { code?: number; message?: string } };
        throw new Error(`WhatsApp call failed with ${response.status}: ${answer.error?.code ?? ''} ${answer.error?.message ?? ''}`);
    }
}

export const whatsapp: ChannelAdapter = {
    name: 'WhatsApp',

    async handshake(request: HttpRequest): Promise<HttpAnswer | undefined> {
        if (request.method !== 'GET') {
            return undefined;
        }
        return answerHandshake(request.query, (await ingressSecrets())['verify-token']) ?? { statusCode: 400 };
    },

    async verify(request: HttpRequest): Promise<boolean> {
        const appSecret = (await ingressSecrets())['app-secret'];
        return request.method === 'POST' && hasValidSignature(request.body, request.headers['x-hub-signature-256'], appSecret);
    },

    parse(request: HttpRequest): InboundMessage[] {
        try {
            return parseNotification(JSON.parse(request.body));
        } catch {
            return [];
        }
    },

    async send(replyTo: string, text: string): Promise<void> {
        for (const piece of splitText(text, MAX_TEXT)) {
            await graphCall({ recipient_type: 'individual', to: replyTo, type: 'text', text: { preview_url: false, body: piece } });
        }
    },

    async showTyping(message: InboundMessage): Promise<void> {
        // Marks the message read and shows "typing" until the answer, or 25 seconds.
        await graphCall({ status: 'read', message_id: message.messageId, typing_indicator: { type: 'text' } }).catch(() => undefined);
    }
};
