@IsTest
private class ErpStockInsightSelectorTest {
    @IsTest
    static void readsTypedRowsInTheirOrder() {
        ErpStockInsightMocks.mockSqlRows(
            new List<List<Object>>{
                ErpStockInsightMocks.row('DST-2002', 0, 0, 40, 2, 2),
                ErpStockInsightMocks.row('DST-1003', 23, 6, 0, 2, 0)
            }
        );

        List<ErpStockInsightSelector.ProductStock> products = ErpStockInsightSelector.selectAllByAvailable();

        Assert.areEqual(2, products.size());
        Assert.areEqual('DST-2002', products[0].productCode);
        Assert.areEqual(0, products[0].available);
        Assert.areEqual(40, products[0].incoming);
        Assert.areEqual(2, products[0].emptyWarehouseCount);
        Assert.areEqual(17, products[1].available);
        Assert.areEqual(6, products[1].reserved);
        Assert.areEqual(2, products[1].warehouseCount);
    }
}
