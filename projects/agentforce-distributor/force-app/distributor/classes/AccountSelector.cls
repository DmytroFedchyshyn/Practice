/**
 * Queries on Account. Every query runs in user mode, so the caller's record and field access applies.
 */
public inherited sharing class AccountSelector {
    /** @return the accounts the user can see among the given ids, with their partner code */
    public static Map<Id, Account> selectPartnerCodesByIds(Set<Id> accountIds) {
        if (accountIds == null || accountIds.isEmpty()) {
            return new Map<Id, Account>();
        }
        return new Map<Id, Account>([SELECT Id, Partner_Code__c FROM Account WHERE Id IN :accountIds WITH USER_MODE]);
    }

    /** @return the accounts the user can see among the given ids, with their name and owner */
    public static Map<Id, Account> selectOwnersByIds(Set<Id> accountIds) {
        if (accountIds == null || accountIds.isEmpty()) {
            return new Map<Id, Account>();
        }
        return new Map<Id, Account>([SELECT Id, Name, OwnerId FROM Account WHERE Id IN :accountIds WITH USER_MODE]);
    }
}
