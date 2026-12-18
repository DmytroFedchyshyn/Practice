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

    /** Reads the credit position of each partner code, one callout per distinct code. */
    public static Map<String, CreditPosition> getCreditPositions(Set<String> partnerCodes) {
        Map<String, CreditPosition> byCode = new Map<String, CreditPosition>();
        for (String partnerCode : partnerCodes) {
            byCode.put(partnerCode, getCreditPosition(partnerCode));
        }
        return byCode;
    }

    private static CreditPosition getCreditPosition(String partnerCode) {
        CreditPosition position = new CreditPosition();
        position.partnerCode = partnerCode;

        HttpRequest request = new HttpRequest();
        request.setMethod('GET');
        request.setEndpoint(NAMED_CREDENTIAL + '/partners/' + EncodingUtil.urlEncode(partnerCode, 'UTF-8') + '/credit');
        request.setHeader('Accept', 'application/json');
        request.setTimeout(TIMEOUT_MS);

        HttpResponse response;
        try {
            response = new Http().send(request);
        } catch (CalloutException e) {
            // Timeout, DNS, or a token the Named Credential could not get. The partner hears that the ERP is down;
            // the cause stays in the debug log.
            System.debug(LoggingLevel.ERROR, 'ERP callout failed: ' + e.getMessage());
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
            unreadable(position, e);
        } catch (TypeException e) {
            unreadable(position, e);
        }
        return position;
    }

    /** The ERP's answer is not the JSON this client knows. */
    private static void unreadable(CreditPosition position, Exception e) {
        System.debug(LoggingLevel.ERROR, 'Unreadable ERP answer: ' + e.getMessage());
        position.success = false;
        position.errorCode = ERP_UNAVAILABLE;
    }

    /** @return null for a success, otherwise the error code for an HTTP status */
    @TestVisible
    private static String errorCodeFor(Integer status) {
        if (status == 200) {
            return null;
        }
        if (status == 404) {
            return PARTNER_NOT_IN_ERP;
        }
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
