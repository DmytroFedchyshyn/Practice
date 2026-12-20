/**
 * The partner of a site session (D-94): the contact and account of the logged-in site user. With credential-based
 * user verification the agent runs as that user, so the running user is the session's partner; nothing comes from the
 * conversation (AGT-09).
 */
public with sharing class SitePartnerService {
    public class SitePartner {
        public Boolean success = false;
        public String errorCode;
        public String message;
        public Id accountId;
        public Id contactId;
    }

    @TestVisible
    private static Map<Id, User> usersForTest;

    /** The partner the running user stands for. */
    public static SitePartner getForRunningUser() {
        Id userId = UserInfo.getUserId();
        Map<Id, User> users = usersForTest != null
            ? usersForTest
            : UserSelector.selectPartnerLinksByIds(new Set<Id>{ userId });
        return partnerFor(users.get(userId));
    }

    private static SitePartner partnerFor(User siteUser) {
        SitePartner partner = new SitePartner();
        if (siteUser == null || siteUser.ContactId == null || siteUser.AccountId == null) {
            partner.errorCode = 'NOT_A_PARTNER_USER';
            partner.message = 'The conversation does not come from a partner signed in to the portal.';
            return partner;
        }
        partner.success = true;
        partner.accountId = siteUser.AccountId;
        partner.contactId = siteUser.ContactId;
        return partner;
    }
}
