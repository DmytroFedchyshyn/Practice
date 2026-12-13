/**
 * The invocable wrapper passes inputs through and formats results as text for the agent.
 * Business rules are tested in StockComparisonServiceTest.
 */
@IsTest
private class CompareStockSourcesActionTest {
    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
    }

    @IsTest
    static void listsWarehousesAndPassesErrorsOn() {
        ErpStockMocks.mockSqlRows(
            new List<List<Object>>{
                ErpStockMocks.row('DST-1001', 'CEN', 240, 30, 0, null),
                ErpStockMocks.row('DST-1001', 'WST', 85, 20, 50, Date.newInstance(2026, 12, 20))
            }
        );
        CompareStockSourcesAction.Request request = new CompareStockSourcesAction.Request();
        request.product = 'DST-1001';
        CompareStockSourcesAction.Request unknown = new CompareStockSourcesAction.Request();
        unknown.product = 'flux capacitor';

        List<CompareStockSourcesAction.Response> responses;
        System.runAs(DistributorTestData.dataAdmin()) {
            responses = CompareStockSourcesAction.run(new List<CompareStockSourcesAction.Request>{ request, unknown });
        }

        Assert.isTrue(responses[0].success, responses[0].message);
        List<String> lines = responses[0].comparison.split('\n');
        Assert.areEqual(2, lines.size());
        Assert.isTrue(lines[0].contains('CRM: 210 available of 240 on hand'), lines[0]);
        Assert.isTrue(lines[0].endsWith('difference 0.'), lines[0]);
        Assert.isTrue(lines[1].contains('50 incoming by 2026-12-20'), lines[1]);
        Assert.isTrue(lines[1].contains('(export of 2026-11-25 06:00 UTC)'), lines[1]);
        Assert.isTrue(lines[1].endsWith('difference -10.'), lines[1]);
        Assert.isFalse(responses[1].success);
        Assert.areEqual('PRODUCT_NOT_FOUND', responses[1].errorCode);
        Assert.areEqual('', responses[1].comparison);
    }

    @IsTest
    static void saysWhichSourceHasNoRow() {
        StockComparisonService.WarehouseComparison onlyCrm = new StockComparisonService.WarehouseComparison();
        onlyCrm.warehouseCode = 'WST';
        onlyCrm.warehouseName = 'West Warehouse';
        onlyCrm.crmAvailable = 75;
        onlyCrm.crmOnHand = 85;
        StockComparisonService.WarehouseComparison onlyErp = new StockComparisonService.WarehouseComparison();
        onlyErp.warehouseCode = 'STH';
        onlyErp.erpAvailable = 5;
        onlyErp.erpOnHand = 5;
        onlyErp.erpReserved = 0;
        onlyErp.erpIncoming = 0;

        Assert.areEqual(
            'West Warehouse (WST): CRM: 75 available of 85 on hand; ERP: no row; difference unknown.',
            CompareStockSourcesAction.format(onlyCrm)
        );
        Assert.areEqual(
            'STH: CRM: no row; ERP: 5 available of 5 on hand, 0 reserved, 0 incoming; difference unknown.',
            CompareStockSourcesAction.format(onlyErp)
        );
    }
}
