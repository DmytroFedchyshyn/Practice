/**
 * The invocable wrapper passes inputs through and formats results as text for the agent.
 * The rule is tested in LowStockServiceTest.
 */
@IsTest
private class ListLowStockActionTest {
    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
    }

    @IsTest
    static void listsProductsAndPassesErrorsOn() {
        ErpStockInsightMocks.mockSqlRows(
            new List<List<Object>>{
                ErpStockInsightMocks.row('DST-2002', 0, 0, 40, 2, 2),
                ErpStockInsightMocks.row('DST-2001', 450, 65, 0, 2, 0)
            }
        );
        ListLowStockAction.Request byDefault = new ListLowStockAction.Request();
        ListLowStockAction.Request negative = new ListLowStockAction.Request();
        negative.threshold = -5;

        List<ListLowStockAction.Response> responses;
        System.runAs(DistributorTestData.dataAdmin()) {
            responses = ListLowStockAction.run(new List<ListLowStockAction.Request>{ byDefault, negative });
        }

        Assert.isTrue(responses[0].success, responses[0].message);
        List<String> lines = responses[0].products.split('\n');
        Assert.areEqual(1, lines.size());
        Assert.isTrue(
            lines[0].contains('(DST-2002): 0 available; 2 of 2 warehouse(s) with none; 40 incoming.'),
            lines[0]
        );
        Assert.isFalse(responses[1].success);
        Assert.areEqual('INVALID_THRESHOLD', responses[1].errorCode);
        Assert.areEqual('', responses[1].products);
    }

    @IsTest
    static void namesTheCodeWhenTheProductIsUnknown() {
        LowStockService.LowStockProduct product = new LowStockService.LowStockProduct();
        product.productCode = 'DST-9999';
        product.available = 3;
        product.emptyWarehouseCount = 0;
        product.warehouseCount = 1;
        product.incoming = 0;

        Assert.areEqual(
            'DST-9999: 3 available; 0 of 1 warehouse(s) with none; 0 incoming.',
            ListLowStockAction.format(product)
        );
    }
}
