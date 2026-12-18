/**
 * Product names come from the seed; the insight's rows come from sfsqlquery.SqlTester mocks.
 */
@IsTest
private class LowStockServiceTest {
    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
    }

    private static void mockInsight() {
        ErpStockInsightMocks.mockSqlRows(
            new List<List<Object>>{
                ErpStockInsightMocks.row('DST-2002', 0, 0, 40, 2, 2),
                ErpStockInsightMocks.row('DST-1003', 23, 6, 0, 2, 0),
                ErpStockInsightMocks.row('DST-2003', 85, 65, 25, 2, 1),
                ErpStockInsightMocks.row('DST-2001', 450, 65, 0, 2, 0)
            }
        );
    }

    private static List<LowStockService.LowStockResult> find(List<Integer> thresholds) {
        List<LowStockService.LowStockResult> results;
        System.runAs(DistributorTestData.dataAdmin()) {
            results = LowStockService.findRunningOut(thresholds);
        }
        return results;
    }

    @IsTest
    static void listsEmptyWarehousesAndLowTotalsWithTheDefaultThreshold() {
        mockInsight();

        LowStockService.LowStockResult result = find(new List<Integer>{ null })[0];

        Assert.isTrue(result.success, result.message);
        Assert.areEqual(LowStockService.DEFAULT_THRESHOLD, result.threshold);
        Assert.areEqual(3, result.products.size());
        Assert.areEqual('DST-2002', result.products[0].productCode);
        Assert.isNotNull(result.products[0].productName);
        Assert.areEqual(40, result.products[0].incoming);
        Assert.areEqual(2, result.products[0].emptyWarehouseCount);
        Assert.areEqual('DST-1003', result.products[1].productCode);
        Assert.areEqual(17, result.products[1].available);
        Assert.areEqual('DST-2003', result.products[2].productCode);
    }

    @IsTest
    static void usesThePartnersThresholdPerRequest() {
        mockInsight();

        List<LowStockService.LowStockResult> results = find(new List<Integer>{ 0, 500 });

        Assert.areEqual(2, results[0].products.size(), 'empty warehouses only: DST-2002 and DST-2003');
        Assert.areEqual(4, results[1].products.size());
        Assert.areEqual(500, results[1].threshold);
    }

    @IsTest
    static void refusesANegativeThreshold() {
        mockInsight();

        LowStockService.LowStockResult result = find(new List<Integer>{ -1 })[0];

        Assert.isFalse(result.success);
        Assert.areEqual('INVALID_THRESHOLD', result.errorCode);
    }

    @IsTest
    static void saysWhenNothingIsRunningOut() {
        ErpStockInsightMocks.mockSqlRows(
            new List<List<Object>>{ ErpStockInsightMocks.row('DST-2001', 450, 65, 0, 2, 0) }
        );

        LowStockService.LowStockResult result = find(new List<Integer>{ null })[0];

        Assert.isTrue(result.success);
        Assert.isTrue(result.products.isEmpty());
        Assert.isTrue(result.message.startsWith('No product'), result.message);
    }

    @IsTest
    static void countsTheRuleOnBothSides() {
        ErpStockInsightSelector.ProductStock row = new ErpStockInsightSelector.ProductStock();
        row.available = 25;
        row.emptyWarehouseCount = 0;
        Assert.isTrue(LowStockService.isRunningOut(row, 25), 'equal to the threshold counts');
        Assert.isFalse(LowStockService.isRunningOut(row, 24));
        row.available = 1000;
        row.emptyWarehouseCount = 1;
        Assert.isTrue(LowStockService.isRunningOut(row, 0), 'an empty warehouse counts whatever the total');
    }
}
