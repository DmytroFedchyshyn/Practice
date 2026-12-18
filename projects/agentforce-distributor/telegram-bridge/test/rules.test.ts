import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import {
    agentText,
    asLinkCode,
    botText,
    canReuseSession,
    chatHash,
    commandOf,
    isSameSecret,
    readUpdate,
    SESSION_IDLE_MS,
    splitForTelegram
} from '../lambda/rules';

describe('chatHash', () => {
    it('is the lower-case hex SHA-256 of the chat id, the same for number and text', () => {
        assert.match(chatHash(123456789), /^[0-9a-f]{64}$/);
        assert.equal(chatHash(123456789), chatHash('123456789'));
        assert.notEqual(chatHash(1), chatHash(2));
    });
});

describe('isSameSecret', () => {
    it('accepts only the exact secret', () => {
        assert.equal(isSameSecret('s3cret-value', 's3cret-value'), true);
        assert.equal(isSameSecret('s3cret-valuX', 's3cret-value'), false);
        assert.equal(isSameSecret('short', 's3cret-value'), false);
        assert.equal(isSameSecret(undefined, 's3cret-value'), false);
    });
});

describe('asLinkCode', () => {
    it('reads a code as the partner types it', () => {
        assert.equal(asLinkCode(' 7kq2-mxrt '), '7KQ2MXRT');
        assert.equal(asLinkCode('7KQ2 MXRT'), '7KQ2MXRT');
    });
    it('does not take ordinary text for a code', () => {
        assert.equal(asLinkCode('What is my credit?'), null);
        assert.equal(asLinkCode('DST-1001'), null);
        assert.equal(asLinkCode('7KQ2MXR0'), null, 'zero is not in the alphabet');
    });
});

describe('commandOf', () => {
    it('knows the bot commands, also addressed to the bot', () => {
        assert.equal(commandOf('/start'), 'start');
        assert.equal(commandOf('/unlink@dst_partner_practice_bot'), 'unlink');
        assert.equal(commandOf('/NEW'), 'new');
        assert.equal(commandOf('/whatever'), 'help');
        assert.equal(commandOf('order 2 drills'), null);
    });
});

describe('readUpdate', () => {
    const update = (chatType: string, text: unknown) => ({
        update_id: 7,
        message: { chat: { id: 42, type: chatType }, from: { language_code: 'uk' }, text }
    });
    it('reads a private text message', () => {
        assert.deepEqual(readUpdate(update('private', 'Hi')), { updateId: 7, chatId: 42, text: 'Hi', languageCode: 'uk' });
    });
    it('ignores groups, stickers, edits and junk', () => {
        assert.equal(readUpdate(update('group', 'Hi')), null);
        assert.equal(readUpdate(update('private', undefined)), null);
        assert.equal(readUpdate({ update_id: 8, edited_message: { chat: { id: 1, type: 'private' }, text: 'x' } }), null);
        assert.equal(readUpdate('nonsense'), null);
    });
    it('cuts very long texts', () => {
        assert.equal(readUpdate(update('private', 'a'.repeat(5000)))?.text.length, 2000);
    });
});

describe('splitForTelegram', () => {
    it('keeps a short answer whole', () => {
        assert.deepEqual(splitForTelegram('one\ntwo'), ['one\ntwo']);
    });
    it('splits at line breaks and cuts a line that is too long', () => {
        const pieces = splitForTelegram(['a'.repeat(6), 'b'.repeat(6), 'c'.repeat(14)].join('\n'), 10);
        assert.deepEqual(pieces, ['aaaaaa', 'bbbbbb', 'cccccccccc', 'cccc']);
        assert.ok(pieces.every((p) => p.length <= 10));
    });
});

describe('canReuseSession', () => {
    const now = 1_000_000_000;
    it('reuses a fresh session of the same account', () => {
        assert.equal(canReuseSession({ sessionId: 's', accountId: 'A', lastActivity: now - 1000 }, 'A', now), true);
    });
    it('starts again for another account, a stale session or none', () => {
        assert.equal(canReuseSession({ sessionId: 's', accountId: 'A', lastActivity: now }, 'B', now), false);
        assert.equal(canReuseSession({ sessionId: 's', accountId: 'A', lastActivity: now - SESSION_IDLE_MS }, 'A', now), false);
        assert.equal(canReuseSession({}, 'A', now), false);
    });
});

describe('agentText', () => {
    it('joins the answer messages and skips empty ones', () => {
        assert.equal(agentText({ messages: [{ message: ' Hello ' }, { message: '' }, { message: 'Bye' }] }), 'Hello\n\nBye');
        assert.equal(agentText({}), '');
    });
});

describe('botText', () => {
    it('answers in Ukrainian for a Ukrainian Telegram and in English otherwise', () => {
        assert.match(botText('notLinked', 'uk'), /код/);
        assert.match(botText('notLinked', 'en'), /code/);
        assert.match(botText('notLinked'), /code/);
    });
});
