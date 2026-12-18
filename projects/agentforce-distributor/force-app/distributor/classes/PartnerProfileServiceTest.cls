@IsTest
private class PartnerProfileServiceTest {
    private static final String OLENA = 'olena.hrytsenko@borealis.example.com';

    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
        update new Contact(
            Id = DistributorTestData.contactId(OLENA),
            Title = 'Purchasing Manager',
            Phone = '+380 44 000 0001'
        );
    }

    private static PartnerProfileService.ProfileRequest request(Id contactId, Id accountId) {
        PartnerProfileService.ProfileRequest request = new PartnerProfileService.ProfileRequest();
        request.contactId = contactId;
        request.accountId = accountId;
        return request;
    }

    @IsTest
    static void readsThePersonOfTheSessionsPartner() {
        Id borealis = DistributorTestData.partnerId('BOR-001');

        PartnerProfileService.ProfileResult result;
        System.runAs(DistributorTestData.dataAdmin()) {
            result = PartnerProfileService.getProfiles(
                new List<PartnerProfileService.ProfileRequest>{
                    request(DistributorTestData.contactId(OLENA), borealis)
                }
            )[0];
        }

        Assert.isTrue(result.success, 'Error: ' + result.errorCode);
        Assert.areEqual('Olena', result.firstName);
        Assert.areEqual('Hrytsenko', result.lastName);
        Assert.areEqual('Purchasing Manager', result.title);
        Assert.areEqual(OLENA, result.email);
        Assert.areEqual('+380 44 000 0001', result.phone);
        Assert.areEqual('BOR-001', result.partnerCode);
        Assert.areEqual([SELECT Name FROM Account WHERE Id = :borealis].Name, result.companyName);
    }

    @IsTest
    static void answersAContactOfAnotherPartnerAsAMissingOne() {
        Id olena = DistributorTestData.contactId(OLENA);
        Id missing = Contact.SObjectType.getDescribe().getKeyPrefix() + '000000000000';

        List<PartnerProfileService.ProfileResult> results;
        System.runAs(DistributorTestData.dataAdmin()) {
            results = PartnerProfileService.getProfiles(
                new List<PartnerProfileService.ProfileRequest>{
                    request(olena, DistributorTestData.partnerId('KES-002')),
                    request(missing, DistributorTestData.partnerId('BOR-001')),
                    request(null, DistributorTestData.partnerId('BOR-001')),
                    request(olena, null),
                    null
                }
            );
        }

        Assert.areEqual('CONTACT_NOT_FOUND', results[0].errorCode, 'Another partner');
        Assert.areEqual('CONTACT_NOT_FOUND', results[1].errorCode, 'Missing');
        Assert.areEqual(results[0].message, results[1].message, 'Another partner looks like a missing contact');
        Assert.areEqual('CONTACT_NOT_FOUND', results[2].errorCode, 'No contact');
        Assert.areEqual('MISSING_ACCOUNT', results[3].errorCode);
        Assert.areEqual('MISSING_ACCOUNT', results[4].errorCode);
        for (PartnerProfileService.ProfileResult result : results) {
            Assert.isFalse(result.success);
            Assert.isNull(result.firstName, 'Nothing about the person leaks on a refusal');
        }
    }

    @IsTest
    static void answersManyRequestsInOrderWithOneQuery() {
        Id borealis = DistributorTestData.partnerId('BOR-001');
        Id olena = DistributorTestData.contactId(OLENA);
        List<PartnerProfileService.ProfileRequest> requests = new List<PartnerProfileService.ProfileRequest>();
        for (Integer i = 0; i < 200; i++) {
            requests.add(Math.mod(i, 2) == 0 ? request(olena, borealis) : request(olena, null));
        }

        List<PartnerProfileService.ProfileResult> results;
        Integer queries;
        System.runAs(DistributorTestData.dataAdmin()) {
            Test.startTest();
            results = PartnerProfileService.getProfiles(requests);
            queries = Limits.getQueries();
            Test.stopTest();
        }

        Assert.areEqual(200, results.size());
        Assert.isTrue(results[0].success);
        Assert.areEqual('MISSING_ACCOUNT', results[1].errorCode);
        Assert.areEqual(1, queries, 'One query for any number of requests');
    }
}
