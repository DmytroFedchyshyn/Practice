@IsTest
private class GetPartnerProfileActionTest {
    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
    }

    @IsTest
    static void givesTheFirstNameAndOneLineProfilePerRequest() {
        GetPartnerProfileAction.Request known = new GetPartnerProfileAction.Request();
        known.contactId = DistributorTestData.contactId('olena.hrytsenko@borealis.example.com');
        known.accountId = DistributorTestData.partnerId('BOR-001');
        GetPartnerProfileAction.Request foreign = new GetPartnerProfileAction.Request();
        foreign.contactId = known.contactId;
        foreign.accountId = DistributorTestData.partnerId('KES-002');

        List<GetPartnerProfileAction.Response> responses;
        System.runAs(DistributorTestData.dataAdmin()) {
            responses = GetPartnerProfileAction.run(new List<GetPartnerProfileAction.Request>{ known, foreign });
        }

        Assert.areEqual(2, responses.size());
        Assert.isTrue(responses[0].success);
        Assert.areEqual('Olena', responses[0].firstName);
        Assert.isTrue(responses[0].profile.startsWith('Olena Hrytsenko; '), responses[0].profile);
        Assert.isTrue(responses[0].profile.contains('partner code BOR-001'), responses[0].profile);
        Assert.isFalse(responses[0].profile.contains('title'), 'A missing title is left out: ' + responses[0].profile);
        Assert.isFalse(responses[1].success);
        Assert.areEqual('CONTACT_NOT_FOUND', responses[1].errorCode);
        Assert.isNull(responses[1].profile);
    }

    @IsTest
    static void formatsAPersonWithoutAFirstName() {
        PartnerProfileService.ProfileResult result = new PartnerProfileService.ProfileResult();
        result.lastName = 'Hrytsenko';
        result.title = 'Purchasing Manager';

        Assert.areEqual('Hrytsenko; title Purchasing Manager.', GetPartnerProfileAction.format(result));
    }
}
