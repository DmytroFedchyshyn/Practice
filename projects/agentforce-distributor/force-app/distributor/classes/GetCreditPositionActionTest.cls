@IsTest
private class GetCreditPositionActionTest {
    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
    }

    @IsTest
    static void returnsOneResponsePerRequestWithTheFigures() {
        Test.setMock(HttpCalloutMock.class, new ErpCalloutMock().credit('BOR-001', 50000, 12400, false));
        GetCreditPositionAction.Request known = new GetCreditPositionAction.Request();
        known.accountId = DistributorTestData.partnerId('BOR-001');
        GetCreditPositionAction.Request empty = new GetCreditPositionAction.Request();

        List<GetCreditPositionAction.Response> responses;
        System.runAs(DistributorTestData.dataAdmin()) {
            Test.startTest();
            responses = GetCreditPositionAction.run(new List<GetCreditPositionAction.Request>{ known, empty });
            Test.stopTest();
        }

        Assert.areEqual(2, responses.size());
        Assert.isTrue(responses[0].success);
        Assert.areEqual(
            'Credit limit 50000.00 EUR; open balance 12400.00 EUR; available 37600.00 EUR; new orders allowed.',
            responses[0].creditPosition
        );
        Assert.isFalse(responses[1].success);
        Assert.areEqual('MISSING_ACCOUNT', responses[1].errorCode);
        Assert.isNull(responses[1].creditPosition);
        Assert.isNotNull(responses[1].message);
    }
}
