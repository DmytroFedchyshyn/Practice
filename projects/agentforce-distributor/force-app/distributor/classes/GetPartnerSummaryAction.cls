/**
 * Agent action: the partner's business with the distributor in figures, from the partner insights in Data Cloud
 * (D-78). Thin wrapper over PartnerSummaryService.
 */
public with sharing class GetPartnerSummaryAction {
    public class Request {
        @InvocableVariable(
            label='Partner Account ID'
            description='ID of the partner account to sum up. Comes from the session, never from the conversation.'
            required=true
        )
        public Id accountId;
    }

    public class Response {
        @InvocableVariable(
            label='Success'
            description='True when the overview was read, including when the partner has no activated orders yet.'
        )
        public Boolean success;

        @InvocableVariable(
            label='Error Code'
            description='Set when Success is false: MISSING_ACCOUNT or PARTNER_INSIGHT_UNAVAILABLE.'
        )
        public String errorCode;

        @InvocableVariable(
            label='Message'
            description='One sentence that explains the outcome. Pass it on when Success is false.'
        )
        public String message;

        @InvocableVariable(
            label='Summary'
            description='The partner\'s activated orders (count, total amount, average order, days since the last order) and return requests (count, approved, rejected, still open, returns per 100 orders). Empty when there is nothing to sum up.'
        )
        public String summary;
    }

    @InvocableMethod(
        label='Get Partner Summary'
        description='Sums up the partner\'s business with the distributor: activated orders, their total and average amount, days since the last order, and return requests with their outcome and return rate.'
        category='Distributor'
    )
    public static List<Response> run(List<Request> requests) {
        List<Id> accountIds = new List<Id>();
        for (Request request : requests) {
            accountIds.add(request.accountId);
        }

        List<Response> responses = new List<Response>();
        for (PartnerSummaryService.SummaryResult result : PartnerSummaryService.getSummaries(accountIds)) {
            Response response = new Response();
            response.success = result.success;
            response.errorCode = result.errorCode;
            response.message = result.message;
            response.summary = result.hasOrders ? format(result) : '';
            responses.add(response);
        }
        return responses;
    }

    @TestVisible
    private static String format(PartnerSummaryService.SummaryResult result) {
        return 'Activated orders: ' +
            result.orderCount +
            ', total ' +
            result.orderAmount +
            ', average ' +
            result.averageOrderAmount +
            '; last order about ' +
            result.daysSinceLastOrder +
            ' day(s) ago. Return requests: ' +
            result.returnCount +
            ' (' +
            result.approvedCount +
            ' approved, ' +
            result.rejectedCount +
            ' rejected, ' +
            result.openCount +
            ' still open), ' +
            result.returnRatePercent +
            ' per 100 orders.';
    }
}
