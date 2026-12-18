@IsTest
private class CreateErpOrderActionTest {
    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
    }

    @IsTest
    static void returnsOneResponsePerRequestWithASummary() {
        Test.setMock(
            HttpCalloutMock.class,
            new ErpCalloutMock()
                .order(
                    '/sales-orders/simulate',
                    200,
                    null,
                    new List<List<Object>>{ new List<Object>{ 'DST-1001', 2, 129.00 } },
                    37342
                )
        );
        CreateErpOrderAction.Request simulate = new CreateErpOrderAction.Request();
        simulate.accountId = DistributorTestData.partnerId('BOR-001');
        simulate.purchaseOrder = 'PO-7';
        simulate.lines = '2 x drill';
        simulate.confirmed = false;
        CreateErpOrderAction.Request noPurchaseOrder = new CreateErpOrderAction.Request();
        noPurchaseOrder.accountId = simulate.accountId;
        noPurchaseOrder.lines = '2 x drill';
        noPurchaseOrder.confirmed = false;

        List<CreateErpOrderAction.Response> responses;
        System.runAs(DistributorTestData.dataAdmin()) {
            Test.startTest();
            responses = CreateErpOrderAction.run(new List<CreateErpOrderAction.Request>{ simulate, noPurchaseOrder });
            Test.stopTest();
        }

        Assert.areEqual(2, responses.size());
        Assert.isTrue(responses[0].success, responses[0].message);
        Assert.areEqual('SIMULATED', responses[0].status);
        Assert.areEqual(
            '2 x Cordless Drill 18V (DST-1001) at 129.00 EUR = 258.00 EUR\nTotal 258.00 EUR\nCredit left after this order 37342.00 EUR',
            responses[0].orderSummary
        );
        Assert.isFalse(responses[1].success);
        Assert.areEqual('PURCHASE_ORDER_REQUIRED', responses[1].errorCode);
        Assert.isNull(responses[1].orderSummary);
    }

    @IsTest
    static void readsTheSessionsContactAsAnIdOrNothing() {
        Id olena = DistributorTestData.contactId('olena.hrytsenko@borealis.example.com');

        Assert.areEqual(olena, CreateErpOrderAction.asId(String.valueOf(olena)));
        Assert.isNull(CreateErpOrderAction.asId(''));
        Assert.isNull(CreateErpOrderAction.asId(null));
        Assert.isNull(CreateErpOrderAction.asId('not an id'));
    }
}
