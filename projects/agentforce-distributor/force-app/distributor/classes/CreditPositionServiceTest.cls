@IsTest
private class CreditPositionServiceTest {
    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
    }

    @IsTest
    static void asksTheErpAboutThePartnerCodeOfTheAccount() {
        ErpCalloutMock mock = new ErpCalloutMock().credit('BOR-001', 50000, 12400, false);
        Test.setMock(HttpCalloutMock.class, mock);
        Id borealis = DistributorTestData.partnerId('BOR-001');

        List<CreditPositionService.CreditResult> results;
        System.runAs(DistributorTestData.dataAdmin()) {
            Test.startTest();
            results = CreditPositionService.getCreditPositions(new List<Id>{ borealis });
            Test.stopTest();
        }

        CreditPositionService.CreditResult result = results[0];
        Assert.isTrue(result.success, result.message);
        Assert.areEqual(37600, result.availableCredit);
        Assert.areEqual('EUR', result.currencyCode);
        Assert.areEqual('You can order up to 37600.00 EUR more on credit.', result.message);
        Assert.areEqual(1, mock.requests.size());
        Assert.isTrue(mock.requests[0].getEndpoint().endsWith('/partners/BOR-001/credit'));
    }

    @IsTest
    static void tellsABlockedPartnerToContactTheAccountManager() {
        Test.setMock(HttpCalloutMock.class, new ErpCalloutMock().credit('MAR-003', 120000, 35200, true));

        List<CreditPositionService.CreditResult> results;
        System.runAs(DistributorTestData.dataAdmin()) {
            Test.startTest();
            results = CreditPositionService.getCreditPositions(
                new List<Id>{ DistributorTestData.partnerId('MAR-003') }
            );
            Test.stopTest();
        }

        Assert.isTrue(results[0].success);
        Assert.isTrue(results[0].blocked);
        Assert.isTrue(results[0].message.contains('blocked'), results[0].message);
    }

    @IsTest
    static void answersEachRequestInOrderWithOneCalloutPerPartner() {
        ErpCalloutMock mock = new ErpCalloutMock()
            .credit('BOR-001', 50000, 12400, false)
            .answer('/partners/KES-002/credit', 503, '{"message":"Service Unavailable"}');
        Test.setMock(HttpCalloutMock.class, mock);
        Id borealis = DistributorTestData.partnerId('BOR-001');
        Id kestrel = DistributorTestData.partnerId('KES-002');
        Id missing = Account.SObjectType.getDescribe().getKeyPrefix() + '000000000000';

        List<CreditPositionService.CreditResult> results;
        System.runAs(DistributorTestData.dataAdmin()) {
            Test.startTest();
            results = CreditPositionService.getCreditPositions(
                new List<Id>{ borealis, null, kestrel, missing, borealis }
            );
            Test.stopTest();
        }

        Assert.areEqual(5, results.size());
        Assert.isTrue(results[0].success);
        Assert.areEqual('MISSING_ACCOUNT', results[1].errorCode);
        Assert.areEqual(ErpClient.ERP_BUSY, results[2].errorCode);
        Assert.areEqual('The ERP is busy right now; please try again in a minute.', results[2].message);
        Assert.areEqual('PARTNER_NOT_FOUND', results[3].errorCode);
        Assert.isTrue(results[4].success);
        Assert.areEqual(2, mock.requests.size(), 'One callout per distinct partner, none for an unknown account');
    }

    @IsTest
    static void explainsWhenThePartnerIsNotInTheErp() {
        Test.setMock(HttpCalloutMock.class, new ErpCalloutMock());

        List<CreditPositionService.CreditResult> results;
        System.runAs(DistributorTestData.dataAdmin()) {
            Test.startTest();
            results = CreditPositionService.getCreditPositions(
                new List<Id>{ DistributorTestData.partnerId('KES-002') }
            );
            Test.stopTest();
        }

        Assert.areEqual(ErpClient.PARTNER_NOT_IN_ERP, results[0].errorCode);
        Assert.isTrue(results[0].message.contains('not set up in the ERP'), results[0].message);
    }

    @IsTest
    static void givesOneMessageForEveryOtherFailure() {
        String expected = 'I cannot reach the ERP right now; please try again later.';
        Assert.areEqual(expected, CreditPositionService.messageFor(ErpClient.ERP_UNAVAILABLE));
        Assert.areEqual(
            expected,
            CreditPositionService.messageFor(ErpClient.ERP_ACCESS_DENIED),
            'A setup problem is not the partner\'s to fix'
        );
    }
}
