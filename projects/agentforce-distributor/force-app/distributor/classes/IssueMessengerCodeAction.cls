/**
 * Flow action behind the account's "Issue Messenger Code" button (D-74, D-75): issues a one-time code the partner sends
 * from a messenger to tie it to the account. Thin wrapper over MessengerLinkService.
 */
public with sharing class IssueMessengerCodeAction {
    public class Request {
        @InvocableVariable(label='Account ID' description='The partner account the chat will act for.' required=true)
        public Id accountId;
    }

    public class Response {
        @InvocableVariable(label='Success' description='True when a code was issued.')
        public Boolean success;

        @InvocableVariable(label='Code' description='The one-time code, shown once; for example 7KQ2MXRT.')
        public String code;

        @InvocableVariable(label='Expires At' description='When the code stops working.')
        public Datetime expiresAt;

        @InvocableVariable(label='Message' description='One sentence to show the manager.')
        public String message;
    }

    @InvocableMethod(
        label='Issue Messenger Code'
        description='Issues a one-time code that ties a partner\'s messenger to the account.'
        category='Distributor'
    )
    public static List<Response> run(List<Request> requests) {
        List<Id> accountIds = new List<Id>();
        for (Request request : requests) {
            accountIds.add(request.accountId);
        }
        List<Response> responses = new List<Response>();
        for (MessengerLinkService.IssuedCode issued : MessengerLinkService.issueCodes(accountIds)) {
            Response response = new Response();
            response.success = issued.success;
            response.code = issued.code;
            response.expiresAt = issued.expiresAt;
            response.message = issued.message;
            responses.add(response);
        }
        return responses;
    }
}
