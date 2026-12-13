/**
 * CRM stock comes from the seed (DST-1001: CEN 240 on hand, 30 reserved; WST 85 on hand, 10 reserved).
 * ERP stock comes from sfsqlquery.SqlTester mocks.
 */
@IsTest
private class StockComparisonServiceTest {
    @TestSetup
    static void setUp() {
        DistributorTestData.setUp();
    }

    @IsTest
    static void showsTheDifferencePerWarehouse() {
        ErpStockMocks.mockSqlRows(
            new List<List<Object>>{
                ErpStockMocks.row('DST-1001', 'CEN', 240, 30, 0, null),
                ErpStockMocks.row('DST-1001', 'WST', 85, 20, 50, Date.newInstance(2026, 12, 20))
            }
        );

        StockComparisonService.ComparisonResult result = compare(new List<String>{ 'DST-1001' })[0];

        Assert.isTrue(result.success, result.message);
        Assert.areEqual('DST-1001', result.productCode);
        Assert.areEqual(2, result.warehouses.size());
        StockComparisonService.WarehouseComparison central = result.warehouses[0];
        Assert.areEqual('CEN', central.warehouseCode);
        Assert.areEqual(210, central.crmAvailable);
        Assert.areEqual(210, central.erpAvailable);
        Assert.areEqual(0, central.availableDifference());
        StockComparisonService.WarehouseComparison west = result.warehouses[1];
        Assert.areEqual(75, west.crmAvailable);
        Assert.areEqual(65, west.erpAvailable);
        Assert.areEqual(-10, west.availableDifference());
        Assert.areEqual(50, west.erpIncoming);
        Assert.isTrue(result.message.contains('1 warehouse(s) with a different available quantity'), result.message);
    }

    @IsTest
    static void saysWhenBothSourcesAgree() {
        ErpStockMocks.mockSqlRows(
            new List<List<Object>>{
                ErpStockMocks.row('DST-1001', 'CEN', 240, 30, 0, null),
                ErpStockMocks.row('DST-1001', 'WST', 85, 10, 0, null)
            }
        );

        StockComparisonService.ComparisonResult result = compare(new List<String>{ 'DST-1001' })[0];

        Assert.isTrue(result.success, result.message);
        Assert.isTrue(result.message.startsWith('The CRM and the ERP export agree'), result.message);
    }

    @IsTest
    static void keepsAWarehouseKnownToOnlyOneSource() {
        ErpStockMocks.mockSqlRows(new List<List<Object>>{ ErpStockMocks.row('DST-1001', 'CEN', 240, 30, 0, null) });

        StockComparisonService.ComparisonResult result = compare(new List<String>{ 'DST-1001' })[0];

        Assert.isTrue(result.success, result.message);
        StockComparisonService.WarehouseComparison west = result.warehouses[1];
        Assert.areEqual('WST', west.warehouseCode);
        Assert.areEqual(75, west.crmAvailable);
        Assert.isNull(west.erpAvailable);
        Assert.isNull(west.availableDifference());
        Assert.isTrue(result.message.contains('1 warehouse(s) known to only one source'), result.message);
    }

    @IsTest
    static void refusesTermsThatDoNotNameOneProduct() {
        ErpStockMocks.mockSqlRows(new List<List<Object>>());

        List<StockComparisonService.ComparisonResult> results = compare(new List<String>{ 'flux capacitor', ' ', 'e' });

        Assert.areEqual('PRODUCT_NOT_FOUND', results[0].errorCode);
        Assert.areEqual('PRODUCT_REQUIRED', results[1].errorCode);
        Assert.areEqual('AMBIGUOUS_PRODUCT', results[2].errorCode);
        Assert.isTrue(results[2].message.endsWith(' and 2 more.'), results[2].message);
        for (StockComparisonService.ComparisonResult result : results) {
            Assert.isFalse(result.success);
            Assert.isTrue(result.warehouses.isEmpty());
        }
    }

    @IsTest
    static void bulkCompareUsesAFixedNumberOfQueries() {
        ErpStockMocks.mockSqlRows(new List<List<Object>>{ ErpStockMocks.row('DST-1001', 'CEN', 240, 30, 0, null) });
        List<String> terms = new List<String>();
        for (Integer i = 0; i < 200; i++) {
            terms.add('DST-100' + (Math.mod(i, 3) + 1));
        }

        List<StockComparisonService.ComparisonResult> results;
        Integer queriesUsed;
        System.runAs(DistributorTestData.dataAdmin()) {
            Integer before = Limits.getQueries();
            results = StockComparisonService.compare(terms);
            queriesUsed = Limits.getQueries() - before;
        }

        Assert.areEqual(200, results.size());
        Assert.isTrue(results[0].success, results[0].message);
        Assert.isTrue(queriesUsed <= 2, 'Expected at most 2 SOQL queries, used ' + queriesUsed);
    }

    private static List<StockComparisonService.ComparisonResult> compare(List<String> terms) {
        List<StockComparisonService.ComparisonResult> results;
        System.runAs(DistributorTestData.dataAdmin()) {
            results = StockComparisonService.compare(terms);
        }
        return results;
    }
}
