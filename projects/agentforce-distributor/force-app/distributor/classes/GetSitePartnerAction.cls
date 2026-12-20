/**
 * Agent action: the partner of a portal conversation (D-94). Thin wrapper over SitePartnerService. The partner is the
 * logged-in site user the agent runs as; the one input exists because an agent action must have one, and it never
 * decides the partner (AGT-09).
 */
public with sharing class GetSitePartnerAction {
    public class Request {
        @InvocableVariable(
            label='Conversation Channel'
            description='Where the conversation comes from, for example Portal; may be empty. It does not decide the partner: the signed-in user does.'
        )
        public String channel;
    }

    public class Response {
        @InvocableVariable(
            label='Success'
            description='True when the conversation comes from a partner signed in to the portal.'
        )
        public Boolean success;

        @InvocableVariable(label='Error Code' description='Set when Success is false: NOT_A_PARTNER_USER.')
        public String errorCode;

        @InvocableVariable(
            label='Message'
            description='One sentence that says why no partner was found. Not for the partner.'
        )
        public String message;

        @InvocableVariable(
            label='Partner Account ID'
            description='Salesforce ID of the signed-in partner\'s account, for example 001XXXXXXXXXXXXXXX. Empty when Success is false.'
        )
        public String accountId;

        @InvocableVariable(
            label='Partner Contact ID'
            description='Salesforce ID of the signed-in partner\'s contact, for example 003XXXXXXXXXXXXXXX. Empty when Success is false.'
        )
        public String contactId;
    }

    @InvocableMethod(
        label='Get Site Partner'
        description='Finds the partner account and contact of the person signed in to the partner portal.'
        category='Distributor'
    )
    public static List<Response> run(List<Request> requests) {
        SitePartnerService.SitePartner partner = SitePartnerService.getForRunningUser();
        List<Response> responses = new List<Response>();
        for (Request request : requests) {
            Response response = new Response();
            response.success = partner.success;
            response.errorCode = partner.errorCode;
            response.message = partner.message;
            response.accountId = partner.accountId;
            response.contactId = partner.contactId;
            responses.add(response);
        }
        return responses;
    }
}
