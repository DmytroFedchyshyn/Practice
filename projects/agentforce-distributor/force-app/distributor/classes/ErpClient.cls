/**
 * HTTP client of the mock ERP (erp-mock/, D-66). It knows the ERP's routes, JSON and error codes, and nothing about
 * Salesforce records. Authentication is the Named Credential's job: the access token comes from the
 * Distributor_ERP external credential, so no secret or URL lives in this class.
 *
 * A failure is returned as an error code, never thrown: the caller decides what the partner hears.
 */
public with sharing class ErpClient {
    @TestVisible
    private static final String NAMED_CREDENTIAL = 'callout:Distributor_ERP';
    @TestVisible
    private static final Integer TIMEOUT_MS = 10000;

    public static final String PARTNER_NOT_IN_ERP = 'PARTNER_NOT_IN_ERP';
    /** 429 or 503: the ERP or the Lambda behind it is busy (docs/04-pitfalls.md); a retry later may work. */
    public static final String ERP_BUSY = 'ERP_BUSY';
    /** 401 or 403: the token was refused; a setup problem, not something the partner can fix. */
    public static final String ERP_ACCESS_DENIED = 'ERP_ACCESS_DENIED';
    /** No answer, or an answer this client does not understand. */
    public static final String ERP_UNAVAILABLE = 'ERP_UNAVAILABLE';

    public class CreditPosition {
        public Boolean success = false;
        public String errorCode;
        public Integer httpStatus;
        public String partnerCode;
        public String currencyCode;
        public Decimal creditLimit;
        public Decimal openBalance;
        public Decimal availableCredit;
        public Boolean blocked;
    }

    public class OrderLine {
        public String productCode;
        public Integer quantity;
        public Decimal unitPrice;
        public Decimal lineAmount;

        public OrderLine(String productCode, Integer quantity) {
            this.productCode = productCode;
            this.quantity = quantity;
        }
    }

    public class OrderRequest {
        public String partnerCode;
        /** The partner's purchase order number; the ERP keeps it as the customer reference. */
        public String customerReference;
        public List<OrderLine> lines = new List<OrderLine>();
        /** Where the order came from, for example Telegram (D-80); left out of the body when empty. */
        public String channel;
        /** The partner's person who placed it (D-80); left out of the body when empty. */
        public String placedByContactId;
        public String placedByName;
        /** The delivery day the partner asked for (D-81); left out of the body when empty. */
        public Date requestedDeliveryDate;
    }

    public class OrderResult {
        public Boolean success = false;
        /** ERP_BUSY, ERP_ACCESS_DENIED, ERP_UNAVAILABLE, PARTNER_NOT_IN_ERP, or the ERP's own code. */
        public String errorCode;
        /** The ERP's sentence for a refusal, for example the amounts of a credit refusal. */
        public String erpMessage;
        public Integer httpStatus;
        /** True when the ERP answered with an order it had already created for the same idempotency key. */
        public Boolean replayed = false;
        public String orderNumber;
        public String currencyCode;
        public List<OrderLine> lines = new List<OrderLine>();
        public Decimal totalAmount;
        /** Simulation only: credit left if the order were created. */
        public Decimal availableAfterOrder;
    }

    /** Reads the credit position of each partner code, one callout per distinct code. */
    public static Map<String, CreditPosition> getCreditPositions(Set<String> partnerCodes) {
        Map<String, CreditPosition> byCode = new Map<String, CreditPosition>();
        for (String partnerCode : partnerCodes) {
            byCode.put(partnerCode, getCreditPosition(partnerCode));
        }
        return byCode;
    }

    /** Prices the order and runs the ERP's checks without creating anything. */
    public static OrderResult simulateOrder(OrderRequest order) {
        return sendOrder('/sales-orders/simulate', order, null);
    }

    /**
     * Creates the order. The same idempotency key with the same order returns the first order (replayed); with a
     * different order the ERP refuses it with IDEMPOTENCY_KEY_REUSED.
     */
    public static OrderResult createOrder(OrderRequest order, String idempotencyKey) {
        return sendOrder('/sales-orders', order, idempotencyKey);
    }

    private static CreditPosition getCreditPosition(String partnerCode) {
        CreditPosition position = new CreditPosition();
        position.partnerCode = partnerCode;

        HttpRequest request = newRequest(
            'GET',
            '/partners/' + EncodingUtil.urlEncode(partnerCode, 'UTF-8') + '/credit'
        );
        HttpResponse response = send(request);
        if (response == null) {
            position.errorCode = ERP_UNAVAILABLE;
            return position;
        }

        position.httpStatus = response.getStatusCode();
        position.errorCode = errorCodeFor(position.httpStatus);
        if (position.errorCode != null) {
            System.debug(LoggingLevel.WARN, 'ERP answered ' + position.httpStatus + ': ' + response.getBody());
            return position;
        }

        try {
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            position.currencyCode = (String) body.get('currency');
            position.creditLimit = toDecimal(body.get('creditLimit'));
            position.openBalance = toDecimal(body.get('openBalance'));
            position.availableCredit = toDecimal(body.get('availableCredit'));
            position.blocked = body.get('blocked') == true;
            position.success = true;
        } catch (JSONException e) {
            logUnreadable(e);
            position.errorCode = ERP_UNAVAILABLE;
        } catch (TypeException e) {
            logUnreadable(e);
            position.errorCode = ERP_UNAVAILABLE;
        }
        return position;
    }

    private static OrderResult sendOrder(String path, OrderRequest order, String idempotencyKey) {
        OrderResult result = new OrderResult();

        List<Map<String, Object>> lines = new List<Map<String, Object>>();
        for (OrderLine line : order.lines) {
            lines.add(new Map<String, Object>{ 'productCode' => line.productCode, 'quantity' => line.quantity });
        }
        HttpRequest request = newRequest('POST', path);
        request.setHeader('Content-Type', 'application/json');
        if (idempotencyKey != null) {
            request.setHeader('Idempotency-Key', idempotencyKey);
        }
        Map<String, Object> payload = new Map<String, Object>{
            'partnerCode' => order.partnerCode,
            'customerReference' => order.customerReference,
            'lines' => lines
        };
        // Absent rather than null, so a request without them keeps the body, and the ERP's hash, it always had.
        if (String.isNotBlank(order.channel)) {
            payload.put('channel', order.channel);
        }
        if (String.isNotBlank(order.placedByContactId)) {
            payload.put(
                'placedBy',
                new Map<String, Object>{ 'contactId' => order.placedByContactId, 'name' => order.placedByName }
            );
        }
        if (order.requestedDeliveryDate != null) {
            payload.put('requestedDeliveryDate', String.valueOf(order.requestedDeliveryDate));
        }
        request.setBody(JSON.serialize(payload));

        HttpResponse response = send(request);
        if (response == null) {
            result.errorCode = ERP_UNAVAILABLE;
            return result;
        }
        result.httpStatus = response.getStatusCode();

        try {
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            result.errorCode = orderErrorCodeFor(result.httpStatus, body);
            if (result.errorCode != null) {
                Map<String, Object> error = body.get('error') instanceof Map<String, Object>
                    ? (Map<String, Object>) body.get('error')
                    : new Map<String, Object>();
                result.erpMessage = (String) error.get('message');
                System.debug(LoggingLevel.WARN, 'ERP answered ' + result.httpStatus + ': ' + response.getBody());
                return result;
            }
            readOrder(body, result);
            result.replayed = path == '/sales-orders' && result.httpStatus == 200;
            result.success = true;
        } catch (JSONException e) {
            logUnreadable(e);
            result.errorCode = fallbackCodeFor(result.httpStatus);
        } catch (TypeException e) {
            logUnreadable(e);
            result.errorCode = fallbackCodeFor(result.httpStatus);
        }
        return result;
    }

    private static void readOrder(Map<String, Object> body, OrderResult result) {
        result.orderNumber = (String) body.get('orderNumber');
        result.currencyCode = (String) body.get('currency');
        result.totalAmount = toDecimal(body.get('totalAmount'));
        result.availableAfterOrder = toDecimal(body.get('availableAfterOrder'));
        for (Object item : (List<Object>) body.get('lines')) {
            Map<String, Object> line = (Map<String, Object>) item;
            OrderLine priced = new OrderLine(
                (String) line.get('productCode'),
                Integer.valueOf(String.valueOf(line.get('quantity')))
            );
            priced.unitPrice = toDecimal(line.get('unitPrice'));
            priced.lineAmount = toDecimal(line.get('lineAmount'));
            result.lines.add(priced);
        }
    }

    private static HttpRequest newRequest(String method, String path) {
        HttpRequest request = new HttpRequest();
        request.setMethod(method);
        request.setEndpoint(NAMED_CREDENTIAL + path);
        request.setHeader('Accept', 'application/json');
        request.setTimeout(TIMEOUT_MS);
        return request;
    }

    /** @return the answer, or null when there was none */
    private static HttpResponse send(HttpRequest request) {
        try {
            return new Http().send(request);
        } catch (CalloutException e) {
            // Timeout, DNS, or a token the Named Credential could not get. The partner hears that the ERP is down;
            // the cause stays in the debug log.
            System.debug(LoggingLevel.ERROR, 'ERP callout failed: ' + e.getMessage());
            return null;
        }
    }

    private static void logUnreadable(Exception e) {
        System.debug(LoggingLevel.ERROR, 'Unreadable ERP answer: ' + e.getMessage());
    }

    /** @return null for a success, otherwise the error code for an HTTP status of the credit route */
    @TestVisible
    private static String errorCodeFor(Integer status) {
        if (status == 200) {
            return null;
        }
        if (status == 404) {
            return PARTNER_NOT_IN_ERP;
        }
        return fallbackCodeFor(status);
    }

    /**
     * @return null for a success; otherwise the ERP's own code for a refusal it explains (400, 409, 422), and the
     *         client's codes for the rest
     */
    @TestVisible
    private static String orderErrorCodeFor(Integer status, Map<String, Object> body) {
        if (status == 200 || status == 201) {
            return null;
        }
        Object error = body.get('error');
        String code = error instanceof Map<String, Object> ? (String) ((Map<String, Object>) error).get('code') : null;
        if (status == 404 && code == 'PARTNER_NOT_FOUND') {
            return PARTNER_NOT_IN_ERP;
        }
        if ((status == 400 || status == 409 || status == 422) && String.isNotBlank(code)) {
            return code;
        }
        return fallbackCodeFor(status);
    }

    private static String fallbackCodeFor(Integer status) {
        if (status == 429 || status == 503) {
            return ERP_BUSY;
        }
        if (status == 401 || status == 403) {
            return ERP_ACCESS_DENIED;
        }
        return ERP_UNAVAILABLE;
    }

    private static Decimal toDecimal(Object value) {
        return value == null ? null : Decimal.valueOf(String.valueOf(value));
    }
}
