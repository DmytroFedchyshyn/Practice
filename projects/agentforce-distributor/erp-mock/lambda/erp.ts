// Rules of the mock ERP that need no database: the catalogue, request checks and order totals.
// Everything here is invented and matches the Salesforce seed data (SeedData.cls).
import { createHash } from 'node:crypto';

export const CURRENCY = 'EUR';

/** Net unit price per product code, the same as the partner price book in Salesforce. */
export const PRICES: Readonly<Record<string, number>> = {
    'DST-1001': 129.0,
    'DST-1002': 89.5,
    'DST-1003': 214.0,
    'DST-2001': 74.9,
    'DST-2002': 96.0,
    'DST-2003': 32.4,
    'DST-3001': 18.75,
    'DST-3002': 27.3
};

/** Credit data loaded when the stack is created. KES-002 sits close to its limit, MAR-003 is blocked. */
export const SEED_PARTNERS = [
    { partnerCode: 'BOR-001', creditLimit: 50000, openBalance: 12400, blocked: false },
    { partnerCode: 'KES-002', creditLimit: 20000, openBalance: 18650, blocked: false },
    { partnerCode: 'MAR-003', creditLimit: 120000, openBalance: 35200, blocked: true }
] as const;

export const MAX_LINES = 20;
export const MAX_QUANTITY = 10000;
const PARTNER_CODE = /^[A-Z]{3}-\d{3}$/;
const IDEMPOTENCY_KEY = /^[A-Za-z0-9_-]{8,100}$/;
const ORDER_NUMBER = /^SO-\d{6}-[A-Z0-9]{5}$/;

export interface OrderLineRequest {
    productCode: string;
    quantity: number;
}

/** The partner's person who placed an order, as the CRM knows them (D-80). */
export interface PlacedBy {
    contactId: string;
    name: string;
}

export interface OrderRequest {
    partnerCode: string;
    customerReference: string | null;
    lines: OrderLineRequest[];
    /** Where the order came from, for example Telegram; absent, not null, when not sent, so old hashes still match. */
    channel?: string;
    placedBy?: PlacedBy;
    /** The day the partner would like the delivery, YYYY-MM-DD, from tomorrow to MAX_DELIVERY_DAYS ahead; absent when not asked for. */
    requestedDeliveryDate?: string;
}

export const MAX_DELIVERY_DAYS = 90;

export interface PricedLine extends OrderLineRequest {
    unitPrice: number;
    lineAmount: number;
}

/** An error the API returns as `{ error: { code, message } }` with an HTTP status. */
export class ErpError extends Error {
    readonly status: number;
    readonly code: string;

    constructor(status: number, code: string, message: string) {
        super(message);
        this.status = status;
        this.code = code;
    }
}

export function isPartnerCode(value: unknown): value is string {
    return typeof value === 'string' && PARTNER_CODE.test(value);
}

export function isOrderNumber(value: unknown): value is string {
    return typeof value === 'string' && ORDER_NUMBER.test(value);
}

export function checkIdempotencyKey(value: string | undefined): string {
    if (!value || !IDEMPOTENCY_KEY.test(value)) {
        throw new ErpError(
            400,
            'INVALID_IDEMPOTENCY_KEY',
            'The Idempotency-Key header is required: 8 to 100 letters, digits, "-" or "_".'
        );
    }
    return value;
}

