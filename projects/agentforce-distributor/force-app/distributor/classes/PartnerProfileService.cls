/**
 * The partner's person the session acts as (D-78): name, title, e-mail, phone, company, partner code and tier, read
 * in user mode. The contact comes from the session with the account, and a contact that does not belong to the
 * session's account gets the same answer as one that does not exist (AGT-06).
 */
public with sharing class PartnerProfileService {
    public class ProfileRequest {
        public Id contactId;
        public Id accountId;
    }

    public class ProfileResult {
        public Boolean success = false;
        public String errorCode;
        public String message;
        public String firstName;
        public String lastName;
        public String title;
        public String email;
        public String phone;
        public String companyName;
        public String partnerCode;
        public String partnerTier;
    }

    /** One result per request, in the same order. */
    public static List<ProfileResult> getProfiles(List<ProfileRequest> requests) {
        Set<Id> contactIds = new Set<Id>();
        for (ProfileRequest request : requests) {
            if (request != null && request.contactId != null) {
                contactIds.add(request.contactId);
            }
        }
        Map<Id, Contact> contacts = ContactSelector.selectProfilesByIds(contactIds);

        List<ProfileResult> results = new List<ProfileResult>();
        for (ProfileRequest request : requests) {
            results.add(profileFor(request, contacts));
        }
        return results;
    }

    private static ProfileResult profileFor(ProfileRequest request, Map<Id, Contact> contacts) {
        ProfileResult result = new ProfileResult();
        if (request == null || request.accountId == null) {
            result.errorCode = 'MISSING_ACCOUNT';
            result.message = 'The session names no partner account, so there is no profile to read.';
            return result;
        }
        Contact person = request.contactId == null ? null : contacts.get(request.contactId);
        if (person == null || person.AccountId != request.accountId) {
            result.errorCode = 'CONTACT_NOT_FOUND';
            result.message = 'The session names no contact of this partner, so the partner is not greeted by name.';
            return result;
        }
        result.success = true;
        result.firstName = person.FirstName;
        result.lastName = person.LastName;
        result.title = person.Title;
        result.email = person.Email;
        result.phone = person.Phone;
        result.companyName = person.Account.Name;
        result.partnerCode = person.Account.Partner_Code__c;
        result.partnerTier = person.Account.Partner_Tier__c;
        return result;
    }
}
