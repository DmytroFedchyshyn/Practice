// Slack adapter (D-83), through a Slack app's Events API: checks X-Slack-Signature (HMAC-SHA256 of
// "v0:<timestamp>:<raw body>" with the signing secret, timestamp within five minutes) on every request, answers the
// url_verification challenge, reads direct messages to the bot, and answers with chat.postMessage. Messages from bots,
// edits and other subtypes are ignored. Slack shows no typing indicator for a plain bot, so there is none.
import { createHmac } from 'node:crypto';
import type { ChannelAdapter, HttpAnswer, HttpRequest, InboundMessage } from '../core/channel';
import { userHash } from '../core/channel';
import { isSameSecret, splitText } from '../core/rules';
import { readFolder } from '../core/secrets';

/** Slack advises at most 4,000 characters for best results. */
export const MAX_TEXT = 3900;
export const MAX_CLOCK_SKEW_SECONDS = 5 * 60;

// The public entry reads only the signing secret; only the conversation function reads the bot token.
const signingSecret = async () => (await readFolder('slack', ['signing-secret']))['signing-secret'];
const botToken = async () => (await readFolder('slack', ['bot-token']))['bot-token'];

/** v0=<hex HMAC-SHA256 of "v0:<timestamp>:<body>">, with a timestamp no more than five minutes from now. */
export function hasValidSignature(
    body: string,
    timestamp: string | undefined,
    signature: string | undefined,
    secret: string,
    nowSeconds: number = Math.floor(Date.now() / 1000)
): boolean {
    if (!secret || !timestamp || !/^[0-9]{9,11}$/.test(timestamp) || !signature?.startsWith('v0=')) {
        return false;
    }
    if (Math.abs(nowSeconds - Number(timestamp)) > MAX_CLOCK_SKEW_SECONDS) {
        return false;
    }
    const expected = createHmac('sha256', secret).update(`v0:${timestamp}:${body}`, 'utf8').digest('hex');
    return isSameSecret(signature.slice(3), expected);
}

const header = (request: HttpRequest, name: string) => request.headers[name] ?? request.headers[name.toLowerCase()];

/** Slack's slash is taken by its own commands, so the gateway's commands also work as plain words. */
export function asGatewayCommand(text: string): string {
    const word = text.trim().toLowerCase();
    return ['new', 'unlink', 'help', 'start'].includes(word) ? `/${word}` : text;
}

/** Direct messages from people to the bot; one event per delivery. */
export function parseEvent(envelope: unknown): InboundMessage[] {
    const e = envelope as Record<string, any>;
    const event = e?.event;
    if (e?.type !== 'event_callback' || event?.type !== 'message' || event.channel_type !== 'im') {
        return [];
    }
    if (event.subtype || event.bot_id || event.bot_profile) {
        return [];
    }
    if (typeof e.team_id !== 'string' || typeof event.user !== 'string' || typeof event.channel !== 'string') {
        return [];
    }
    if (typeof event.text !== 'string' || event.text.trim() === '') {
        return [];
    }
    return [
        {
            channel: 'Slack',
            // event_id is unique across workspaces, so a retried delivery is dropped as a repeat.
            messageId: typeof e.event_id === 'string' ? e.event_id : `${event.channel}:${event.ts}`,
            replyTo: event.channel,
            // A Slack user id is unique only within a workspace.
            userHash: userHash('Slack', `${e.team_id}:${event.user}`),
            text: asGatewayCommand(event.text).slice(0, 2000)
        }
    ];
}

async function slackCall(method: string, body: Record<string, unknown>): Promise<void> {
    const response = await fetch(`https://slack.com/api/${method}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=utf-8', Authorization: `Bearer ${await botToken()}` },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(10_000)
    });
    // Slack answers 200 with ok false for most errors.
    const answer = (await response.json().catch(() => ({}))) as { ok?: boolean; error?: string };
    if (!response.ok || answer.ok !== true) {
        throw new Error(`Slack ${method} failed with ${response.status}: ${answer.error ?? ''}`);
    }
}

export const slack: ChannelAdapter = {
    name: 'Slack',

    async handshake(request: HttpRequest): Promise<HttpAnswer | undefined> {
        let body: Record<string, unknown>;
        try {
            body = JSON.parse(request.body);
        } catch {
            return undefined;
        }
        if (request.method !== 'POST' || body?.type !== 'url_verification') {
            return undefined;
        }
        if (!(await slack.verify(request)) || typeof body.challenge !== 'string') {
            return { statusCode: 401 };
        }
        return { statusCode: 200, body: body.challenge };
    },

    async verify(request: HttpRequest): Promise<boolean> {
        return (
            request.method === 'POST' &&
            hasValidSignature(
                request.body,
                header(request, 'x-slack-request-timestamp'),
                header(request, 'x-slack-signature'),
                await signingSecret()
            )
        );
    },

    parse(request: HttpRequest): InboundMessage[] {
        try {
            return parseEvent(JSON.parse(request.body));
        } catch {
            return [];
        }
    },

    async send(replyTo: string, text: string): Promise<void> {
        for (const piece of splitText(text, MAX_TEXT)) {
            await slackCall('chat.postMessage', { channel: replyTo, text: piece, unfurl_links: false, unfurl_media: false });
        }
    },

    async showTyping(): Promise<void> {
        // No typing indicator for a plain bot in a direct message.
    }
};
