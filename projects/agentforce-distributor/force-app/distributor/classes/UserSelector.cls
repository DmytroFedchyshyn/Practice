/**
 * All SOQL for users. Runs in user mode.
 */
public inherited sharing class UserSelector {
    /** The contact and partner account a site user stands for; both are empty for an internal user. */
    public static Map<Id, User> selectPartnerLinksByIds(Set<Id> userIds) {
        if (userIds == null || userIds.isEmpty()) {
            return new Map<Id, User>();
        }
        return new Map<Id, User>([SELECT Id, ContactId, AccountId FROM User WHERE Id IN :userIds WITH USER_MODE]);
    }
}
