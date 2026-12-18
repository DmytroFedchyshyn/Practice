/**
 * Agent action: who the partner's person is (D-78), for the greeting and for questions about the partner's own
 * details. Thin wrapper over PartnerProfileService that maps the session's contact and account and turns the profile
 * into text the LLM can read.
 */
public with sharing class GetPartnerProfileAction {
    public class Request {
        @InvocableVariable(
            label='Partner Contact ID'
            description='Salesforce ID of the partner\'s contact the session acts as. Comes from the session, never from the partner.'
            required=true
        )
        public Id contactId;

        @InvocableVariable(
            label='Partner Account ID'
            description='Salesforce ID of the partner account of the session. The contact must belong to it. Comes from the session, never from the partner.'
            required=true
        )
        public Id accountId;
    }

    public class Response {
        @InvocableVariable(
            label='Success'
            description='True when the contact belongs to the session\'s partner account.'
        )
        public Boolean success;

        @InvocableVariable(
            label='Error Code'
            description='Set when Success is false: MISSING_ACCOUNT or CONTACT_NOT_FOUND.'
        )
        public String errorCode;

        @InvocableVariable(
            label='Message'
            description='One sentence that explains why there is no profile. Do not pass it on: just answer without the name.'
        )
        public String message;

        @InvocableVariable(
            label='First Name'
            description='The person\'s first name, for the greeting, for example Olena. Empty when Success is false.'
        )
        public String firstName;

        @InvocableVariable(
            label='Partner Profile'
            description='One line about the person: full name, title, e-mail, phone, company, partner code and partner tier; a missing value is left out. Empty when Success is false.'
        )
        public String profile;
    }

    @InvocableMethod(
        label='Get Partner Profile'
        description='Reads the name, title, e-mail and phone of the partner\'s person the session acts as, with the company name, partner code and partner tier.'
        category='Distributor'
    )
    public static List<Response> run(List<Request> requests) {
        List<PartnerProfileService.ProfileRequest> profileRequests = new List<PartnerProfileService.ProfileRequest>();
        for (Request request : requests) {
            PartnerProfileService.ProfileRequest profileRequest = new PartnerProfileService.ProfileRequest();
            profileRequest.contactId = request.contactId;
            profileRequest.accountId = request.accountId;
            profileRequests.add(profileRequest);
        }

        List<Response> responses = new List<Response>();
        for (PartnerProfileService.ProfileResult result : PartnerProfileService.getProfiles(profileRequests)) {
            Response response = new Response();
            response.success = result.success;
            response.errorCode = result.errorCode;
            response.message = result.message;
            response.firstName = result.firstName;
            response.profile = result.success ? format(result) : null;
            responses.add(response);
        }
        return responses;
    }

    @TestVisible
    private static String format(PartnerProfileService.ProfileResult result) {
        String name = String.isBlank(result.firstName) ? result.lastName : result.firstName + ' ' + result.lastName;
        List<String> parts = new List<String>{ name };
        addPart(parts, 'title', result.title);
        addPart(parts, 'e-mail', result.email);
        addPart(parts, 'phone', result.phone);
        addPart(parts, 'company', result.companyName);
        addPart(parts, 'partner code', result.partnerCode);
        addPart(parts, 'partner tier', result.partnerTier);
        return String.join(parts, '; ') + '.';
    }

    private static void addPart(List<String> parts, String label, String value) {
        if (String.isNotBlank(value)) {
            parts.add(label + ' ' + value);
        }
    }
}
