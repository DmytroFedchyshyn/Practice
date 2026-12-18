// The mock ERP's HTTP API: one Lambda behind an API Gateway HTTP API. API Gateway has already checked the
// Cognito access token and its scope before a request gets here.
import { DynamoDBClient, TransactionCanceledException } from '@aws-sdk/client-dynamodb';
import { DynamoDBDocumentClient, GetCommand, TransactWriteCommand } from '@aws-sdk/lib-dynamodb';
import type { APIGatewayProxyEventV2WithJWTAuthorizer, APIGatewayProxyResultV2 } from 'aws-lambda';
import {
    CURRENCY,
    ErpError,
    checkIdempotencyKey,
    isOrderNumber,
    isPartnerCode,
    newOrderNumber,
    parseOrderRequest,
    priceLines,
    requestHash,
    roundCents
} from './erp';

const db = DynamoDBDocumentClient.from(new DynamoDBClient({}));
const TABLE = process.env.TABLE_NAME as string;

interface PartnerItem {
    pk: string;
    partnerCode: string;
    creditLimit: number;
    openBalance: number;
    availableCredit: number;
    blocked: boolean;
}

export async function handler(event: APIGatewayProxyEventV2WithJWTAuthorizer): Promise<APIGatewayProxyResultV2> {
    const started = Date.now();
    let response: APIGatewayProxyResultV2 & { statusCode: number };
    try {
        response = await route(event);
    } catch (error) {
        if (error instanceof ErpError) {
            response = json(error.status, { error: { code: error.code, message: error.message } });
        } else {
            console.error(JSON.stringify({ message: 'Unhandled error', error: String(error) }));
            response = json(500, { error: { code: 'INTERNAL_ERROR', message: 'The ERP could not handle the request.' } });
        }
    }
    // One log line per request: who called, what, and how it ended. No bodies, no tokens.
    console.log(
        JSON.stringify({
            route: event.routeKey,
            clientId: event.requestContext.authorizer?.jwt?.claims?.client_id,
            status: response.statusCode,
            ms: Date.now() - started
        })
    );
    return response;
}

async function route(event: APIGatewayProxyEventV2WithJWTAuthorizer) {
    switch (event.routeKey) {
        case 'GET /partners/{partnerCode}/credit':
            return getCredit(event.pathParameters?.partnerCode);
        case 'POST /sales-orders/simulate':
            return simulateOrder(event);
        case 'POST /sales-orders':
            return createOrder(event);
        case 'GET /sales-orders/{orderNumber}':
            return getOrder(event.pathParameters?.orderNumber);
        default:
            throw new ErpError(404, 'NOT_FOUND', 'No such resource.');
    }
}

async function getCredit(partnerCode: string | undefined) {
    const partner = await loadPartner(partnerCode);
    return json(200, {
        partnerCode: partner.partnerCode,
        currency: CURRENCY,
        creditLimit: partner.creditLimit,
        openBalance: partner.openBalance,
        availableCredit: partner.availableCredit,
        blocked: partner.blocked
    });
}

async function getOrder(orderNumber: string | undefined) {
    if (!isOrderNumber(orderNumber)) {
        throw new ErpError(404, 'ORDER_NOT_FOUND', 'No sales order with this number.');
    }
    const { Item } = await db.send(new GetCommand({ TableName: TABLE, Key: { pk: `ORDER#${orderNumber}` } }));
    if (!Item) {
        throw new ErpError(404, 'ORDER_NOT_FOUND', 'No sales order with this number.');
    }
    return json(200, publicOrder(Item));
}

