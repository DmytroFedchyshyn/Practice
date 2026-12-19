// The contract every messenger adapter fulfils (D-75). The core knows only this; a new messenger is one adapter file
// and one entry in channels/index.ts, with no change to the core, the queue or Salesforce.
import { createHash } from 'node:crypto';

/** Values of Messenger_Link__c.Channel__c in Salesforce. */
export type ChannelName = 'Telegram' | 'WhatsApp' | 'Slack';

/** One inbound message in the gateway's own shape, whatever messenger it came from. */
export interface InboundMessage {
    channel: ChannelName;
    /** The messenger's id of the message, for dropping repeats. */
    messageId: string;
    /** The messenger's address to answer to (a chat id, a phone number). Kept only in the queue, never stored. */
    replyTo: string;
    /** SHA-256 of channel and user: all that Salesforce and the gateway's table ever see of a user. */
    userHash: string;
    text: string;
    languageCode?: string;
}

export interface HttpRequest {
    method: string;
    headers: Record<string, string | undefined>;
    query: Record<string, string | undefined>;
    body: string;
}

/** An answer the public entry sends back as it is, for a messenger's own handshake. */
export interface HttpAnswer {
    statusCode: number;
    body?: string;
}

export interface ChannelAdapter {
    readonly name: ChannelName;
    /** A messenger's setup check, such as WhatsApp's GET with hub.challenge or Slack's url_verification; undefined when the request is not one. */
    handshake?(request: HttpRequest): Promise<HttpAnswer | undefined>;
    /** True when the request really comes from the messenger (a secret header, a signature). */
    verify(request: HttpRequest): Promise<boolean>;
    /** The messages to handle; empty for anything to ignore (groups, media, status updates). */
    parse(request: HttpRequest): InboundMessage[];
    send(replyTo: string, text: string): Promise<void>;
    /** Shows the user that an answer is coming; some messengers need the message, not only the chat. */
    showTyping(message: InboundMessage): Promise<void>;
}

/** The user's hash includes the channel, so ids of two messengers can never meet in Salesforce's unique field. */
export function userHash(channel: ChannelName, userId: string | number): string {
    return createHash('sha256').update(`${channel.toLowerCase()}:${userId}`).digest('hex');
}