/** Checks the body of POST /sales-orders and returns it in a canonical shape. */
export function parseOrderRequest(body: unknown, today: Date = new Date()): OrderRequest {
    const invalid = (message: string) => new ErpError(400, 'INVALID_REQUEST', message);
    if (typeof body !== 'object' || body === null) {
        throw invalid('The body must be a JSON object.');
    }
    const { partnerCode, customerReference, lines, channel, placedBy, requestedDeliveryDate } = body as Record<string, unknown>;
    if (!isPartnerCode(partnerCode)) {
        throw invalid('partnerCode must look like BOR-001.');
    }
    if (customerReference != null && (typeof customerReference !== 'string' || customerReference.length > 40)) {
        throw invalid('customerReference must be text of at most 40 characters.');
    }
    if (!Array.isArray(lines) || lines.length === 0 || lines.length > MAX_LINES) {
        throw invalid(`lines must hold 1 to ${MAX_LINES} lines.`);
    }
    const seen = new Set<string>();
    const parsed = lines.map((line: unknown, index: number) => {
        const { productCode, quantity } = (line ?? {}) as Record<string, unknown>;
        if (typeof productCode !== 'string' || !(productCode in PRICES)) {
            throw new ErpError(400, 'UNKNOWN_PRODUCT', `Line ${index + 1}: unknown product code.`);
        }
        if (seen.has(productCode)) {
            throw invalid(`Line ${index + 1}: ${productCode} is on the order twice.`);
        }
        seen.add(productCode);
        if (!Number.isInteger(quantity) || (quantity as number) < 1 || (quantity as number) > MAX_QUANTITY) {
            throw invalid(`Line ${index + 1}: quantity must be a whole number from 1 to ${MAX_QUANTITY}.`);
        }
        return { productCode, quantity: quantity as number };
    });
    const request: OrderRequest = { partnerCode, customerReference: (customerReference as string | undefined) ?? null, lines: parsed };
    if (channel != null) {
        if (typeof channel !== 'string' || !/^[A-Za-z][A-Za-z ]{0,39}$/.test(channel)) {
            throw invalid('channel must be a name of at most 40 letters, for example Telegram.');
        }
        request.channel = channel;
    }
    if (placedBy != null) {
        const { contactId, name } = placedBy as Record<string, unknown>;
        if (typeof contactId !== 'string' || !/^[A-Za-z0-9]{15}([A-Za-z0-9]{3})?$/.test(contactId)) {
            throw invalid('placedBy.contactId must be a CRM record id.');
        }
        if (typeof name !== 'string' || name.trim() === '' || name.length > 80) {
            throw invalid('placedBy.name must be text of 1 to 80 characters.');
        }
        request.placedBy = { contactId, name: name.trim() };
    }
    if (requestedDeliveryDate != null) {
        if (!isDeliveryDate(requestedDeliveryDate, today)) {
            throw new ErpError(
                400,
                'INVALID_DELIVERY_DATE',
                `requestedDeliveryDate must be a date (YYYY-MM-DD) from tomorrow to ${MAX_DELIVERY_DAYS} days ahead.`
            );
        }
        request.requestedDeliveryDate = requestedDeliveryDate;
    }
    return request;
}

/** A real calendar day, YYYY-MM-DD, from tomorrow to MAX_DELIVERY_DAYS ahead of today (UTC). */
export function isDeliveryDate(value: unknown, today: Date): value is string {
    if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
        return false;
    }
    const day = new Date(`${value}T00:00:00Z`);
    if (Number.isNaN(day.getTime()) || day.toISOString().slice(0, 10) !== value) {
        return false;
    }
    const start = Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), today.getUTCDate());
    const days = (day.getTime() - start) / 86_400_000;
    return days >= 1 && days <= MAX_DELIVERY_DAYS;
}

/** Prices the lines; amounts are rounded to cents. */
export function priceLines(lines: OrderLineRequest[]): { lines: PricedLine[]; totalAmount: number } {
    const priced = lines.map((line) => {
        const unitPrice = PRICES[line.productCode];
        return { ...line, unitPrice, lineAmount: roundCents(unitPrice * line.quantity) };
    });
    const totalAmount = roundCents(priced.reduce((sum, line) => sum + line.lineAmount, 0));
    return { lines: priced, totalAmount };
}

/** Same request, same hash: lets a repeated Idempotency-Key be told apart from a reused one. */
export function requestHash(request: OrderRequest): string {
    return createHash('sha256').update(JSON.stringify(request)).digest('hex');
}

/** SO-yymmdd-XXXXX, for example SO-261218-7K3QF. */
export function newOrderNumber(now: Date, random: () => number = Math.random): string {
    const date = now.toISOString().slice(2, 10).replaceAll('-', '');
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    let suffix = '';
    for (let i = 0; i < 5; i++) {
        suffix += alphabet[Math.floor(random() * alphabet.length)];
    }
    return `SO-${date}-${suffix}`;
}

export function roundCents(value: number): number {
    return Math.round(value * 100) / 100;
}