async function createOrder(event: APIGatewayProxyEventV2WithJWTAuthorizer) {
    const idempotencyKey = checkIdempotencyKey(event.headers['idempotency-key']);
    const request = parseOrderRequest(parseBody(event));
    const hash = requestHash(request);

    // A repeated request returns the first answer before anything else is checked.
    const replay = await findReplay(idempotencyKey, hash);
    if (replay) {
        return replay;
    }

    const partner = await loadPartner(request.partnerCode);
    const { lines, totalAmount } = priceLines(request.lines);
    checkOrderAllowed(partner, totalAmount);

    const order = {
        pk: '',
        orderNumber: newOrderNumber(new Date()),
        partnerCode: request.partnerCode,
        customerReference: request.customerReference,
        ...(request.channel ? { channel: request.channel } : {}),
        ...(request.placedBy ? { placedBy: request.placedBy } : {}),
        ...(request.requestedDeliveryDate ? { requestedDeliveryDate: request.requestedDeliveryDate } : {}),
        status: 'Open',
        currency: CURRENCY,
        lines,
        totalAmount,
        createdAt: new Date().toISOString()
    };
    order.pk = `ORDER#${order.orderNumber}`;

    // All three writes or none: the key, the order and the partner's balance. The conditions guard
    // against a second request with the same key, and against credit spent by another order meanwhile.
    try {
        await db.send(
            new TransactWriteCommand({
                TransactItems: [
                    {
                        Put: {
                            TableName: TABLE,
                            Item: { pk: `IDEMPOTENCY#${idempotencyKey}`, requestHash: hash, orderNumber: order.orderNumber },
                            ConditionExpression: 'attribute_not_exists(pk)'
                        }
                    },
                    { Put: { TableName: TABLE, Item: order, ConditionExpression: 'attribute_not_exists(pk)' } },
                    {
                        Update: {
                            TableName: TABLE,
                            Key: { pk: partner.pk },
                            UpdateExpression: 'SET openBalance = openBalance + :t, availableCredit = availableCredit - :t',
                            ConditionExpression: 'availableCredit >= :t AND blocked = :no',
                            ExpressionAttributeValues: { ':t': totalAmount, ':no': false }
                        }
                    }
                ]
            })
        );
    } catch (error) {
        if (!(error instanceof TransactionCanceledException)) {
            throw error;
        }
        const reasons = (error.CancellationReasons ?? []).map((reason) => reason.Code);
        if (reasons[0] === 'ConditionalCheckFailed') {
            // Another request with the same key won the race.
            const winner = await findReplay(idempotencyKey, hash);
            if (winner) {
                return winner;
            }
        }
        if (reasons[2] === 'ConditionalCheckFailed') {
            const fresh = await loadPartner(request.partnerCode);
            throw creditExceeded(totalAmount, fresh.availableCredit);
        }
        throw error;
    }
    return json(201, publicOrder(order));
}

/**
 * Prices an order and runs the same checks as creating it, without writing anything (like SAP's sales order
 * simulation). The caller shows the result and creates the order only after the partner confirms.
 */
async function simulateOrder(event: APIGatewayProxyEventV2WithJWTAuthorizer) {
    const request = parseOrderRequest(parseBody(event));
    const partner = await loadPartner(request.partnerCode);
    const { lines, totalAmount } = priceLines(request.lines);
    checkOrderAllowed(partner, totalAmount);
    return json(200, {
        partnerCode: request.partnerCode,
        customerReference: request.customerReference,
        currency: CURRENCY,
        lines,
        totalAmount,
        availableCredit: partner.availableCredit,
        availableAfterOrder: roundCents(partner.availableCredit - totalAmount)
    });
}

function checkOrderAllowed(partner: PartnerItem, totalAmount: number) {
    if (partner.blocked) {
        throw new ErpError(409, 'PARTNER_BLOCKED', 'The partner is blocked for new orders in the ERP.');
    }
    if (totalAmount > partner.availableCredit) {
        throw creditExceeded(totalAmount, partner.availableCredit);
    }
}

/** The first order for this key, or an error when the key came with a different request. */
async function findReplay(idempotencyKey: string, hash: string) {
    const { Item: key } = await db.send(
        new GetCommand({ TableName: TABLE, Key: { pk: `IDEMPOTENCY#${idempotencyKey}` } })
    );
    if (!key) {
        return null;
    }
    if (key.requestHash !== hash) {
        throw new ErpError(
            422,
            'IDEMPOTENCY_KEY_REUSED',
            'This Idempotency-Key was already used for a different order.'
        );
    }
    const { Item: order } = await db.send(
        new GetCommand({ TableName: TABLE, Key: { pk: `ORDER#${key.orderNumber}` } })
    );
    return json(200, publicOrder(order as Record<string, unknown>), { 'Idempotent-Replay': 'true' });
}

async function loadPartner(partnerCode: string | undefined): Promise<PartnerItem> {
    if (isPartnerCode(partnerCode)) {
        const { Item } = await db.send(new GetCommand({ TableName: TABLE, Key: { pk: `PARTNER#${partnerCode}` } }));
        if (Item) {
            return Item as PartnerItem;
        }
    }
    throw new ErpError(404, 'PARTNER_NOT_FOUND', 'The ERP has no partner with this code.');
}

function creditExceeded(totalAmount: number, availableCredit: number) {
    return new ErpError(
        409,
        'CREDIT_LIMIT_EXCEEDED',
        `The order total ${totalAmount.toFixed(2)} ${CURRENCY} exceeds the available credit of ` +
            `${roundCents(Math.max(availableCredit, 0)).toFixed(2)} ${CURRENCY}.`
    );
}

function parseBody(event: APIGatewayProxyEventV2WithJWTAuthorizer): unknown {
    const text = event.isBase64Encoded ? Buffer.from(event.body ?? '', 'base64').toString('utf8') : event.body;
    try {
        return JSON.parse(text ?? '');
    } catch {
        throw new ErpError(400, 'INVALID_REQUEST', 'The body must be valid JSON.');
    }
}

function publicOrder(item: Record<string, unknown>) {
    const { pk: _pk, ...order } = item;
    return order;
}

function json(statusCode: number, body: unknown, headers: Record<string, string> = {}) {
    return { statusCode, headers: { 'content-type': 'application/json', ...headers }, body: JSON.stringify(body) };
}
