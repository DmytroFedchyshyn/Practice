// Rules of the messenger gateway that need no network or database (D-73, D-74, D-75), for every channel.
import { timingSafeEqual } from 'node:crypto';

export const CODE_LENGTH = 8;
const CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
/** An agent session idle longer than this is ended and a new one started. */
export const SESSION_IDLE_MS = 20 * 60 * 1000;
export const MAX_CODE_ATTEMPTS_PER_HOUR = 5;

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

/** "/start", "/start@some_bot", "/unlink" and so on, typed in any messenger; null for ordinary text. */
export function commandOf(text: string): Command {
    const match = /^\/([a-z]+)(@\w+)?(\s|$)/i.exec(text.trim());
    if (!match) {
        return null;
    }
    const name = match[1].toLowerCase();
    return name === 'start' || name === 'unlink' || name === 'new' || name === 'help' ? name : 'help';
}

/** Splits an answer at line breaks into pieces a messenger accepts (each adapter gives its own limit). */
export function splitText(text: string, max: number): string[] {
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

/** Who a linked chat acts as (D-78): a partner's contact, and the contact's account at the time of the message. */
export interface Partner {
    contactId: string;
    accountId: string;
    /** The contact's first name, for the gateway's own messages (D-85); absent when the contact has none. */
    firstName?: string | null;
}

/** An agent session variable as the Agent API takes it. */
export interface SessionVariable {
    name: string;
    type: 'Text';
    value: string;
}

const WEEKDAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

/**
 * Today, the rest of this week and the next two weeks, Monday to Sunday, with their weekdays, in UTC like the ERP's
 * delivery check (D-85). The weeks are named, so the agent looks "next Tuesday" up instead of working dates out: a
 * model counted "next week" from the wrong Monday when it had only a list of days.
 */
export function deliveryCalendar(now: Date): string {
    const today = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate());
    const day = (offset: number) => {
        const date = new Date(today + offset * 86_400_000);
        return `${WEEKDAYS[date.getUTCDay()]} ${date.toISOString().slice(0, 10)}`;
    };
    const days = (from: number, to: number) => Array.from({ length: to - from + 1 }, (_, i) => day(from + i)).join(', ');
    // Days until Sunday: 0 on a Sunday, 6 on a Monday.
    const restOfWeek = (7 - new Date(today).getUTCDay()) % 7;
    const thisWeek = restOfWeek ? ` Rest of this week: ${days(1, restOfWeek)}.` : ' Today is the last day of this week.';
    return (
        `Today is ${day(0)}.${thisWeek}` +
        ` Next week: ${days(restOfWeek + 1, restOfWeek + 7)}.` +
        ` The week after: ${days(restOfWeek + 8, restOfWeek + 14)}.`
    );
}

/**
 * The variables a new agent session gets (D-78, D-80, D-85): the partner from the link, the channel, the messenger's
 * language as a primary language code (uk, en), or empty when the messenger sends none or something else, and the
 * delivery calendar.
 */
export function sessionVariables(partner: Partner, channel: string, languageCode?: string, now: Date = new Date()): SessionVariable[] {
    return [
        { name: 'partner_account_id', type: 'Text', value: partner.accountId },
        { name: 'partner_contact_id', type: 'Text', value: partner.contactId },
        { name: 'partner_language', type: 'Text', value: primaryLanguage(languageCode) },
        { name: 'conversation_channel', type: 'Text', value: channel },
        { name: 'delivery_calendar', type: 'Text', value: deliveryCalendar(now) }
    ];
}

/** The primary language code of a messenger's language (uk-UA gives uk), or empty when there is none. */
export function primaryLanguage(languageCode?: string): string {
    const primary = (languageCode ?? '').toLowerCase().split(/[-_]/)[0];
    return /^[a-z]{2,3}$/.test(primary) ? primary : '';
}

export interface ChatState {
    sessionId?: string;
    contactId?: string;
    accountId?: string;
    lastActivity?: number;
    sequenceId?: number;
}

/** A session is reused only for the same contact in the same account and while it is fresh. */
export function canReuseSession(state: ChatState, partner: Partner, now: number): boolean {
    return Boolean(
        state.sessionId &&
            state.contactId === partner.contactId &&
            state.accountId === partner.accountId &&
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

/**
 * Short texts of the gateway itself (D-85): Ukrainian or English by the messenger's language, and both, Ukrainian
 * first, when the messenger sends none (Slack). The linked message names the contact when the link gives a first name;
 * the help names the commands with the messenger's prefix, none in Slack, whose slash belongs to its own commands.
 */
export function botText(key: 'welcome' | 'notLinked' | 'linked' | 'badCode' | 'tooManyCodes' | 'unlinked' | 'notLinkedYet' | 'newSession' | 'help' | 'error', lang?: string, firstName?: string | null, commandPrefix = '/'): string {
    const name = firstName?.trim();
    const p = commandPrefix;
    const texts: Record<typeof key, [string, string]> = {
        welcome: [
            'Hi! I am the distributor\'s partner assistant. To start, send me the one-time code your account manager gave you.',
            'Вітаю! Я помічник дистриб\'ютора для партнерів. Щоб почати, надішліть одноразовий код від вашого менеджера.'
        ],
        notLinked: [
            'This chat is not linked to you yet. Ask your account manager for a one-time code and send it here.',
            'Цей чат ще не прив\'язаний до вас. Попросіть у менеджера одноразовий код і надішліть його сюди.'
        ],
        linked: [
            `${name ? `Done, ${name}` : 'Done'}: this chat is now linked to you. How can I help? You can ask about orders, stock, returns, your credit or place an order.`,
            `${name ? `Готово, ${name}` : 'Готово'}: цей чат тепер прив\'язано до вас. Чим допомогти? Питайте про замовлення, склад, повернення, кредит або зробіть замовлення.`
        ],
        badCode: [
            'That code is not valid or has expired. Ask your account manager for a new one.',
            'Код недійсний або протермінований. Попросіть у менеджера новий.'
        ],
        tooManyCodes: [
            'Too many attempts. Please try again in an hour.',
            'Забагато спроб. Спробуйте, будь ласка, за годину.'
        ],
        unlinked: ['This chat is no longer linked to you.', 'Цей чат більше не прив\'язаний до вас.'],
        notLinkedYet: ['This chat is not linked to anyone.', 'Цей чат ні до кого не прив\'язаний.'],
        newSession: ['Starting a new conversation.', 'Починаємо нову розмову.'],
        help: [
            `Commands: ${p}new starts a new conversation, ${p}unlink unlinks this chat. Otherwise just write your question.`,
            `Команди: ${p}new — нова розмова, ${p}unlink — відв'язати чат. Або просто напишіть питання.`
        ],
        error: ['Sorry, something went wrong. Please try again in a moment.', 'Вибачте, щось пішло не так. Спробуйте за хвилину.']
    };
    const [english, ukrainian] = texts[key];
    const language = primaryLanguage(lang);
    if (!language) {
        return `${ukrainian}\n\n${english}`;
    }
    return language === 'uk' ? ukrainian : english;
}
