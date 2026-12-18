/**
 * Flow action behind the contact's "Issue Messenger Code" button (D-74, D-75, D-78): issues a one-time code the contact
 * sends from a messenger to tie it to the contact and the contact's partner account. Thin wrapper over
 * MessengerLinkService.
 */
public with sharing class IssueMessengerCodeAction {
    public class Request {
        @InvocableVariable(
            label='Contact ID'
            description='The partner\'s contact the chat will act as, for the contact\'s account.'
            required=true
        )
        public Id contactId;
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
        description='Issues a one-time code that ties a messenger to a partner\'s contact.'
        category='Distributor'
    )
    public static List<Response> run(List<Request> requests) {
        List<Id> contactIds = new List<Id>();
        for (Request request : requests) {
            contactIds.add(request.contactId);
        }
        List<Response> responses = new List<Response>();
        for (MessengerLinkService.IssuedCode issued : MessengerLinkService.issueCodes(contactIds)) {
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
