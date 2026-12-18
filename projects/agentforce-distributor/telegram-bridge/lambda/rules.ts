// Rules of the Telegram bridge that need no network or database (D-73, D-74).
import { createHash, timingSafeEqual } from 'node:crypto';

export const CODE_LENGTH = 8;
const CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
/** Telegram refuses texts over 4096 characters; leave room. */
export const MAX_TELEGRAM_TEXT = 4000;
/** An agent session idle longer than this is ended and a new one started. */
export const SESSION_IDLE_MS = 20 * 60 * 1000;
export const MAX_CODE_ATTEMPTS_PER_HOUR = 5;

/** SHA-256 of the chat id in lower-case hex: all that Salesforce ever sees of a chat. */
export function chatHash(chatId: number | string): string {
    return createHash('sha256').update(String(chatId)).digest('hex');
}

/** Compares the webhook's secret header in constant time. */
export function isSameSecret(received: string | undefined, expected: string): boolean {
    if (!received) {
        return false;
    }
    const a = Buffer.from(received);
    const b = Buffer.from(expected);
    return a.length === b.length && timingSafeEqual(a, b);
}

/** @return the code as issued when the text is one (any case, spaces or dashes), otherwise null */
export function asLinkCode(text: string): string | null {
    const code = text.toUpperCase().replace(/[\s-]/g, '');
    if (code.length !== CODE_LENGTH) {
        return null;
    }
    return [...code].every((c) => CODE_ALPHABET.includes(c)) ? code : null;
}

export type Command = 'start' | 'unlink' | 'new' | 'help' | null;

/** "/start", "/start@dst_partner_practice_bot", "/unlink" and so on; null for ordinary text. */
export function commandOf(text: string): Command {
    const match = /^\/([a-z]+)(@\w+)?(\s|$)/i.exec(text.trim());
    if (!match) {
        return null;
    }
    const name = match[1].toLowerCase();
    return name === 'start' || name === 'unlink' || name === 'new' || name === 'help' ? name : 'help';
}

export interface IncomingMessage {
    updateId: number;
    chatId: number;
    text: string;
    languageCode?: string;
}

/** Only text messages in private chats are answered; groups, channels, edits and media are ignored. */
export function readUpdate(update: unknown): IncomingMessage | null {
    if (typeof update !== 'object' || update === null) {
        return null;
    }
    const u = update as Record<string, any>;
    const message = u.message;
    if (typeof u.update_id !== 'number' || !message || message.chat?.type !== 'private') {
        return null;
    }
    if (typeof message.text !== 'string' || message.text.trim() === '' || typeof message.chat.id !== 'number') {
        return null;
    }
    return {
        updateId: u.update_id,
        chatId: message.chat.id,
        text: message.text.slice(0, 2000),
        languageCode: typeof message.from?.language_code === 'string' ? message.from.language_code : undefined
    };
}

/** Splits an answer at line breaks into pieces Telegram accepts. */
export function splitForTelegram(text: string, max = MAX_TELEGRAM_TEXT): string[] {
    const pieces: string[] = [];
    let current = '';
    for (const line of text.split('\n')) {
        let rest = line;
        while (rest.length > max) {
            if (current) {
                pieces.push(current);
                current = '';
            }
            pieces.push(rest.slice(0, max));
            rest = rest.slice(max);
        }
        const candidate = current ? `${current}\n${rest}` : rest;
        if (candidate.length > max) {
            pieces.push(current);
            current = rest;
        } else {
            current = candidate;
        }
    }
    if (current.trim()) {
        pieces.push(current);
    }
    return pieces.length ? pieces : [''];
}

export interface ChatState {
    sessionId?: string;
    accountId?: string;
    lastActivity?: number;
    sequenceId?: number;
}

/** A session is reused only for the same account and while it is fresh. */
export function canReuseSession(state: ChatState, accountId: string, now: number): boolean {
    return Boolean(
        state.sessionId &&
            state.accountId === accountId &&
            state.lastActivity !== undefined &&
            now - state.lastActivity < SESSION_IDLE_MS
    );
}

/** Texts of the agent's answer messages, joined. */
export function agentText(response: unknown): string {
    const messages = (response as { messages?: Array<{ message?: unknown }> })?.messages ?? [];
    return messages
        .map((m) => (typeof m.message === 'string' ? m.message.trim() : ''))
        .filter(Boolean)
        .join('\n\n');
}

/** Short texts of the bot itself, in Ukrainian or English by the user's Telegram language. */
export function botText(key: 'welcome' | 'notLinked' | 'linked' | 'badCode' | 'tooManyCodes' | 'unlinked' | 'notLinkedYet' | 'newSession' | 'help' | 'error', lang?: string): string {
    const uk = (lang ?? '').startsWith('uk');
    const texts: Record<typeof key, [string, string]> = {
        welcome: [
            'Hi! I am the distributor\'s partner assistant. To start, send me the one-time code your account manager gave you.',
            'Вітаю! Я помічник дистриб\'ютора для партнерів. Щоб почати, надішліть одноразовий код від вашого менеджера.'
        ],
        notLinked: [
            'This chat is not linked to a partner account yet. Ask your account manager for a one-time code and send it here.',
            'Цей чат ще не прив\'язаний до акаунта партнера. Попросіть у менеджера одноразовий код і надішліть його сюди.'
        ],
        linked: [
            'Done: this chat now acts for your partner account. How can I help? You can ask about orders, stock, returns, your credit or place an order.',
            'Готово: цей чат прив\'язано до вашого акаунта. Чим допомогти? Питайте про замовлення, склад, повернення, кредит або зробіть замовлення.'
        ],
        badCode: [
            'That code is not valid or has expired. Ask your account manager for a new one.',
            'Код недійсний або протермінований. Попросіть у менеджера новий.'
        ],
        tooManyCodes: [
            'Too many attempts. Please try again in an hour.',
            'Забагато спроб. Спробуйте, будь ласка, за годину.'
        ],
        unlinked: ['This chat is no longer linked to your account.', 'Цей чат більше не прив\'язаний до вашого акаунта.'],
        notLinkedYet: ['This chat is not linked to any account.', 'Цей чат не прив\'язаний до жодного акаунта.'],
        newSession: ['Starting a new conversation.', 'Починаємо нову розмову.'],
        help: [
            'Commands: /new starts a new conversation, /unlink unlinks this chat. Otherwise just write your question.',
            'Команди: /new — нова розмова, /unlink — відв\'язати чат. Або просто напишіть питання.'
        ],
        error: ['Sorry, something went wrong. Please try again in a moment.', 'Вибачте, щось пішло не так. Спробуйте за хвилину.']
    };
    return texts[key][uk ? 1 : 0];
}
