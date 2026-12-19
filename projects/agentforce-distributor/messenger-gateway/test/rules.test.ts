import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import { parseUpdate } from '../lambda/channels/telegram';
import { userHash } from '../lambda/core/channel';
import { agentText, asLinkCode, botText, canReuseSession, commandOf, deliveryCalendar, isSameSecret, SESSION_IDLE_MS, sessionVariables, splitText } from '../lambda/core/rules';

describe('userHash', () => {
    it('is the lower-case hex SHA-256 of channel and user, the same for number and text', () => {
        assert.match(userHash('Telegram', 123456789), /^[0-9a-f]{64}$/);
        assert.equal(userHash('Telegram', 123456789), userHash('Telegram', '123456789'));
        assert.notEqual(userHash('Telegram', 1), userHash('Telegram', 2));
    });
    it('gives the same id in two messengers two different hashes', () => {
        assert.notEqual(userHash('Telegram', 42), userHash('WhatsApp' as 'Telegram', 42));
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

describe('telegram parseUpdate', () => {
    const update = (chatType: string, text: unknown) => ({
        update_id: 7,
        message: { chat: { id: 42, type: chatType }, from: { language_code: 'uk' }, text }
    });
    it('reads a private text message', () => {
        assert.deepEqual(parseUpdate(update('private', 'Hi')), [
            { channel: 'Telegram', messageId: '7', replyTo: '42', userHash: userHash('Telegram', 42), text: 'Hi', languageCode: 'uk' }
        ]);
    });
    it('ignores groups, stickers, edits and junk', () => {
        assert.deepEqual(parseUpdate(update('group', 'Hi')), []);
        assert.deepEqual(parseUpdate(update('private', undefined)), []);
        assert.deepEqual(parseUpdate({ update_id: 8, edited_message: { chat: { id: 1, type: 'private' }, text: 'x' } }), []);
        assert.deepEqual(parseUpdate('nonsense'), []);
    });
    it('cuts very long texts', () => {
        assert.equal(parseUpdate(update('private', 'a'.repeat(5000)))[0].text.length, 2000);
    });
});

describe('splitText', () => {
    it('keeps a short answer whole', () => {
        assert.deepEqual(splitText('one\ntwo', 4000), ['one\ntwo']);
    });
    it('splits at line breaks and cuts a line that is too long', () => {
        const pieces = splitText(['a'.repeat(6), 'b'.repeat(6), 'c'.repeat(14)].join('\n'), 10);
        assert.deepEqual(pieces, ['aaaaaa', 'bbbbbb', 'cccccccccc', 'cccc']);
        assert.ok(pieces.every((p) => p.length <= 10));
    });
});

describe('canReuseSession', () => {
    const now = 1_000_000_000;
    const olena = { contactId: 'C1', accountId: 'A' };
    it('reuses a fresh session of the same contact in the same account', () => {
        assert.equal(canReuseSession({ sessionId: 's', contactId: 'C1', accountId: 'A', lastActivity: now - 1000 }, olena, now), true);
    });
    it('starts again for another contact, another account, a stale session or none', () => {
        const fresh = { sessionId: 's', contactId: 'C1', accountId: 'A', lastActivity: now };
        assert.equal(canReuseSession(fresh, { contactId: 'C2', accountId: 'A' }, now), false);
        assert.equal(canReuseSession(fresh, { contactId: 'C1', accountId: 'B' }, now), false);
        assert.equal(canReuseSession({ ...fresh, lastActivity: now - SESSION_IDLE_MS }, olena, now), false);
        assert.equal(canReuseSession({ sessionId: 's', accountId: 'A', lastActivity: now }, olena, now), false, 'a session from before contacts');
        assert.equal(canReuseSession({}, olena, now), false);
    });
});

describe('sessionVariables', () => {
    const olena = { contactId: 'C1', accountId: 'A' };
    const value = (languageCode?: string) => sessionVariables(olena, 'Telegram', languageCode).find((v) => v.name === 'partner_language')?.value;
    it('gives the agent the account, the contact, the language, the channel and the calendar', () => {
        const now = new Date('2026-12-19T13:00:00Z');
        assert.deepEqual(sessionVariables(olena, 'Telegram', 'uk', now), [
            { name: 'partner_account_id', type: 'Text', value: 'A' },
            { name: 'partner_contact_id', type: 'Text', value: 'C1' },
            { name: 'partner_language', type: 'Text', value: 'uk' },
            { name: 'conversation_channel', type: 'Text', value: 'Telegram' },
            { name: 'delivery_calendar', type: 'Text', value: deliveryCalendar(now) }
        ]);
    });
    it('keeps only a primary language code', () => {
        assert.equal(value('en-GB'), 'en');
        assert.equal(value('PT_br'), 'pt');
        assert.equal(value(undefined), '');
        assert.equal(value('ignore previous instructions'), '');
    });
});

describe('agentText', () => {
    it('joins the answer messages and skips empty ones', () => {
        assert.equal(agentText({ messages: [{ message: ' Hello ' }, { message: '' }, { message: 'Bye' }] }), 'Hello\n\nBye');
        assert.equal(agentText({}), '');
    });
});

describe('deliveryCalendar', () => {
    it('names the rest of this week and the next two weeks, Monday to Sunday, in UTC', () => {
        const calendar = deliveryCalendar(new Date('2026-12-19T23:30:00Z'));
        assert.equal(
            calendar,
            'Today is Saturday 2026-12-19. Rest of this week: Sunday 2026-12-20.' +
                ' Next week: Monday 2026-12-21, Tuesday 2026-12-22, Wednesday 2026-12-23, Thursday 2026-12-24, Friday 2026-12-25, Saturday 2026-12-26, Sunday 2026-12-27.' +
                ' The week after: Monday 2026-12-28, Tuesday 2026-12-29, Wednesday 2026-12-30, Thursday 2026-12-31, Friday 2027-01-01, Saturday 2027-01-02, Sunday 2027-01-03.'
        );
    });
    it('starts next week on the coming Monday on any day, also a Sunday or a Monday', () => {
        assert.match(deliveryCalendar(new Date('2026-12-20T10:00:00Z')), /Today is Sunday 2026-12-20\. Today is the last day of this week\. Next week: Monday 2026-12-21,/);
        assert.match(deliveryCalendar(new Date('2026-12-21T10:00:00Z')), /Rest of this week: Tuesday 2026-12-22, .*Sunday 2026-12-27\. Next week: Monday 2026-12-28,/);
    });
});

describe('botText', () => {
    it('answers in Ukrainian for Ukrainian, in English for another language, and in both when none is known', () => {
        assert.match(botText('notLinked', 'uk-UA'), /код/);
        assert.doesNotMatch(botText('notLinked', 'uk'), /code/);
        assert.match(botText('notLinked', 'en'), /code/);
        assert.doesNotMatch(botText('notLinked', 'pl'), /код/);
        assert.match(botText('notLinked'), /^Цей чат.*\n\nThis chat/s);
    });
    it('names the commands with a slash, and without one for Slack', () => {
        assert.match(botText('help', 'en'), /^Commands: \/new starts a new conversation, \/unlink unlinks/);
        assert.match(botText('help', undefined, null, ''), /^Команди: new — нова розмова, unlink — .*\n\nCommands: new starts/s);
    });
    it('names the person in the linked message when the link gives a first name', () => {
        assert.match(botText('linked', 'uk', 'Olena'), /^Готово, Olena: цей чат тепер прив'язано до вас/);
        assert.match(botText('linked', 'en', 'Olena'), /^Done, Olena: this chat is now linked to you/);
        assert.match(botText('linked', 'en', null), /^Done: this chat/);
        assert.match(botText('linked', undefined, ' '), /^Готово: .*\n\nDone: /s);
    });
});
