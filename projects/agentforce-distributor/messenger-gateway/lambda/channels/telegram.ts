// Telegram adapter (D-73, D-75): checks Telegram's secret header, reads private text messages, answers through the
// Bot API. The bot token is part of the API URL, so URLs are never logged.
import type { ChannelAdapter, HttpRequest, InboundMessage } from '../core/channel';
import { userHash } from '../core/channel';
import { isSameSecret, splitText } from '../core/rules';
import { readFolder } from '../core/secrets';

/** Telegram refuses texts over 4096 characters; leave room. */
export const MAX_TEXT = 4000;

// The public entry reads only the webhook secret; only the conversation function reads the bot token.
const botToken = async () => (await readFolder('telegram', ['bot-token']))['bot-token'];
const webhookSecret = async () => (await readFolder('telegram', ['webhook-secret']))['webhook-secret'];

/** Only text messages in private chats are answered; groups, channels, edits and media are ignored. */
export function parseUpdate(update: unknown): InboundMessage[] {
    if (typeof update !== 'object' || update === null) {
        return [];
    }
    const u = update as Record<string, any>;
    const message = u.message;
    if (typeof u.update_id !== 'number' || !message || message.chat?.type !== 'private') {
        return [];
    }
    if (typeof message.text !== 'string' || message.text.trim() === '' || typeof message.chat.id !== 'number') {
        return [];
    }
    return [
        {
            channel: 'Telegram',
            messageId: String(u.update_id),
            replyTo: String(message.chat.id),
            userHash: userHash('Telegram', message.chat.id),
            text: message.text.slice(0, 2000),
            languageCode: typeof message.from?.language_code === 'string' ? message.from.language_code : undefined
        }
    ];
}

async function botCall(method: string, body: Record<string, unknown>): Promise<void> {
    const token = await botToken();
    const response = await fetch(`https://api.telegram.org/bot${token}/${method}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(10_000)
    });
    if (!response.ok) {
        const answer = (await response.json().catch(() => ({}))) as { description?: string };
        throw new Error(`Telegram ${method} failed with ${response.status}: ${answer.description ?? ''}`);
    }
}

export const telegram: ChannelAdapter = {
    name: 'Telegram',

    async verify(request: HttpRequest): Promise<boolean> {
        const secret = await webhookSecret();
        return request.method === 'POST' && Boolean(secret) && isSameSecret(request.headers['x-telegram-bot-api-secret-token'], secret);
    },

    parse(request: HttpRequest): InboundMessage[] {
        try {
            return parseUpdate(JSON.parse(request.body));
        } catch {
            return [];
        }
    },

    async send(replyTo: string, text: string): Promise<void> {
        // Plain text, no Markdown: the agent's answers contain characters Markdown would misread.
        for (const piece of splitText(text, MAX_TEXT)) {
            await botCall('sendMessage', { chat_id: Number(replyTo), text: piece, link_preview_options: { is_disabled: true } });
        }
    },

    async showTyping(message: InboundMessage): Promise<void> {
        await botCall('sendChatAction', { chat_id: Number(message.replyTo), action: 'typing' }).catch(() => undefined);
    }
};
