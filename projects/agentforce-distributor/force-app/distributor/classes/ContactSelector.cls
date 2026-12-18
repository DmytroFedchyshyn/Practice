/**
 * All SOQL for partner contacts. Runs in user mode.
 */
public inherited sharing class ContactSelector {
    public static Map<Id, Contact> selectByIds(Set<Id> contactIds) {
        if (contactIds.isEmpty()) {
            return new Map<Id, Contact>();
        }
        return new Map<Id, Contact>([SELECT Id, AccountId FROM Contact WHERE Id IN :contactIds WITH USER_MODE]);
    }

    /** Contacts with their account's partner code, to tell a partner's person from anyone else. */
    public static Map<Id, Contact> selectWithPartnerCodeByIds(Set<Id> contactIds) {
        if (contactIds == null || contactIds.isEmpty()) {
            return new Map<Id, Contact>();
        }
        return new Map<Id, Contact>(
            [SELECT Id, AccountId, Account.Partner_Code__c FROM Contact WHERE Id IN :contactIds WITH USER_MODE]
        );
    }
}
