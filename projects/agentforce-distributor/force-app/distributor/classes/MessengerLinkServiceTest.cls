@IsTest
private class MessengerLinkServiceTest {
    private static final String TELEGRAM = 'Telegram';
    private static final String BRIDGE_USER_LAST_NAME = 'Messenger Gateway Test';
    private static final String OLENA = 'olena.hrytsenko@borealis.example.com';
    private static final String IRYNA = 'iryna.savchuk@kestrel.example.com';

    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
        // The bridge's user, with only its own permission set, to prove its access (TST-15).
        System.runAs(new User(Id = UserInfo.getUserId())) {
            Profile minimum = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - Salesforce' LIMIT 1];
            User bridge = new User(
                LastName = BRIDGE_USER_LAST_NAME,
                Alias = 'msggate',
                Email = 'messenger.gateway@example.com',
                Username = 'messenger.gateway.' + System.currentTimeMillis() + '@example.com',
                ProfileId = minimum.Id,
                TimeZoneSidKey = 'Europe/Kyiv',
                LocaleSidKey = 'en_US',
                EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US'
            );
            insert bridge;
            PermissionSet bridgeAccess = [SELECT Id FROM PermissionSet WHERE Name = 'Distributor_Messenger_Bridge'];
            insert new PermissionSetAssignment(AssigneeId = bridge.Id, PermissionSetId = bridgeAccess.Id);
        }
    }

    private static User bridgeUser() {
        return [SELECT Id FROM User WHERE LastName = :BRIDGE_USER_LAST_NAME LIMIT 1];
    }

    private static String issueAs(User manager, Id contactId) {
        MessengerLinkService.IssuedCode issued;
        System.runAs(manager) {
            issued = MessengerLinkService.issueCodes(new List<Id>{ contactId })[0];
        }
        Assert.isTrue(issued.success, 'Message: ' + issued.message);
        return issued.code;
    }

    @IsTest
    static void linksAChatWithTheCodeAndFindsItsContactAndAccount() {
        Id borealis = DistributorTestData.partnerId('BOR-001');
        Id olena = DistributorTestData.contactId(OLENA);
        String code = issueAs(DistributorTestData.dataAdmin(), olena);
        String chat = MessengerLinkRules.hash('1001');

        MessengerLinkService.LinkResult redeemed;
        MessengerLinkService.LinkResult found;
        System.runAs(bridgeUser()) {
            redeemed = MessengerLinkService.redeem(TELEGRAM, chat, code.toLowerCase());
            found = MessengerLinkService.findLink(TELEGRAM, chat);
        }

        Assert.isTrue(redeemed.success, 'Error: ' + redeemed.errorCode);
        Assert.areEqual(olena, redeemed.contactId);
        Assert.areEqual(borealis, redeemed.accountId);
        Assert.areEqual(olena, found.contactId);
        Assert.areEqual(borealis, found.accountId, 'The bridge reads the account without access to contacts');
        Assert.areEqual('Olena', redeemed.firstName, 'The bridge reads the first name without access to contacts');
        Assert.areEqual('Olena', found.firstName);
        Messenger_Link__c link = [
            SELECT Status__c, Code_Hash__c, External_User_Hash__c, Linked_At__c
            FROM Messenger_Link__c
        ];
        Assert.areEqual('Active', link.Status__c);
        Assert.isNull(link.Code_Hash__c, 'A used code is forgotten');
        Assert.areEqual(chat, link.External_User_Hash__c);
        Assert.isNotNull(link.Linked_At__c);
    }

    @IsTest
    static void storesOnlyTheHashOfTheCode() {
        String code = issueAs(DistributorTestData.dataAdmin(), DistributorTestData.contactId(OLENA));

        Messenger_Link__c link = [SELECT Status__c, Code_Hash__c, Code_Expires_At__c FROM Messenger_Link__c];
        Assert.areEqual('Pending', link.Status__c);
        Assert.areEqual(MessengerLinkRules.hash(code), link.Code_Hash__c);
        Assert.isTrue(link.Code_Expires_At__c > Datetime.now());
    }

    @IsTest
    static void refusesAUsedAWrongAndAnExpiredCodeAlike() {
        String code = issueAs(DistributorTestData.dataAdmin(), DistributorTestData.contactId(OLENA));
        String expired = issueAs(DistributorTestData.dataAdmin(), DistributorTestData.contactId(IRYNA));
        Messenger_Link__c old = [
            SELECT Id
            FROM Messenger_Link__c
            WHERE Code_Hash__c = :MessengerLinkRules.hash(expired)
        ];
        update new Messenger_Link__c(Id = old.Id, Code_Expires_At__c = Datetime.now().addMinutes(-1));

        List<MessengerLinkService.LinkResult> results = new List<MessengerLinkService.LinkResult>();
        System.runAs(bridgeUser()) {
            results.add(MessengerLinkService.redeem(TELEGRAM, MessengerLinkRules.hash('1'), code));
            results.add(MessengerLinkService.redeem(TELEGRAM, MessengerLinkRules.hash('2'), code));
            results.add(MessengerLinkService.redeem(TELEGRAM, MessengerLinkRules.hash('3'), 'ABCDEFGH'));
            results.add(MessengerLinkService.redeem(TELEGRAM, MessengerLinkRules.hash('4'), expired));
            results.add(MessengerLinkService.redeem(TELEGRAM, 'not-a-hash', code));
        }

        Assert.isTrue(results[0].success);
        Assert.areEqual('INVALID_OR_EXPIRED_CODE', results[1].errorCode, 'Used');
        Assert.areEqual('INVALID_OR_EXPIRED_CODE', results[2].errorCode, 'Wrong');
        Assert.areEqual('INVALID_OR_EXPIRED_CODE', results[3].errorCode, 'Expired');
        Assert.areEqual('INVALID_REQUEST', results[4].errorCode);
    }

    @IsTest
    static void movesAChatToTheContactOfItsNewCode() {
        String first = issueAs(DistributorTestData.dataAdmin(), DistributorTestData.contactId(OLENA));
        String second = issueAs(DistributorTestData.dataAdmin(), DistributorTestData.contactId(IRYNA));
        String chat = MessengerLinkRules.hash('1001');

        MessengerLinkService.LinkResult found;
        System.runAs(bridgeUser()) {
            MessengerLinkService.redeem(TELEGRAM, chat, first);
            MessengerLinkService.redeem(TELEGRAM, chat, second);
            found = MessengerLinkService.findLink(TELEGRAM, chat);
        }

        Assert.areEqual(DistributorTestData.contactId(IRYNA), found.contactId);
        Assert.areEqual(DistributorTestData.partnerId('KES-002'), found.accountId);
        Assert.areEqual(1, [SELECT COUNT() FROM Messenger_Link__c WHERE Status__c = 'Revoked']);
    }

    @IsTest
    static void unlinksAChat() {
        String code = issueAs(DistributorTestData.dataAdmin(), DistributorTestData.contactId(OLENA));
        String chat = MessengerLinkRules.hash('1001');

        MessengerLinkService.LinkResult unlinked;
        MessengerLinkService.LinkResult afterwards;
        MessengerLinkService.LinkResult again;
        System.runAs(bridgeUser()) {
            MessengerLinkService.redeem(TELEGRAM, chat, code);
            unlinked = MessengerLinkService.unlink(TELEGRAM, chat);
            afterwards = MessengerLinkService.findLink(TELEGRAM, chat);
            again = MessengerLinkService.unlink(TELEGRAM, chat);
        }

        Assert.isTrue(unlinked.success);
        Assert.areEqual('NOT_LINKED', afterwards.errorCode);
        Assert.areEqual('NOT_LINKED', again.errorCode);
    }

    @IsTest
    static void issuesNoCodeForAContactItCannotSeeOrOneOutsideAPartner() {
        Id missing = Contact.SObjectType.getDescribe().getKeyPrefix() + '000000000000';
        Contact loose = new Contact(LastName = 'Without Account', Email = 'loose@example.com');
        insert loose;

        List<MessengerLinkService.IssuedCode> issued;
        System.runAs(DistributorTestData.dataAdmin()) {
            issued = MessengerLinkService.issueCodes(new List<Id>{ missing, null, loose.Id });
        }

        Assert.areEqual('CONTACT_NOT_FOUND', issued[0].errorCode);
        Assert.areEqual('CONTACT_NOT_FOUND', issued[1].errorCode);
        Assert.areEqual('NOT_A_PARTNER_CONTACT', issued[2].errorCode);
        Assert.areEqual(0, [SELECT COUNT() FROM Messenger_Link__c]);
    }

    @IsTest
    static void followsTheContactToItsCurrentAccountAndStopsWithoutOne() {
        Id olena = DistributorTestData.contactId(OLENA);
        String code = issueAs(DistributorTestData.dataAdmin(), olena);
        String chat = MessengerLinkRules.hash('1001');
        System.runAs(bridgeUser()) {
            MessengerLinkService.redeem(TELEGRAM, chat, code);
        }

        update new Contact(Id = olena, AccountId = DistributorTestData.partnerId('KES-002'));
        MessengerLinkService.LinkResult moved;
        System.runAs(bridgeUser()) {
            moved = MessengerLinkService.findLink(TELEGRAM, chat);
        }
        update new Contact(Id = olena, AccountId = null);
        MessengerLinkService.LinkResult orphaned;
        MessengerLinkService.LinkResult unlinked;
        System.runAs(bridgeUser()) {
            orphaned = MessengerLinkService.findLink(TELEGRAM, chat);
            unlinked = MessengerLinkService.unlink(TELEGRAM, chat);
        }

        Assert.areEqual(DistributorTestData.partnerId('KES-002'), moved.accountId);
        Assert.areEqual('NOT_LINKED', orphaned.errorCode, 'A contact without an account acts for no one');
        Assert.isTrue(unlinked.success, 'Such a chat can still be unlinked');
    }

    @IsTest
    static void refusesTheCodeOfAContactThatLostItsAccount() {
        Id olena = DistributorTestData.contactId(OLENA);
        String code = issueAs(DistributorTestData.dataAdmin(), olena);
        update new Contact(Id = olena, AccountId = null);

        MessengerLinkService.LinkResult redeemed;
        System.runAs(bridgeUser()) {
            redeemed = MessengerLinkService.redeem(TELEGRAM, MessengerLinkRules.hash('1001'), code);
        }

        Assert.areEqual('INVALID_OR_EXPIRED_CODE', redeemed.errorCode);
    }

    @IsTest
    static void knowsTheChannelsOfThePicklistAndRecordsTheOneACodeCameFrom() {
        Assert.isTrue(MessengerLinkService.isKnownChannel('Telegram'));
        Assert.isTrue(MessengerLinkService.isKnownChannel('WhatsApp'));
        Assert.isTrue(MessengerLinkService.isKnownChannel('Slack'));
        Assert.isFalse(MessengerLinkService.isKnownChannel('Fax'));
        Assert.isFalse(MessengerLinkService.isKnownChannel(null));

        String code = issueAs(DistributorTestData.dataAdmin(), DistributorTestData.contactId(OLENA));
        Assert.isNull([SELECT Channel__c FROM Messenger_Link__c].Channel__c, 'A code is not tied to a messenger');
        System.runAs(bridgeUser()) {
            Assert.areEqual(
                'INVALID_REQUEST',
                MessengerLinkService.redeem('Fax', MessengerLinkRules.hash('1'), code).errorCode
            );
            MessengerLinkService.redeem(TELEGRAM, MessengerLinkRules.hash('1'), code);
        }
        Assert.areEqual('Telegram', [SELECT Channel__c FROM Messenger_Link__c].Channel__c);
    }
}
