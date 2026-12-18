import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import {
    ErpError,
    checkIdempotencyKey,
    isOrderNumber,
    newOrderNumber,
    parseOrderRequest,
    priceLines,
    requestHash,
    isDeliveryDate
} from '../lambda/erp';

function errorCode(fn: () => unknown): string {
    try {
        fn();
    } catch (error) {
        assert.ok(error instanceof ErpError);
        return error.code;
    }
    assert.fail('expected an ErpError');
}

describe('parseOrderRequest', () => {
    it('accepts a valid order and fills a missing reference with null', () => {
        const request = parseOrderRequest({ partnerCode: 'BOR-001', lines: [{ productCode: 'DST-1001', quantity: 2 }] });
        assert.deepEqual(request, {
            partnerCode: 'BOR-001',
            customerReference: null,
            lines: [{ productCode: 'DST-1001', quantity: 2 }]
        });
    });

    it('drops fields it does not know', () => {
        const request = parseOrderRequest({
            partnerCode: 'BOR-001',
            price: 1,
            lines: [{ productCode: 'DST-1001', quantity: 1, unitPrice: 0.01 }]
        });
        assert.deepEqual(request.lines, [{ productCode: 'DST-1001', quantity: 1 }]);
    });

    it('keeps the channel and the person who placed the order (D-80)', () => {
        const request = parseOrderRequest({
            partnerCode: 'BOR-001',
            lines: [{ productCode: 'DST-1001', quantity: 1 }],
            channel: 'Telegram',
            placedBy: { contactId: '003bm00002CGSoPAAX', name: ' Olena Hrytsenko ' }
        });
        assert.equal(request.channel, 'Telegram');
        assert.deepEqual(request.placedBy, { contactId: '003bm00002CGSoPAAX', name: 'Olena Hrytsenko' });
    });

    it('refuses a bad channel or person', () => {
        const order = { partnerCode: 'BOR-001', lines: [{ productCode: 'DST-1001', quantity: 1 }] };
        assert.equal('INVALID_REQUEST', errorCode(() => parseOrderRequest({ ...order, channel: '<script>' })));
        assert.equal('INVALID_REQUEST', errorCode(() => parseOrderRequest({ ...order, placedBy: { contactId: 'x', name: 'A' } })));
        assert.equal(
            'INVALID_REQUEST',
            errorCode(() => parseOrderRequest({ ...order, placedBy: { contactId: '003bm00002CGSoPAAX', name: '' } }))
        );
    });

    it('keeps a requested delivery date from tomorrow to 90 days ahead', () => {
        const today = new Date('2026-12-19T10:00:00Z');
        const order = { partnerCode: 'BOR-001', lines: [{ productCode: 'DST-1001', quantity: 1 }] };
        assert.equal(parseOrderRequest({ ...order, requestedDeliveryDate: '2026-12-23' }, today).requestedDeliveryDate, '2026-12-23');
        assert.equal(isDeliveryDate('2026-12-20', today), true);
        assert.equal(isDeliveryDate('2027-03-19', today), true, '90 days ahead');
        assert.equal(isDeliveryDate('2027-03-20', today), false, '91 days ahead');
        assert.equal(isDeliveryDate('2026-12-19', today), false, 'today');
        assert.equal(isDeliveryDate('2026-02-30', today), false, 'no such day');
        assert.equal(isDeliveryDate('next week', today), false);
        assert.equal(
            'INVALID_DELIVERY_DATE',
            errorCode(() => parseOrderRequest({ ...order, requestedDeliveryDate: '2026-12-18' }, today))
        );
    });

    it('hashes an order without channel and person as before', () => {
        const order = { partnerCode: 'BOR-001', customerReference: 'PO-1', lines: [{ productCode: 'DST-1001', quantity: 1 }] };
        assert.equal(requestHash(parseOrderRequest(order)), requestHash(order as never));
        assert.notEqual(requestHash(parseOrderRequest({ ...order, channel: 'Telegram' })), requestHash(order as never));
    });

    it('refuses bad input with a code', () => {
        assert.equal('INVALID_REQUEST', errorCode(() => parseOrderRequest(null)));
        assert.equal('INVALID_REQUEST', errorCode(() => parseOrderRequest({ partnerCode: 'bor-1', lines: [] })));
        assert.equal('INVALID_REQUEST', errorCode(() => parseOrderRequest({ partnerCode: 'BOR-001', lines: [] })));
        assert.equal(
            'UNKNOWN_PRODUCT',
            errorCode(() => parseOrderRequest({ partnerCode: 'BOR-001', lines: [{ productCode: 'X', quantity: 1 }] }))
        );
        assert.equal(
            'INVALID_REQUEST',
            errorCode(() =>
                parseOrderRequest({ partnerCode: 'BOR-001', lines: [{ productCode: 'DST-1001', quantity: 1.5 }] })
            )
        );
        assert.equal(
            'INVALID_REQUEST',
            errorCode(() =>
                parseOrderRequest({
                    partnerCode: 'BOR-001',
                    lines: [
                        { productCode: 'DST-1001', quantity: 1 },
                        { productCode: 'DST-1001', quantity: 2 }
                    ]
                })
            )
        );
    });
});

describe('priceLines', () => {
    it('prices from the catalogue and rounds to cents', () => {
        const { lines, totalAmount } = priceLines([
            { productCode: 'DST-1002', quantity: 3 },
            { productCode: 'DST-3001', quantity: 7 }
        ]);
        assert.equal(268.5, lines[0].lineAmount);
        assert.equal(131.25, lines[1].lineAmount);
        assert.equal(399.75, totalAmount);
    });
});

describe('idempotency', () => {
    it('gives the same hash to the same request and another to a changed one', () => {
        const a = parseOrderRequest({ partnerCode: 'BOR-001', lines: [{ productCode: 'DST-1001', quantity: 2 }] });
        const b = parseOrderRequest({ partnerCode: 'BOR-001', lines: [{ productCode: 'DST-1001', quantity: 2 }] });
        const c = parseOrderRequest({ partnerCode: 'BOR-001', lines: [{ productCode: 'DST-1001', quantity: 3 }] });
        assert.equal(requestHash(a), requestHash(b));
        assert.notEqual(requestHash(a), requestHash(c));
    });

    it('requires a usable key', () => {
        assert.equal('INVALID_IDEMPOTENCY_KEY', errorCode(() => checkIdempotencyKey(undefined)));
        assert.equal('INVALID_IDEMPOTENCY_KEY', errorCode(() => checkIdempotencyKey('short')));
        assert.equal('a1b2c3d4-e5f6', checkIdempotencyKey('a1b2c3d4-e5f6'));
    });
});

describe('newOrderNumber', () => {
    it('has the date and a five-character suffix', () => {
        const number = newOrderNumber(new Date('2026-12-18T10:00:00Z'), () => 0);
        assert.equal('SO-261218-AAAAA', number);
        assert.ok(isOrderNumber(number));
    });
});
