import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { describe, it } from 'node:test';
import { userHash } from '../lambda/core/channel';
import { asGatewayCommand, hasValidSignature, parseEvent } from '../lambda/channels/slack';

const sign = (body: string, timestamp: string, secret = 'signing-secret') =>
    'v0=' + createHmac('sha256', secret).update(`v0:${timestamp}:${body}`).digest('hex');

const dm = (event: Record<string, unknown>) => ({
    type: 'event_callback',
    team_id: 'T123',
    event_id: 'Ev123',
    event: { type: 'message', channel: 'D456', channel_type: 'im', user: 'U789', ts: '1.0', text: 'Привіт', ...event }
});

describe('hasValidSignature', () => {
    const body = '{"type":"event_callback"}';
    const now = 1_800_000_000;
    const ts = String(now);
    it('accepts the HMAC of v0:timestamp:body with the signing secret', () => {
        assert.equal(hasValidSignature(body, ts, sign(body, ts), 'signing-secret', now), true);
    });
    it('refuses another body or secret, a stale or missing timestamp and a bare digest', () => {
        assert.equal(hasValidSignature(body + ' ', ts, sign(body, ts), 'signing-secret', now), false);
        assert.equal(hasValidSignature(body, ts, sign(body, ts, 'other'), 'signing-secret', now), false);
        assert.equal(hasValidSignature(body, ts, sign(body, ts), 'signing-secret', now + 301), false, 'replayed after five minutes');
        assert.equal(hasValidSignature(body, undefined, sign(body, ts), 'signing-secret', now), false);
        assert.equal(hasValidSignature(body, ts, sign(body, ts).slice(3), 'signing-secret', now), false);
        assert.equal(hasValidSignature(body, ts, sign(body, ts), '', now), false);
    });
});

describe('parseEvent', () => {
    it('reads a direct message, keyed by workspace and user, answered in its channel', () => {
        assert.deepEqual(parseEvent(dm({})), [
            { channel: 'Slack', messageId: 'Ev123', replyTo: 'D456', userHash: userHash('Slack', 'T123:U789'), text: 'Привіт' }
        ]);
    });
    it('ignores bots, edits, channels, empty text and other envelopes', () => {
        assert.deepEqual(parseEvent(dm({ bot_id: 'B1' })), []);
        assert.deepEqual(parseEvent(dm({ subtype: 'message_changed' })), []);
        assert.deepEqual(parseEvent(dm({ channel_type: 'channel' })), []);
        assert.deepEqual(parseEvent(dm({ text: ' ' })), []);
        assert.deepEqual(parseEvent({ type: 'url_verification', challenge: 'x' }), []);
        assert.deepEqual(parseEvent(null), []);
    });
    it('turns the plain words new, unlink, help and start into gateway commands', () => {
        assert.equal(parseEvent(dm({ text: 'New' }))[0].text, '/new');
        assert.equal(asGatewayCommand(' unlink '), '/unlink');
        assert.equal(asGatewayCommand('new order please'), 'new order please');
    });
});
