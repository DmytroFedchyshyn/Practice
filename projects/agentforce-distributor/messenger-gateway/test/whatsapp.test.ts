import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { describe, it } from 'node:test';
import { userHash } from '../lambda/core/channel';
import { answerHandshake, hasValidSignature, languageFromNumber, parseNotification } from '../lambda/channels/whatsapp';

const notification = (value: Record<string, unknown>) => ({
    object: 'whatsapp_business_account',
    entry: [{ id: 'WABA', changes: [{ field: 'messages', value: { messaging_product: 'whatsapp', metadata: { phone_number_id: '111' }, ...value } }] }]
});

describe('hasValidSignature', () => {
    const body = '{"object":"whatsapp_business_account"}';
    const signature = 'sha256=' + createHmac('sha256', 'app-secret').update(body).digest('hex');
    it('accepts the HMAC of the raw body with the app secret', () => {
        assert.equal(hasValidSignature(body, signature, 'app-secret'), true);
    });
    it('refuses another body, another secret, a bare digest or none', () => {
        assert.equal(hasValidSignature(body + ' ', signature, 'app-secret'), false);
        assert.equal(hasValidSignature(body, signature, 'other-secret'), false);
        assert.equal(hasValidSignature(body, signature.slice(7), 'app-secret'), false);
        assert.equal(hasValidSignature(body, undefined, 'app-secret'), false);
        assert.equal(hasValidSignature(body, signature, ''), false);
    });
});

describe('answerHandshake', () => {
    it('returns the challenge for the right verify token only', () => {
        assert.deepEqual(answerHandshake({ 'hub.mode': 'subscribe', 'hub.verify_token': 'vt', 'hub.challenge': '1158201444' }, 'vt'), {
            statusCode: 200,
            body: '1158201444'
        });
        assert.deepEqual(answerHandshake({ 'hub.mode': 'subscribe', 'hub.verify_token': 'nope', 'hub.challenge': '1' }, 'vt'), { statusCode: 403 });
        assert.deepEqual(answerHandshake({ 'hub.mode': 'subscribe', 'hub.verify_token': 'vt', 'hub.challenge': '1' }, ''), { statusCode: 403 });
    });
    it('is not a handshake without hub parameters', () => {
        assert.equal(answerHandshake({}, 'vt'), undefined);
    });
});

describe('parseNotification', () => {
    it('reads a text message with the sender as the address to answer', () => {
        const [message] = parseNotification(
            notification({
                contacts: [{ profile: { name: 'Olena' }, wa_id: '380501112233' }],
                messages: [{ from: '380501112233', id: 'wamid.ABC', timestamp: '1', type: 'text', text: { body: 'Привіт' } }]
            })
        );
        assert.deepEqual(message, {
            channel: 'WhatsApp',
            messageId: 'wamid.ABC',
            replyTo: '380501112233',
            userHash: userHash('WhatsApp', '380501112233'),
            text: 'Привіт',
            languageCode: 'uk'
        });
    });
    it('ignores statuses, media, empty text and other objects', () => {
        assert.deepEqual(parseNotification(notification({ statuses: [{ id: 'wamid.X', status: 'delivered', recipient_id: '1' }] })), []);
        assert.deepEqual(parseNotification(notification({ messages: [{ from: '4915112345678', id: 'wamid.I', type: 'image', image: {} }] })), []);
        assert.deepEqual(parseNotification(notification({ messages: [{ from: '4915112345678', id: 'wamid.E', type: 'text', text: { body: ' ' } }] })), []);
        assert.deepEqual(parseNotification({ object: 'page', entry: [] }), []);
        assert.deepEqual(parseNotification(null), []);
    });
    it('reads every text message of a batched notification', () => {
        const messages = parseNotification(
            notification({
                messages: [
                    { from: '4915112345678', id: 'wamid.1', type: 'text', text: { body: 'one' } },
                    { from: '4915112345678', id: 'wamid.2', type: 'text', text: { body: 'two' } }
                ]
            })
        );
        assert.deepEqual(messages.map((m) => m.messageId), ['wamid.1', 'wamid.2']);
        assert.equal(messages[0].languageCode, undefined, 'No language guessed for a German number');
    });
});

describe('languageFromNumber', () => {
    it('guesses Ukrainian for +380 only', () => {
        assert.equal(languageFromNumber('380501112233'), 'uk');
        assert.equal(languageFromNumber('48501112233'), undefined);
    });
});
