// The gateway's one Salesforce connection (D-74, D-75): a client credentials token as the API-only gateway user, the
// messenger link REST resource, and the Agentforce Agent API. The same for every messenger.
import type { ChannelName } from './channel';
import type { Partner } from './rules';
import type { SalesforceSettings as Secrets } from './secrets';

const AGENT_API = 'https://api.salesforce.com/einstein/ai-agent/v1';
/** The Agent API answers within 120 seconds or with 500; wait a little longer than that. */
const AGENT_TIMEOUT_MS = 125_000;

export class SalesforceError extends Error {
    readonly status: number;
    constructor(status: number, message: string) {
        super(message);
        this.status = status;
    }
}

let token: { value: string; expiresAt: number } | undefined;

/** A fresh token is fetched after 25 minutes or after a 401; the bridge never stores one. */
async function accessToken(secrets: Secrets, refresh = false): Promise<string> {
    if (!refresh && token && token.expiresAt > Date.now()) {
        return token.value;
    }
    const response = await fetch(`${secrets.myDomainUrl}/services/oauth2/token`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({
            grant_type: 'client_credentials',
            client_id: secrets.clientId,
            client_secret: secrets.clientSecret
        })
    });
    if (!response.ok) {
        // The body names the problem (for example invalid_client); it holds no secret.
        throw new SalesforceError(response.status, `Token request failed: ${await response.text()}`);
    }
    const body = (await response.json()) as { access_token: string };
    token = { value: body.access_token, expiresAt: Date.now() + 25 * 60 * 1000 };
    return token.value;
}

async function call(secrets: Secrets, url: string, init: RequestInit, timeoutMs = 20_000): Promise<Response> {
    for (const refresh of [false, true]) {
        const response = await fetch(url, {
            ...init,
            headers: { ...(init.headers as Record<string, string>), Authorization: `Bearer ${await accessToken(secrets, refresh)}` },
            signal: AbortSignal.timeout(timeoutMs)
        });
        if (response.status !== 401) {
            return response;
        }
    }
    throw new SalesforceError(401, 'Salesforce refused the token twice');
}

export type LinkAnswer = Partner | { errorCode: string };

/** True when the link resource named a contact: the chat is linked (or was, for an unlink). */
export function isLinked(answer: LinkAnswer): answer is Partner {
    return 'contactId' in answer && Boolean(answer.contactId);
}

/** GET or POST /services/apexrest/messenger-links/v1. */
export async function linkResource(secrets: Secrets, request: { action: 'find' | 'redeem' | 'unlink'; channel: ChannelName; userHash: string; code?: string }): Promise<LinkAnswer> {
    const base = `${secrets.myDomainUrl}/services/apexrest/messenger-links/v1`;
    const response =
        request.action === 'find'
            ? await call(secrets, `${base}?${new URLSearchParams({ channel: request.channel, userHash: request.userHash })}`, { method: 'GET' })
            : await call(secrets, base, {
                  method: 'POST',
                  headers: { 'Content-Type': 'application/json' },
                  body: JSON.stringify({ action: request.action, channel: request.channel, userHash: request.userHash, code: request.code })
              });
    if (response.status === 200 || response.status === 400 || response.status === 404) {
        return (await response.json()) as LinkAnswer;
    }
    throw new SalesforceError(response.status, `Link resource answered ${response.status}: ${await response.text()}`);
}

/**
 * Starts an agent session for one partner; the contact and account come from the link, never from the chat. The agent
 * gets the account only until it declares a variable for the contact.
 */
export async function startSession(secrets: Secrets, partner: Partner, externalSessionKey: string): Promise<{ sessionId: string; welcome: unknown }> {
    const response = await call(
        secrets,
        `${AGENT_API}/agents/${secrets.agentId}/sessions`,
        {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                externalSessionKey,
                instanceConfig: { endpoint: secrets.myDomainUrl },
                streamingCapabilities: { chunkTypes: ['Text'] },
                bypassUser: true,
                variables: [{ name: 'partner_account_id', type: 'Text', value: partner.accountId }]
            })
        },
        AGENT_TIMEOUT_MS
    );
    if (!response.ok) {
        throw new SalesforceError(response.status, `Start session answered ${response.status}: ${await response.text()}`);
    }
    const body = (await response.json()) as { sessionId: string };
    return { sessionId: body.sessionId, welcome: body };
}

/** Sends one message and waits for the whole answer (synchronous endpoint). */
export async function sendMessage(secrets: Secrets, sessionId: string, sequenceId: number, text: string): Promise<unknown> {
    const response = await call(
        secrets,
        `${AGENT_API}/sessions/${sessionId}/messages`,
        {
            method: 'POST',
            headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
            body: JSON.stringify({ message: { sequenceId, type: 'Text', text } })
        },
        AGENT_TIMEOUT_MS
    );
    if (!response.ok) {
        throw new SalesforceError(response.status, `Send message answered ${response.status}: ${await response.text()}`);
    }
    return response.json();
}

export async function endSession(secrets: Secrets, sessionId: string): Promise<void> {
    try {
        await call(secrets, `${AGENT_API}/sessions/${sessionId}`, {
            method: 'DELETE',
            headers: { 'x-session-end-reason': 'UserRequest' }
        });
    } catch (error) {
        // An expired session cannot be ended; the next one starts regardless.
        console.warn(JSON.stringify({ message: 'End session failed', error: String(error) }));
    }
}
