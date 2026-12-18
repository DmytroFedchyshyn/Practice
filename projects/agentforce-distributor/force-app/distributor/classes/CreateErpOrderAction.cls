/**
 * Agent action: places the partner's order in the ERP in two steps (D-71). First call it with Confirmed false: the
 * ERP prices the order and checks credit, nothing is created. Only after the partner agrees, call it again with
 * Confirmed true and the same purchase order number and lines. Thin wrapper over ErpOrderService.
 */
public with sharing class CreateErpOrderAction {
    public class Request {
        @InvocableVariable(
            label='Partner Account ID'
            description='Salesforce ID of the partner account that orders. Comes from the session, not from the partner.'
            required=true
        )
        public Id accountId;

        @InvocableVariable(
            label='Purchase Order Number'
            description='The partner\'s own purchase order number, for example PO-2026-118. Ask the partner for it; never make one up. The same number always means the same order.'
            required=true
        )
        public String purchaseOrder;

        @InvocableVariable(
            label='Order Lines'
            description='The products and quantities, as "quantity x product" separated by semicolons, for example "2 x DST-1001; 10 x screws". The product is a product code or one word of its name, in the singular.'
            required=true
        )
        public String lines;

        @InvocableVariable(
            label='Confirmed'
            description='False to price the order and check credit without ordering; true only after the partner has explicitly agreed to the total shown, with the same purchase order number and lines.'
            required=true
        )
        public Boolean confirmed;

        @InvocableVariable(
            label='Partner Contact ID'
            description='Salesforce ID of the partner\'s contact the session acts as, empty when the session has none. Comes from the session, never from the partner.'
        )
        public String contactId;

        @InvocableVariable(
            label='Channel'
            description='The messenger the session comes from, for example Telegram; empty when there is none. Comes from the session, never from the partner.'
        )
        public String channel;

        @InvocableVariable(
            label='Requested Delivery Date'
            description='The delivery day the partner asked for, as YYYY-MM-DD, for example 2026-12-23; only when the partner named a calendar day. Leave empty when they did not ask for one; for a wish such as "next week" ask which day first.'
        )
        public String requestedDeliveryDate;
    }

    public class Response {
        @InvocableVariable(
            label='Success'
            description='True when the ERP priced the order (Status SIMULATED) or holds it (CREATED or ALREADY_CREATED).'
        )
        public Boolean success;

        @InvocableVariable(
            label='Error Code'
            description='Set when Success is false, for example PURCHASE_ORDER_REQUIRED, INVALID_LINES, PRODUCT_NOT_FOUND, AMBIGUOUS_PRODUCT, CREDIT_LIMIT_EXCEEDED, PARTNER_BLOCKED, PURCHASE_ORDER_ALREADY_USED, INVALID_DELIVERY_DATE, ERP_BUSY or ERP_UNAVAILABLE.'
        )
        public String errorCode;

        @InvocableVariable(
            label='Message'
            description='One or two sentences for the partner: the total and the question to confirm, the order number placed, or why it was refused. Pass it on in your own words.'
        )
        public String message;

        @InvocableVariable(
            label='Status'
            description='SIMULATED: priced only, nothing ordered, ask the partner to confirm. CREATED: ordered now. ALREADY_CREATED: this purchase order was ordered before; nothing new was ordered.'
        )
        public String status;

        @InvocableVariable(
            label='Order Number'
            description='The ERP sales order number, for example SO-261218-7K3QF. Empty until the order is created.'
        )
        public String orderNumber;

        @InvocableVariable(
            label='Order Summary'
            description='One line per product with quantity, unit price and amount, then the total and the credit left, all in the ERP currency.'
        )
        public String orderSummary;
    }

    @InvocableMethod(
        label='Create ERP Order'
        description='Prices a partner order in the ERP and, after the partner confirms, creates it there. Needs the partner\'s purchase order number and the lines.'
        category='Distributor'
        callout=true
    )
    public static List<Response> run(List<Request> requests) {
        List<ErpOrderService.OrderInput> inputs = new List<ErpOrderService.OrderInput>();
        for (Request request : requests) {
            inputs.add(
                new ErpOrderService.OrderInput(
                        request.accountId,
                        request.purchaseOrder,
                        request.lines,
                        request.confirmed
                    )
                    .placedBy(asId(request.contactId), request.channel)
                    .deliverOn(request.requestedDeliveryDate)
            );
        }

        List<Response> responses = new List<Response>();
        for (ErpOrderService.OrderOutcome outcome : ErpOrderService.placeOrders(inputs)) {
            Response response = new Response();
            response.success = outcome.success;
            response.errorCode = outcome.errorCode;
            response.message = outcome.message;
            response.status = outcome.status;
            response.orderNumber = outcome.orderNumber;
            response.orderSummary = outcome.success ? format(outcome) : null;
            responses.add(response);
        }
        return responses;
    }

    @TestVisible
    private static String format(ErpOrderService.OrderOutcome outcome) {
        List<String> lines = new List<String>();
        for (ErpOrderService.SummaryLine line : outcome.lines) {
            String name = line.productName == null
                ? line.productCode
                : line.productName + ' (' + line.productCode + ')';
            lines.add(
                line.quantity +
                    ' x ' +
                    name +
                    ' at ' +
                    ErpMessages.money(line.unitPrice, outcome.currencyCode) +
                    ' = ' +
                    ErpMessages.money(line.lineAmount, outcome.currencyCode)
            );
        }
        lines.add('Total ' + ErpMessages.money(outcome.totalAmount, outcome.currencyCode));
        if (outcome.availableAfterOrder != null) {
            lines.add(
                'Credit left after this order ' + ErpMessages.money(outcome.availableAfterOrder, outcome.currencyCode)
            );
        }
        return String.join(lines, '\n');
    }

    /** The session's contact as an Id; an empty or malformed value means no contact. */
    @TestVisible
    private static Id asId(String value) {
        if (String.isBlank(value)) {
            return null;
        }
        try {
            return Id.valueOf(value);
        } catch (StringException e) {
            return null;
        }
    }
}
