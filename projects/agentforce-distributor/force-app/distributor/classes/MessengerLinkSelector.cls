/**
 * Queries on Messenger_Link__c. Every query runs in user mode.
 */
public inherited sharing class MessengerLinkSelector {
    /** A code works from any messenger, so a Pending link has no channel yet. */
    public static List<Messenger_Link__c> selectPendingByCodeHash(String codeHash) {
        return [
            SELECT Id, Contact__c, Contact_First_Name__c, Partner_Account_Id__c, Code_Expires_At__c
            FROM Messenger_Link__c
            WHERE Status__c = 'Pending' AND Code_Hash__c = :codeHash
            WITH USER_MODE
            LIMIT 1
        ];
    }

    public static List<Messenger_Link__c> selectActiveByUserHash(String channel, String userHash) {
        return [
            SELECT Id, Contact__c, Contact_First_Name__c, Partner_Account_Id__c
            FROM Messenger_Link__c
            WHERE Channel__c = :channel AND Status__c = 'Active' AND External_User_Hash__c = :userHash
            WITH USER_MODE
            LIMIT 1
        ];
    }
}
