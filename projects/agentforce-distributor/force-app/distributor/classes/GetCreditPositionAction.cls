/**
 * Agent action: the partner's credit position, read live from the ERP. Thin wrapper over CreditPositionService that
 * maps the agent's inputs and turns the result into text the LLM can read.
 */
public with sharing class GetCreditPositionAction {
    public class Request {
        @InvocableVariable(
            label='Partner Account ID'
            description='Salesforce ID of the partner account whose credit to read. Comes from the session, not from the partner.'
            required=true
        )
        public Id accountId;
    }

    public class Response {
        @InvocableVariable(
            label='Success'
            description='True when the ERP answered with the partner\'s credit position, including when the partner is blocked.'
        )
        public Boolean success;

        @InvocableVariable(
            label='Error Code'
            description='Set when Success is false: MISSING_ACCOUNT, PARTNER_NOT_FOUND, PARTNER_NOT_IN_ERP, ERP_BUSY, ERP_ACCESS_DENIED or ERP_UNAVAILABLE.'
        )
        public String errorCode;

        @InvocableVariable(
            label='Message'
            description='One sentence for the partner: how much more they can order on credit, that they are blocked, or why the ERP could not answer. Pass it on as it is.'
        )
        public String message;

        @InvocableVariable(
            label='Credit Position'
            description='The figures from the ERP in one line: credit limit, open balance, available credit, all in the ERP currency (for example EUR), and whether new orders are blocked. Empty when Success is false.'
        )
        public String creditPosition;
    }

    @InvocableMethod(
        label='Get Credit Position'
        description='Reads the partner\'s credit limit, open balance and available credit live from the ERP, and whether the ERP blocks new orders.'
        category='Distributor'
        callout=true
    )
    public static List<Response> run(List<Request> requests) {
        List<Id> accountIds = new List<Id>();
        for (Request request : requests) {
            accountIds.add(request.accountId);
        }

        List<Response> responses = new List<Response>();
        for (CreditPositionService.CreditResult result : CreditPositionService.getCreditPositions(accountIds)) {
            Response response = new Response();
            response.success = result.success;
            response.errorCode = result.errorCode;
            response.message = result.message;
            response.creditPosition = result.success ? format(result) : null;
            responses.add(response);
        }
        return responses;
    }

    @TestVisible
    private static String format(CreditPositionService.CreditResult result) {
        return 'Credit limit ' +
            amount(result.creditLimit, result.currencyCode) +
            '; open balance ' +
            amount(result.openBalance, result.currencyCode) +
            '; available ' +
            amount(result.availableCredit, result.currencyCode) +
            '; new orders ' +
            (result.blocked ? 'blocked' : 'allowed') +
            '.';
    }

    private static String amount(Decimal value, String currencyCode) {
        return value.setScale(2).toPlainString() + ' ' + currencyCode;
    }
}
